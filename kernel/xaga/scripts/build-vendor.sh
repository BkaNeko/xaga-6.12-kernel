#!/bin/bash
# 厂商模块构建（对齐 MTK Makefile.include.ddk / bazel 的真实模型）
#
# ★ 为什么不能 `make M=$DM modules`（整棵树一次编）：
#   Makefile.include.ddk 把所有子目录的 Module.symvers 聚合为 KBUILD_EXTRA_SYMBOLS。
#   整棵树一次编时，那些"正在被链接"的模块的符号表同时也被当作外部符号导入 →
#   modpost 对每个导出符号都看到两份 → 86 条 "'xxx' exported twice" 硬错误，必然失败。
#   MTK 原生是**一次只编一个模块目录**（Bazel/ ddK 的粒度），所以不存在这个问题。
#
# 本脚本：按目录逐个构建，每个目录的 KBUILD_EXTRA_SYMBOLS = 其它所有目录的 Module.symvers
#        （排除它自己 + 排除内核自身），两轮：第一轮允许缺失符号，第二轮严格。
set -uo pipefail

WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
DM=$WS/kernel/kernel_device_modules-6.12
K=$WS/kernel/kernel-6.12
OUT=${OUT:-$WS/out}
ROUNDS=${ROUNDS:-2}
PAR=${PAR:-12}
JOBS=${JOBS:-4}
LOG=${LOG_DIR:-$WS/logs/vendor}; rm -rf "$LOG"; mkdir -p "$LOG"

CLANG=${CLANG:-/usr}          # XAGA-PORT: 宿主工具链优先
export PATH=$CLANG/bin:$PATH
export ARCH=arm64 LLVM=1 LLVM_IAS=1
export MTK_PLATFORM=${MTK_PLATFORM:-mt6895}
export KCONFIG_EXT_PREFIX=$DM/
export DEVICE_MODULES_REL_DIR=../kernel/kernel_device_modules-6.12
export DEVICE_MODULES_PATH='$(srctree)/../kernel/kernel_device_modules-6.12'

VENDOR_INC=""
if [ -f "$WS/kernel/xaga/scripts/vendor-includes.txt" ]; then
  python3 "$WS/kernel/xaga/scripts/make-vendor-incdir.py" "$OUT" >/dev/null 2>&1 || true
  [ -d "$OUT/vendor-inc" ] && VENDOR_INC="-I$OUT/vendor-inc"
fi
export KCFLAGS="-I$DM/include -I$DM/include/uapi -I$DM -I$DM/drivers/misc/mediatek/include \
 -I$DM/drivers/gpu/drm/mediatek/mediatek_v2 -I$DM/drivers/tee/teei/520/common/include \
 -I$DM/drivers/interconnect/mediatek -I$DM/drivers/misc/mediatek/aee/aed \
 -I$DM/drivers/misc/mediatek/hwccf/include -I$DM/drivers/misc/mediatek/typec/tcpc \
 -I$DM/drivers/misc/mediatek/mtk-interconnect -I$DM/drivers/misc/mediatek/mm_monitor \
 -I$DM/drivers/misc/mediatek/smi -I$DM/drivers/clk/mediatek -I$DM/drivers/memory \
 -I$DM/drivers/soc/mediatek -I$DM/drivers/tee/teei/520/tz_driver/include \
 -I$DM/drivers/tee/teei/520/teei_fp \
 $VENDOR_INC"
export K DM OUT JOBS LOG WS

# ---- 1) 按 .config 精确挑选「本配置下真会产生 .ko 的目录」 -------------------
python3 - "$DM" "$OUT/.config" > /tmp/vdirs.txt <<'PY'
import os, re, sys
dm, cfg = sys.argv[1], sys.argv[2]
on = set()
for line in open(cfg, encoding='utf-8', errors='replace'):
    m = re.match(r'CONFIG_(\w+)=m$', line.strip())
    if m:
        on.add(m.group(1))
res = []
for root, dirs, files in os.walk(dm):
    mk = None
    for cand in ('Makefile', 'Kbuild'):
        if cand in files:
            mk = os.path.join(root, cand); break
    if not mk:
        continue
    try:
        txt = open(mk, encoding='utf-8', errors='replace').read()
    except OSError:
        continue
    if not any(f.endswith('.c') for f in files):
        continue
    hit = False
    if re.search(r'^\s*obj-m\s*[:+]?=', txt, re.M):
        hit = True
    else:
        for m2 in re.finditer(r'^\s*obj-\$\(CONFIG_(\w+)\)\s*[:+]?=', txt, re.M):
            if m2.group(1) in on:
                hit = True; break
    if hit:
        res.append(root)
print('\n'.join(sorted(res)))
PY
# 补上「源码在 src/ 等子目录、没有直接 .c」的目录（按目录扫描会遗漏）
if [ -f "$WS/kernel/xaga/scripts/vendor-extra-dirs.txt" ]; then
  while IFS= read -r rel; do
    case "$rel" in ''|\#*) continue ;; esac
    [ -d "$DM/$rel" ] && echo "$DM/$rel" >> /tmp/vdirs.txt
  done < "$WS/kernel/xaga/scripts/vendor-extra-dirs.txt"
  sort -u /tmp/vdirs.txt -o /tmp/vdirs.txt
fi
# 去掉被其它目录包含的父目录：父目录构建会连带子目录，导致同一批模块产出两份符号表
# （表现为 modpost "'xxx' exported twice"）。只保留最深层目录。
python3 - /tmp/vdirs.txt > /tmp/vdirs2.txt <<'PY2'
import sys
ds = [l.strip() for l in open(sys.argv[1]) if l.strip()]
ds.sort()
keep = []
for i, d in enumerate(ds):
    # 保留父目录、丢弃其子目录（父目录的 Makefile 会 obj-y 包含子目录，两者都编会重复产出符号表）
    if any(o != d and d.startswith(o + '/') for o in ds):
        continue
    keep.append(d)
print('\n'.join(keep))
PY2
mapfile -t DIRS < /tmp/vdirs2.txt
echo "== 本配置下会产生 .ko 的目录: ${#DIRS[@]} 个"

# ---- 2) 单目录构建单元 ------------------------------------------------------
export DIRS_STR="$(printf '%s ' "${DIRS[@]}")"
cat > /tmp/_vb_one.sh <<'ONE'
#!/bin/bash
d=$1; warn=$2
DIRS="$DIRS_STR"
rel=${d#$DM/}
logf="$LOG/$(echo "$rel" | tr '/' '_').log"
# 额外符号：其它目录的 Module.symvers（排除本目录自己）+ 内核树产物；不包含 sum.Module.symvers.*
# 额外符号：仅取「本次清单内其它目录」自己的 Module.symvers + 内核树产物。
# 不能用 find 全树扫：父目录/聚合/遗留的符号表会与本次构建的模块重复 → exported twice。
syms=$(for o in $DIRS; do
         [ "$o" = "$d" ] && continue
         [ -f "$o/Module.symvers" ] && echo "$o/Module.symvers"
       done | tr '\n' ' ')
syms="$syms $(find "$OUT" -name 'Module.symvers' ! -path "$OUT/Module.symvers" 2>/dev/null | tr '\n' ' ')"
make -C "$K" O="$OUT" M="$d" KCFLAGS="$KCFLAGS" \
     KBUILD_EXTRA_SYMBOLS="$syms" KBUILD_MODPOST_WARN="$warn" \
     -j"$JOBS" modules > "$logf" 2>&1
rc=$?
if [ $rc -ne 0 ]; then
  echo "FAIL $rel" >> "$LOG/.failures"
  exit 1
fi
echo "OK $rel" >> "$LOG/.ok"
ONE
chmod +x /tmp/_vb_one.sh

# ---- 3) 多轮 -----------------------------------------------------------------
for r in $(seq 1 "$ROUNDS"); do
  # 注意：strict 轮（warn=0）在 modpost 失败时 kbuild 会删掉已产出的 .ko，
  # 因此全程用 warn=1 保证产物留存，未解析符号单独汇总报告。
  warn=1
  : > "$LOG/.failures"; : > "$LOG/.ok"
  echo "== 第 $r/$ROUNDS 轮（KBUILD_MODPOST_WARN=$warn）"
  printf '%s\n' "${DIRS[@]}" | xargs -P "$PAR" -I{} /tmp/_vb_one.sh {} "$warn"
  echo "   成功 $(wc -l < "$LOG/.ok" 2>/dev/null || echo 0) / 失败 $(wc -l < "$LOG/.failures" 2>/dev/null || echo 0)"
done

echo "== .ko 总数: $(find "$DM" -name '*.ko' | wc -l)"
echo "== 编译失败目录（$LOG）："
sort -u "$LOG/.failures" 2>/dev/null | head -40
echo "== 仍有未解析符号的模块："
grep -l 'undefined!' "$LOG"/*.log 2>/dev/null | sed "s|$LOG/||;s|\.log$||" | head -20
