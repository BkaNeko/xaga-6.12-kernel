#!/bin/bash
# 用原厂 vendor_boot 作基座，只把 /lib/modules 换成我们的第一阶段模块，
# 其余条目（init/fstab/sepolicy/符号链接/属主）逐字节保留。
#   stage1 -> vendor_boot ramdisk /lib/modules（first-stage init 加载）
#   stage2 -> vendor_dlkm.img（pack-all.sh 生成）
#
# 为什么需要这一步：boot 分区的 ramdisk 若塞入全部模块（~49MB），LK 会在
# app/mt_boot/boot_info.c:155 断言 g_boot_info.hdr_loaded 失败并 HALT（真机
# expdb 实测 8 次连续 panic）。正确布局是 boot 只放原厂 1.87MB ramdisk +
# 我们的 kernel，stage1 模块放 vendor_boot。
#
# 用法: ./scripts/build-vendor-boot-modules.sh [基座 vendor_boot.img]
#       默认基座: ../hw/xagapro/vendor_boot_a.orig.img 或 $STOCK_VBOOT
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
BASE=${1:-${STOCK_VBOOT:-$WS/../hw/xagapro/vendor_boot_a.orig.img}}
[ -f "$BASE" ] || { echo "找不到基座 vendor_boot: $BASE" >&2; exit 1; }
LAYERS=$WS/out/images/layers
POOL=$WS/out/vb-modules
OUT=$WS/out/images/vendor_boot.img
KREL=$(cat "$WS/out/include/config/kernel.release" 2>/dev/null || echo 6.12.38-4k)
WORK=$(mktemp -d /tmp/vbmod.XXXXXX); trap 'rm -rf "$WORK"' EXIT
export MKBOOTIMG=${MKBOOTIMG:-$(command -v mkbootimg || echo "$WS/kernel/xaga/scripts/mkbootimg.py")}
log(){ printf '\033[1;34m[vbmod]\033[0m %s\n' "$*"; }

log "解包基座 $BASE"
"$WS/kernel/xaga/scripts/pack-vendor-boot-xaga.sh" extract "$BASE" "$WORK/x" >/dev/null
lz4 -d -f "$WORK/x/vendor_ramdisk.lz4" "$WORK/old.cpio" >/dev/null 2>&1

# 1) 准备新模块目录
STAGE=$WORK/stage/lib/modules; mkdir -p "$STAGE"
n=0
while read -r m; do
  [ -n "$m" ] || continue
  [ -f "$POOL/$m.ko" ] || continue
  cp -f "$POOL/$m.ko" "$STAGE/"; n=$((n+1))
done < "$LAYERS/stage1.names"
log "stage1 模块 $n 个, $(du -sh "$STAGE" | cut -f1)"

while read -r m; do [ -n "$m" ] && [ -f "$STAGE/$m.ko" ] && echo "$m.ko"; done < "$LAYERS/stage1.names" > "$STAGE/modules.load"
cp "$STAGE/modules.load" "$STAGE/modules.load.recovery"

# 2) depmod 生成依赖表（与原厂 lib/modules 平铺布局一致）
DM=$WORK/dep/lib/modules/$KREL; mkdir -p "$DM"
for f in "$STAGE"/*.ko; do ln -sf "$f" "$DM/$(basename "$f")"; done
if command -v depmod >/dev/null; then
  depmod -b "$WORK/dep" -F "$WS/out/Module.symvers" "$KREL" 2>/dev/null || depmod -b "$WORK/dep" "$KREL" 2>/dev/null || true
  python3 - "$DM" "$STAGE" "$KREL" <<'PY'
import sys, os
dm, stage, krel = sys.argv[1], sys.argv[2], sys.argv[3]
for f in ('modules.dep', 'modules.alias', 'modules.softdep'):
    src = os.path.join(dm, f)
    if not os.path.exists(src): continue
    out = [line.replace(krel + '/', '') for line in open(src, errors='replace')]
    open(os.path.join(stage, f), 'w').writelines(out)
PY
  log "modules.dep $( [ -f "$STAGE/modules.dep" ] && wc -l < "$STAGE/modules.dep" || echo 0 ) 行"
fi

# 3) 改写 cpio：删除旧 lib/modules 条目，追加新条目，其余原样
python3 - "$WORK/old.cpio" "$WORK/new.cpio" "$STAGE" <<'PY'
import sys, os
old, new, stage = sys.argv[1], sys.argv[2], sys.argv[3]
b = open(old, 'rb').read()

def align4(x):
    return (x + 3) & ~3

out = bytearray()
off = 0
kept = dropped = 0
while off + 110 <= len(b):
    hdr = b[off:off+110]
    if hdr[:6] != b'070701':
        break
    fsize = int(hdr[54:62], 16)
    nsize = int(hdr[94:102], 16)
    name = b[off+110:off+110+nsize-1].decode('utf-8', 'replace')
    if name == 'TRAILER!!!':
        break
    end = off + align4(110 + nsize) + align4(fsize)
    if name == 'lib/modules' or name.startswith('lib/modules/'):
        dropped += 1
    else:
        out += b[off:end]
        kept += 1
    off = end

def entry(name, data, mode=0o100644):
    nb = name.encode() + b'\0'
    fields = (0, mode, 0, 0, 1, 0, len(data), 0, 0, 0, 0, len(nb), 0)
    h = '070701' + ''.join('%08X' % v for v in fields)
    e = bytearray(h.encode()) + nb
    e += b'\0' * (align4(len(e)) - len(e))
    e += data
    e += b'\0' * (align4(len(data)) - len(data))
    return e

out += entry('lib/modules', b'', 0o40755)
added = 0
for fn in sorted(os.listdir(stage)):
    fp = os.path.join(stage, fn)
    if os.path.isfile(fp):
        out += entry('lib/modules/' + fn, open(fp, 'rb').read())
        added += 1

nb = b'TRAILER!!!\0'
h = '070701' + ''.join('%08X' % v for v in (0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, len(nb), 0))
e = bytearray(h.encode()) + nb
e += b'\0' * (align4(len(e)) - len(e))
out += e
out += b'\0' * (align4(len(out)) - len(out))
open(new, 'wb').write(bytes(out))
print('cpio: kept=%d dropped=%d added=%d size=%d' % (kept, dropped, added, len(out)))
PY

lz4 -l -9 -f "$WORK/new.cpio" "$WORK/new.lz4" >/dev/null 2>&1
log "新 ramdisk $(stat -c%s "$WORK/new.lz4") B（原 $(stat -c%s "$WORK/x/vendor_ramdisk.lz4") B）"

# DTB 槽用我们自己编的 xaga DTB（基座里是 LK 自带的 d7b7ab1e 镜像，
# xaga 的 LK 要求该槽位是裸 FDT d00dfeed）。
DTB=${XAGA_DTB:-$(ls "$WS"/../out/dtb/*.dtb 2>/dev/null | head -1)}
[ -f "$DTB" ] || { echo "找不到 xaga DTB（先跑 scripts/build.sh dtb）" >&2; exit 1; }
log "DTB: $DTB ($(stat -c%s "$DTB") B)"

CMDLINE=$(cat "$WORK/x/cmdline.txt")
"$WS/kernel/xaga/scripts/pack-vendor-boot-xaga.sh" pack -o "$WORK/vb.img" \
  --dtb "$DTB" --ramdisk "$WORK/new.lz4" --cmdline "$CMDLINE" >/dev/null
cp -f "$WORK/vb.img" "$OUT"
log "输出 $OUT $(stat -c%s "$OUT") B"
"$WS/kernel/xaga/scripts/pack-vendor-boot-xaga.sh" check "$OUT" | tail -7
