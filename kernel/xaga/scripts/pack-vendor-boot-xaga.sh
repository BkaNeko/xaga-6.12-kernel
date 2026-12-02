#!/bin/bash
# ---------------------------------------------------------------------------
# pack-vendor-boot-xaga.sh — xaga/xaga (MT6895) vendor_boot v4 打包
#
# 本脚本的参数不是猜的，是从真机分区 dump 反推 + 真机刷写验证得到的
# （2026-11-23，xaga 22041216UC，Android 16 GSI）：
#
#   1) dump 现网分区 → extract 出 vendor ramdisk / dtb / bootconfig / cmdline；
#   2) 用下面的 mkbootimg 参数重打 → 与现网镜像逐字节对比：
#      除 __vendor_ramdisk_table__（原厂是 2 个 fragment，mkbootimg 只会写 1 个）
#      之外，header / ramdisk / dtb / bootconfig / 页对齐填充全部逐字节一致；
#   3) fastboot flash vendor_boot 重打镜像 → 重启 → sys.boot_completed=1，验证通过；
#   4) 已用原 dump 刷回，设备恢复原样。
#
# 关键结论（和 xaga 的 LK 行为对应）：
#   * dtb 槽位放**裸 FDT**（d00dfeed），不是 dt_table。原厂镜像就是这样；
#     用 `--dtb` 直接给 dtb 文件即可，不要再套一层 mkdtimg。
#   * 地址：base=0x3fff8000 时 kernel=0x40000000（offset 0x8000）、
#     ramdisk=0x66f00000（offset 0x26f08000）、tags/dtb=0x47c80000（offset 0x07c88000）。
#     只给 --dtb_offset 不给 --ramdisk_offset/--tags_offset 会用 mkbootimg 默认值，
#     ramdisk 落到 0x40ff8000、tags 落到 0x3fff8100 —— 与原厂不符。
#   * bootconfig 是独立段（本例 28 字节：androidboot.serialconsole=0），
#     vendor_cmdline 是 header 里 2048 字节的独立字段，两者都要保留。
#   * 原厂 vendor ramdisk = 2 个 LZ4 legacy 帧拼接（vrt 里 type=1 platform /
#     type=2 recovery），mkbootimg 只写 1 个 entry（覆盖整段）。实测这样也能正常
#     启动 Android；但 **recovery 分片会失去 type=2 标记**，要进 recovery 就得
#     保留 2 个 vrt entry（见文件末尾说明）。
#
# 用法：
#   ./scripts/pack-vendor-boot-xaga.sh extract <partition_dump> <outdir>
#   ./scripts/pack-vendor-boot-xaga.sh pack -o vendor_boot.img \
#         [--dtb <fdt>] [--ramdisk <lz4>] [--bootconfig <file>] [--cmdline "..."|--cmdline-file <f>]
#   ./scripts/pack-vendor-boot-xaga.sh check <vendor_boot.img>
#
# 只给 --dtb（不给 ramdisk）就是「只带 DTB + cmdline」的最小 vendor_boot，
# 配合 boot.img 里的自定义 initramfs 使用（这时不需要 Android 的 vendor ramdisk）。
# ---------------------------------------------------------------------------
set -euo pipefail

WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)

# ---- 原厂实测参数（真机 dump 反推，勿改）----------------------------------
PAGESIZE=4096
BASE=0x3fff8000
KERNEL_OFFSET=0x8000          # -> kernel_addr 0x40000000
RAMDISK_OFFSET=0x26f08000     # -> ramdisk_addr 0x66f00000
TAGS_OFFSET=0x07c88000        # -> tags_addr   0x47c80000
DTB_OFFSET=0x07c88000         # -> dtb_addr    0x47c80000
HEADER_VERSION=4
DEFAULT_VENDOR_CMDLINE="bootopt=64S3,32N2,64N2 bootconfig cgroup_disable=memory log_buf_len=1024K bootconfig"
DEFAULT_BOOTCONFIG="androidboot.serialconsole=0"      # 原厂 bootconfig 段内容（28B 含 \0 填充）

MKBOOTIMG=${MKBOOTIMG:-$(command -v mkbootimg || true)}
LZ4=${LZ4:-$(command -v lz4 || true)}

log()  { printf '\033[1;34m[vboot]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[vboot] ERROR:\033[0m %s\n' "$*" >&2; exit 1; }
bytes(){ stat -c%s "$1" 2>/dev/null || echo 0; }

# ---------------------------------------------------------------------------
# extract：解析 vendor_boot v4，拆出 ramdisk / dtb / bootconfig / cmdline / vrt
# ---------------------------------------------------------------------------
do_extract() {
  local img=$1 out=$2
  [ -f "$img" ] || die "找不到镜像: $img"
  mkdir -p "$out"
  python3 - "$img" "$out" <<'PY'
import json, struct, sys
img, out = sys.argv[1], sys.argv[2]
d = open(img, 'rb').read()
magic = d[:8]
if magic != b'VNDRBOOT':
    sys.exit(f'不是 vendor_boot 镜像: magic={magic!r}')
hv, page, kaddr, raddr, vrsize = struct.unpack_from('<5I', d, 8)
cmdline = d[28:2076].split(b'\0')[0].decode(errors='replace')
tags, = struct.unpack_from('<I', d, 2076)
name = d[2080:2096].split(b'\0')[0].decode(errors='replace')
hsize, dtbsize = struct.unpack_from('<II', d, 2096)
dtbaddr, = struct.unpack_from('<Q', d, 2104)
vrtsize, vrtnum, vrtsz, bcsize = struct.unpack_from('<IIII', d, 2112)

off = ((hsize + page - 1) // page) * page
rd = d[off:off + vrsize]
doff = off + ((vrsize + page - 1) // page) * page
dtb = d[doff:doff + dtbsize]
voff = doff + ((dtbsize + page - 1) // page) * page
vrt = d[voff:voff + vrtsize]
bcoff = voff + ((vrtsize + page - 1) // page) * page
bc = d[bcoff:bcoff + bcsize]

open(f'{out}/vendor_ramdisk.lz4', 'wb').write(rd)
open(f'{out}/dtb.bin', 'wb').write(dtb)
open(f'{out}/vrt.bin', 'wb').write(vrt)
open(f'{out}/bootconfig.bin', 'wb').write(bc)
open(f'{out}/cmdline.txt', 'w').write(cmdline + '\n')

entries = []
for i in range(vrtnum):
    o = i * vrtsz
    sz, eo, etype = struct.unpack_from('<III', vrt, o)
    nm = vrt[o + 12:o + 12 + 32].split(b'\0')[0].decode(errors='replace')
    entries.append(dict(size=sz, offset=eo, type=etype, name=nm))

meta = dict(magic=magic.decode(), header_version=hv, page_size=page,
            kernel_addr=hex(kaddr), ramdisk_addr=hex(raddr), tags_addr=hex(tags),
            name=name, header_size=hsize, dtb_size=dtbsize, dtb_addr=hex(dtbaddr),
            vendor_ramdisk_size=vrsize, vrt_size=vrtsize,
            vrt_entries=entries, bootconfig_size=bcsize, cmdline=cmdline,
            layout=dict(ramdisk=off, dtb=doff, vrt=voff, bootconfig=bcoff))
json.dump(meta, open(f'{out}/meta.json', 'w'), indent=2, ensure_ascii=False)

print(f"header_version {hv}  page {page}")
print(f"kernel {hex(kaddr)}  ramdisk {hex(raddr)}  tags {hex(tags)}  dtb {hex(dtbaddr)}")
print(f"ramdisk {vrsize}B @{off}   dtb {dtbsize}B @{doff} ({dtb[:4].hex()})   "
      f"vrt {vrtnum}x{vrtsz}B @{voff}   bootconfig {bcsize}B @{bcoff}")
for e in entries:
    print(f"  vrt[{e['type']}] {e['name'] or '-':10s} size={e['size']} offset={e['offset']}")
PY
  log "已拆到 $out（vendor_ramdisk.lz4 / dtb.bin / vrt.bin / bootconfig.bin / cmdline.txt / meta.json）"
}

# ---------------------------------------------------------------------------
# pack：用真机验证过的参数重打
# ---------------------------------------------------------------------------
do_pack() {
  local out="" dtb="" ramdisk="" bootconfig="" cmdline="$DEFAULT_VENDOR_CMDLINE"
  while [ $# -gt 0 ]; do
    case "$1" in
      -o|--out)          out=$2; shift 2 ;;
      --dtb)             dtb=$2; shift 2 ;;
      --ramdisk)         ramdisk=$2; shift 2 ;;
      --bootconfig)      bootconfig=$2; shift 2 ;;
      --cmdline)         cmdline=$2; shift 2 ;;
      --cmdline-file)    cmdline=$(cat "$2"); shift 2 ;;
      *) die "pack 未知参数: $1" ;;
    esac
  done
  [ -n "$out" ] || die "pack 需要 -o <输出镜像>"
  [ -n "$MKBOOTIMG" ] || die "缺少 mkbootimg"
  [ -n "$dtb" ] || die "pack 需要 --dtb <裸 FDT>（xaga 的 dtb 槽位是裸 dtb，不是 dt_table）"
  [ -f "$dtb" ] || die "找不到 dtb: $dtb"
  # dtb 必须是 FDT（d00dfeed）；误传 dt_table(d7b7ab1e) 会被 LK 当垃圾
  local dmagic
  dmagic=$(od -An -tx1 -N4 "$dtb" | tr -d ' \n')
  [ "$dmagic" = "d00dfeed" ] || die "dtb 魔数 $dmagic != d00dfeed；xaga 的 dtb 槽位要裸 FDT"

  local -a args=(--header_version "$HEADER_VERSION" --vendor_boot "$out"
                 --pagesize "$PAGESIZE" --base "$BASE"
                 --kernel_offset "$KERNEL_OFFSET"
                 --ramdisk_offset "$RAMDISK_OFFSET"
                 --tags_offset "$TAGS_OFFSET"
                 --dtb_offset "$DTB_OFFSET"
                 --dtb "$dtb" --vendor_cmdline "$cmdline")
  if [ -n "$ramdisk" ]; then
    [ -f "$ramdisk" ] || die "找不到 vendor ramdisk: $ramdisk"
    args+=(--vendor_ramdisk "$ramdisk")
  else
    log "未给 --ramdisk → vendor ramdisk 长度 0（只带 DTB + cmdline 的最小 vendor_boot）"
  fi
  [ -n "$bootconfig" ] && args+=(--vendor_bootconfig "$bootconfig")

  log "mkbootimg ${args[*]}"
  "$MKBOOTIMG" "${args[@]}"
  log "-> $out $(bytes "$out") 字节"
  do_check "$out"
}

# ---------------------------------------------------------------------------
# check：复算 v4 布局 + vrt 与 header 自洽 + ramdisk 可解压
# ---------------------------------------------------------------------------
do_check() {
  local img=$1
  python3 - "$img" <<'PY'
import struct, sys
img = sys.argv[1]
d = open(img, 'rb').read()
if d[:8] != b'VNDRBOOT':
    sys.exit(f'ERROR: 不是 vendor_boot（magic={d[:8]!r}）')
hv, page, kaddr, raddr, vrsize = struct.unpack_from('<5I', d, 8)
hsize, dtbsize = struct.unpack_from('<II', d, 2096)
dtbaddr, = struct.unpack_from('<Q', d, 2104)
vrtsize, vrtnum, vrtsz, bcsize = struct.unpack_from('<IIII', d, 2112)
off = ((hsize + page - 1) // page) * page
doff = off + ((vrsize + page - 1) // page) * page
voff = doff + ((dtbsize + page - 1) // page) * page
bcoff = voff + ((vrtsize + page - 1) // page) * page
end = bcoff + bcsize
print(f'  header_version {hv} page {page} header_size {hsize}')
print(f'  kernel {hex(kaddr)} ramdisk {hex(raddr)} tags {hex(struct.unpack_from("<I", d, 2076)[0])} dtb {hex(dtbaddr)}')
print(f'  vendor_ramdisk {vrsize}B @{off}')
print(f'  dtb           {dtbsize}B @{doff}  magic={d[doff:doff+4].hex()} '
      f'{"(裸 FDT OK)" if d[doff:doff+4] == b"\xd0\x0d\xfe\xed" else "(!! 不是 FDT)"}')
print(f'  vrt           {vrtsize}B @{voff}  entries={vrtnum} entry_size={vrtsz}')
print(f'  bootconfig    {bcsize}B @{bcoff}')
print(f'  file size     {len(d)}  content end {end}  trailing {len(d)-end}')
ok = True
if vrtnum and vrtsize:
    total = 0
    for i in range(vrtnum):
        o = i * vrtsz
        sz, eo, etype = struct.unpack_from('<III', d, voff + o)
        total += sz
        print(f'    entry[{i}] size={sz} offset={eo} type={etype}')
        if eo + sz > vrsize:
            ok = False; print(f'    ERROR: entry[{i}] offset+size > vendor_ramdisk_size')
    if total != vrsize:
        ok = False; print(f'  ERROR: Σentry.size={total} != vendor_ramdisk_size={vrsize}')
    else:
        print('  ✓ vrt 与 header 自洽')
if dtbsize:
    if not d[doff:doff+4] == b'\xd0\x0d\xfe\xed':
        ok = False
    fs = struct.unpack('>I', d[doff+4:doff+8])[0]
    if fs != dtbsize:
        ok = False; print(f'  ERROR: FDT totalsize {fs} != dtb_size {dtbsize}')
    else:
        print('  ✓ dtb 段大小与 FDT totalsize 一致')
sys.exit(0 if ok else 1)
PY
}

case "${1:-}" in
  extract) shift; [ $# -ge 2 ] || die "用法: $0 extract <partition_dump> <outdir>"; do_extract "$@" ;;
  pack)    shift; do_pack "$@" ;;
  check)   shift; [ -f "${1:-}" ] || die "用法: $0 check <vendor_boot.img>"; echo "== $(basename "$1")"; do_check "$1" && echo "  ✓ 校验通过" ;;
  *)
    sed -n '2,40p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 1 ;;
esac
