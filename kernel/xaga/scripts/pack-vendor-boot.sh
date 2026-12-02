#!/bin/bash
# ---------------------------------------------------------------------------
# pack-vendor-boot.sh — 以原厂 vendor_boot 为骨架重打 vendor_boot.img
#
# 为什么以原厂为骨架：原厂 ramdisk 里除 lib/modules 外还有 48MB 的 init 环境
# （first_stage_ramdisk/fstab.mt6895、init*.rc、bin/、sepolicy、prop.default…），
# 那是 init 与 LK 传参链路所需，不能自己造；vendor_boot header 的加载地址/页大小
# 也必须与原厂逐项一致（实测：page 4096 / kernel 0x40000000 / ramdisk 0x66f00000 /
# tags+dtb 0x47c80000），否则设备停在 fastboot、expdb 无任何日志
# （docs/11-bringup-log.md 卡点 1）。
#
# 本脚本只替换骨架里的 lib/modules，然后：
#   ① gen-modules-load.py 生成 modules.load / modules.dep / modules.alias / modules.softdep
#      （厂商栈有循环依赖，depmod 会直接退出；自研依赖图法避开）
#   ② cpio newc + **LZ4 legacy（-l）** 重压，块大小默认 8MiB（与原厂帧结构一致）
#   ③ 基座 DTB 包成 dt_table（原厂 vendor_boot 的 dtb 槽位就是 dt_table，不是裸 FDT）
#   ④ mkbootimg --header_version 4，header 参数逐项对齐原厂
#   ⑤ vrt-check.py 独立复算 v4 布局 + vendor ramdisk 长度
#      （= BRINGUP 里那条「patch vrt 偏移 43,077,632 处 4 字节」的规范化实现：
#       按规范算出 vrt 偏移，核对/修正 vendor_ramdisk_table_entry[0].size）
#
# 用法：
#   MODULES_LIST=out/images/layers/stage1.files ./scripts/pack-vendor-boot.sh   # 推荐
#   ./scripts/pack-vendor-boot.sh    # 兼容老路：内部按 ALLOW_RE/DENY_RE + 符号闭包自选
#
# 主要环境变量：STOCK_VBOOT WORK ARTS MODSRC MODULES_LIST OUTIMG DTB
#   LZ4_LEVEL(12) LZ4_BLOCK(8M) DTB_PAGE(2048)
#   PAGESIZE(4096) BASE(0) KERNEL_OFFSET(0x40000000) RAMDISK_OFFSET(0x66f00000)
#   TAGS_OFFSET(0x47c80000) DTB_OFFSET(0x47c80000) VENDOR_CMDLINE BOARD(mt6895)
#   CAP_VBOOT(67108864) ALLOW_OVERSIZE(0) NM MKBOOTIMG LZ4 CPIO
# ---------------------------------------------------------------------------
set -euo pipefail

WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
STOCK=${STOCK_VBOOT:-$WS/../stock/vboot}
WORK=${WORK:-$WS/out/images/work/vboot}
ARTS=${ARTS:-$WORK-arts}
MODSRC=${MODSRC:-$WS/out/vb-modules}
MODULES_LIST=${MODULES_LIST:-}
# 设备树：用本树构建的基座 DTB（xiaomi_mt6895_common.dtb）。
# 不能用原厂 vendor_boot 里的 DTB：原厂 DT 的 compatible 名（-disp-pwm /
# -disp-SPR）与我们这版 6.12 驱动的匹配表（-disp-pwm0 / -disp-spr）不一致，
# PWM0/SPR0 绑不上 → crtc0 不创建。本树 DTB 的 UFS 供电/电源域已还原，
# 真机可用；模拟器用 XAGA_EMU_DT=1 单独构建（见 scripts/dtb.sh）。
DTB=${DTB:-$WS/../out/dtb/xiaomi_mt6895_common.dtb}
OUTIMG=${OUTIMG:-$WS/out/images/vendor_boot.img}

# --- 原厂实测 header 参数（默认值即实测值）---
BOARD=${BOARD:-mt6895}
PAGESIZE=${PAGESIZE:-4096}
BASE=${BASE:-0}
KERNEL_OFFSET=${KERNEL_OFFSET:-0x40000000}
RAMDISK_OFFSET=${RAMDISK_OFFSET:-0x66f00000}
TAGS_OFFSET=${TAGS_OFFSET:-0x47c80000}
DTB_OFFSET=${DTB_OFFSET:-0x47c80000}
VENDOR_CMDLINE=${VENDOR_CMDLINE:-"bootopt=64S3,32N2,64N2 androidboot.hardware=mt6895 earlycon=uart8250,mmio32,0x11001000 console=ttyS0,921600n8"}
LZ4_LEVEL=${LZ4_LEVEL:-12}
LZ4_BLOCK=${LZ4_BLOCK:-8M}   # legacy 模式固定 8MiB/块（-B 实际被 lz4 忽略，仅作记录/对齐原厂）
DTB_PAGE=${DTB_PAGE:-2048}
CAP_VBOOT=${CAP_VBOOT:-67108864}
ALLOW_OVERSIZE=${ALLOW_OVERSIZE:-0}

NM=${NM:-$(command -v llvm-nm || echo llvm-nm)}   # XAGA-PORT: 宿主工具链优先
MKBOOTIMG=${MKBOOTIMG:-$(command -v mkbootimg || true)}
LZ4=${LZ4:-$(command -v lz4 || true)}
CPIO=${CPIO:-$(command -v cpio || true)}

# 老路（无 MODULES_LIST）用的白/黑名单：只发开机必需的核心子系统
DENY_RE=${DENY_RE:-'^(bus_tracer|wla-v1|wla-v2|clkdbg|met|mtk_lpm_dbg|mtk-swpm-dbg|sspm_dbg|cam_qos_[0-9]|mtk-sd|clk-gate_test|nhc_ipv6|mt6397|rtc-mt6397|pinctrl-mt6363|pinctrl-mt6373|pinctrl-mt6661|pinctrl-mt6667|pinctrl-mt6789|pinctrl-mt6855|pinctrl-mt6858|pinctrl-mt6881|pinctrl-mt6991|pinctrl-mt6993).*\.ko$'}
ALLOW_RE=${ALLOW_RE:-'^(clk-|clk-common|clkchk|hwccf|pinctrl-mt6895|pinctrl-mtk-v2|mtk-pmic-wrap|spmi-mtk-pmif|ufs-mediatek|rpmb|blocktag|phy-mtk-ufs|cqhci|i2c-mt65xx|spi-mt65xx|8250_mtk|aee_aed|aee_rs|mtk_tinysys_ipi|tinysys-scmi|mtk-mbox|mtk_rpmsg_mbox|mtk-mmdvfs|mtk-mmi|mtk-smi|mtk-icc-core|mtk_dramc|mtk-dvfsrc|mt6315-regulator|rt6160-regulator|mtk_charger|charger_|tcpc_|tcpci|pd_dbg|ufcs_|rt_pd_manager|bq28z610|mtu3|phy-mtk-|usbserial|usbnet|mii|mtk_|cpuqos|mtk-).*\.ko$'}

log()  { printf '\033[1;34m[pack:vboot]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[pack:vboot] ERROR:\033[0m %s\n' "$*" >&2; exit 1; }
bytes() { stat -c%s "$1" 2>/dev/null || echo 0; }

[ -d "$STOCK/stock_rd" ] || die "缺原厂 vendor_boot 解包骨架: $STOCK/stock_rd"
[ -f "$DTB" ] || die "缺基座 dtb: $DTB"
[ -n "$MKBOOTIMG" ] || die "缺 mkbootimg"
[ -n "$LZ4" ] || die "缺 lz4（需要 legacy -l 支持）"

echo "== 1) 以官方解包内容为骨架: $STOCK/stock_rd"
rm -rf "$WORK" "$ARTS"; mkdir -p "$WORK" "$ARTS"
cp -a "$STOCK/stock_rd/." "$WORK/"
find "$WORK/lib/modules" -maxdepth 1 -name '*.ko' -delete

echo "== 1.5) 放本仓库自带的 ramdisk 附加文件（scripts/ramdisk/*）"
# XAGA-PORT: vendor ramdisk 骨架来自原厂/skyward 官方包，不能直接改；我们需要的
# 额外策略文件（例如尽早拉起 adb 的 00-xaga-early-adb.rc）放在本仓库里，
# 打包时覆盖进 /system/etc/init/ —— init 会 import 整个目录，按文件名排序。
# 默认**不**注入：这些策略文件会改 USB/adb 行为，刷机验证显示链路时容易干扰，
# 需要时用 EXTRA_RAMDISK=1 显式打开。
if [ "${EXTRA_RAMDISK:-0}" = "1" ] && compgen -G "$WS/kernel/xaga/scripts/ramdisk/*.rc" > /dev/null 2>&1; then
  mkdir -p "$WORK/system/etc/init"
  for f in "$WS"/scripts/ramdisk/*.rc; do
    [ -f "$f" ] || continue
    cp -f "$f" "$WORK/system/etc/init/$(basename "$f")"
    echo "   + $(basename "$f")"
  done
  # 追加到 ramdisk 根目录的 init.recovery.mt6895.rc（init.rc 无条件 import 它，
  # 不受 /system 分区挂载影响；/system/etc/init/*.rc 在正常启动里可能被遮蔽）。
  if [ -f "$WS/kernel/xaga/scripts/ramdisk/append-init.recovery.rc" ] && \
     [ -f "$WORK/init.recovery.mt6895.rc" ]; then
    cat "$WS/kernel/xaga/scripts/ramdisk/append-init.recovery.rc" >> "$WORK/init.recovery.mt6895.rc"
    echo "   + append -> /init.recovery.mt6895.rc"
  fi
else
  echo "   （跳过；需要时 EXTRA_RAMDISK=1）"
fi

echo "== 2) 放第一阶段模块"
MDIR="$WORK/lib/modules"
if [ -n "$MODULES_LIST" ]; then
  [ -f "$MODULES_LIST" ] || die "MODULES_LIST 不存在: $MODULES_LIST"
  n=0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    [ -f "$f" ] || f="$MODSRC/$f"          # 支持绝对路径或纯模块名
    [ -f "$f" ] || die "清单里的模块不存在: $f"
    cp -f "$f" "$MDIR/"; n=$((n + 1))
  done < "$MODULES_LIST"
  echo "   按清单放入: $n 个（$MODULES_LIST）"
else
  echo "   （未给 MODULES_LIST → 兼容老路：ALLOW_RE/DENY_RE + 符号闭包自选）"
  CAND="$ARTS/cand"; mkdir -p "$CAND"
  for f in "$MODSRC"/*.ko; do
    b=$(basename "$f")
    echo "$b" | grep -qE "$ALLOW_RE" || continue
    echo "$b" | grep -qE "$DENY_RE" && continue
    cp "$f" "$CAND/"
  done
  echo "   白名单候选: $(ls "$CAND"/*.ko 2>/dev/null | wc -l)"
  python3 "$WS/kernel/xaga/scripts/select-modules.py" "$CAND" "$WS/out/Module.symvers" "$ARTS/selected.txt" \
    ufs-mediatek-mod clk-mt6895 pinctrl-mt6895 spmi-mtk-pmif mtk-pmic-wrap i2c-mt65xx aee_aed | sed 's/^/   /'
  while read -r m; do cp "$CAND/$m" "$MDIR/"; done < "$ARTS/selected.txt"
  echo "   实际放入: $(find "$MDIR" -maxdepth 1 -name '*.ko' | wc -l)"
fi

# Check actual EXPORT_SYMBOL entries and every recorded CRC before a ramdisk
# is emitted. A successful compile with KBUILD_MODPOST_WARN is insufficient.
python3 "$WS/kernel/xaga/scripts/audit-modules.py" "$MDIR" "${SYMVERS:-$WS/out/Module.symvers}" \
  --report "$ARTS/module-abi-audit.json"

echo "== 3) 生成 modules.load / dep / alias / softdep（仅针对本阶段集合）"
NM="$NM" python3 "$WS/kernel/xaga/scripts/gen-modules-load.py" "$MDIR" "$MDIR/modules.load" | sed 's/^/   /'
# 原厂骨架里还有个 modules.load.recovery（5.10 时代的模块名，早就过期），用本阶段的覆盖它，
# 免得 recovery 模式去 insmod 一堆不存在的 5.10 模块
cp -f "$MDIR/modules.load" "$MDIR/modules.load.recovery"

echo "== 4) 打包 ramdisk（cpio newc + LZ4 legacy，block $LZ4_BLOCK，level $LZ4_LEVEL）"
CPIO_RAW=$ARTS/vendor_ramdisk.cpio
( cd "$WORK" && find . -print0 | LC_ALL=C sort -z | "$CPIO" -o -H newc --null --quiet ) > "$CPIO_RAW"
RD=$ARTS/vendor_ramdisk00.new
"$LZ4" -l -"$LZ4_LEVEL" -B"$LZ4_BLOCK" -f --no-frame-crc "$CPIO_RAW" "$RD" >/dev/null
echo "   cpio: $(bytes "$CPIO_RAW") 字节 → LZ4 legacy: $(bytes "$RD") 字节"
DEC=$("$LZ4" -l -d -c "$RD" 2>/dev/null | wc -c)
[ "$DEC" = "$(bytes "$CPIO_RAW")" ] || die "LZ4 回解长度 $DEC != cpio 长度 $(bytes "$CPIO_RAW")"
echo "   LZ4 回解长度校验 OK（$DEC 字节）"

echo "== 5) 基座 DTB 包成 dt_table（原厂 dtb 槽位是 dt_table，不是裸 FDT）"
python3 "$WS/kernel/xaga/scripts/mkdtimg.py" create --page_size "$DTB_PAGE" -o "$ARTS/base_dtb.table" "$DTB" >/dev/null
echo "   dt_table: $(bytes "$ARTS/base_dtb.table") 字节（dtb $(bytes "$DTB") 字节）"

echo "== 6) 重建 vendor_boot.img（v4，header 参数逐项对齐原厂）"
"$MKBOOTIMG" --header_version 4 \
  --vendor_boot "$OUTIMG" \
  --pagesize "$PAGESIZE" \
  --base "$BASE" \
  --kernel_offset "$KERNEL_OFFSET" \
  --ramdisk_offset "$RAMDISK_OFFSET" \
  --tags_offset "$TAGS_OFFSET" \
  --dtb "$ARTS/base_dtb.table" --dtb_offset "$DTB_OFFSET" \
  --vendor_cmdline "$VENDOR_CMDLINE" \
  --board "$BOARD" \
  --vendor_ramdisk "$RD"

echo "== 7) vrt / v4 布局自检"
python3 "$WS/kernel/xaga/scripts/vrt-check.py" "$OUTIMG" | sed 's/^/   /' || \
  die "vrt 自检未通过（vendor ramdisk 长度与 vrt/header 记录不一致 → LK 会按错长度解压）"

IMG=$(bytes "$OUTIMG")
echo "== 完成: $OUTIMG ($IMG 字节 / 分区上限 $CAP_VBOOT / 余量 $((CAP_VBOOT - IMG)))"
if [ "$IMG" -gt "$CAP_VBOOT" ]; then
  msg="vendor_boot.img 超过分区上限：$IMG > $CAP_VBOOT"
  [ "$ALLOW_OVERSIZE" = "1" ] && echo "   WARN: $msg（ALLOW_OVERSIZE=1 放行）" || die "$msg"
fi
