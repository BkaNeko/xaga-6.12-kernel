#!/bin/bash
# 以官方 vendor_boot.img 为骨架重打包：保留其全部结构（initramfs 内容、header 参数、
# ramdisk 表、bootconfig、压缩格式），只把 lib/modules 里的模块换成我们 6.12 的。
#
# 为什么这样做：官方 ramdisk 里除模块外还有 first_stage_ramdisk/fstab.mt6895、init*.rc、
# bin/ 等 48MB 内容，是 init 与 LK 传参链路所需；vendor_boot header 的加载地址/页大小
# 也必须与原厂一致（page 4096, kernel 0x40000000, ramdisk 0x66f00000, tags/dtb 0x47c80000）。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
STOCK=${STOCK_VBOOT:-$WS/../stock/vboot}
WORK=${WORK:-$WS/out/vboot-rebuild}
MODSRC=${MODSRC:-$WS/out/vb-modules}
DTB=${DTB:-$WS/../out/dtb/xiaomi_mt6895_common.dtb}
OUTIMG=${OUTIMG:-$WS/out/images/vendor_boot.img}
export NM=${NM:-/home/zhaoqing412/pt/xaga6-12/prebuilts/clang/host/linux-x86/clang-r536225/bin/llvm-nm}
KREL=${KREL:-$(make -s -C "$WS/kernel-6.12" O="$WS/out" kernelrelease 2>/dev/null || echo 6.12.38)}

echo "== 1) 以官方解包内容为骨架：$STOCK/stock_rd"
rm -rf "$WORK"; mkdir -p "$WORK"
cp -a "$STOCK/stock_rd/." "$WORK/"

echo "== 2) 只放「符号完全自洽」的模块子集（init 遇到任何模块加载失败都会直接退出 → panic）"
find "$WORK/lib/modules" -maxdepth 1 -name '*.ko' -delete
python3 "$WS/scripts/select-modules.py" "$MODSRC" "$WS/out/Module.symvers" "$WORK/selected.txt" \
    ufs-mediatek clk-mt6895 pinctrl-mt6895 spmi-mtk-pmif mtk-pmic-wrap i2c-mt65xx aee_aed mtk_tinysys_ipi mtk-mbox
while read -r m; do cp "$MODSRC/$m" "$WORK/lib/modules/"; done < "$WORK/selected.txt"
MDIR="$WORK/lib/modules"
echo "   实际放入: $(find "$MDIR" -maxdepth 1 -name '*.ko' | wc -l)"

echo "== 3) 生成 modules.load / dep / alias（仅针对该子集）"
NM="$NM" python3 "$WS/scripts/gen-modules-load.py" "$MDIR" "$MDIR/modules.load"
cp -f "$MDIR/modules.load" "$MDIR/modules.load.recovery"

echo "== 5) 打包 ramdisk（保持原格式：cpio newc + lz4 legacy）"
( cd "$WORK" && find . | cpio -o -H newc --quiet ) | lz4 -l -12 --no-frame-crc > "$WORK/vendor_ramdisk00.new"
echo "   ramdisk: $(stat -c%s "$WORK/vendor_ramdisk00.new") 字节"

echo "== 5.5) dtb 包成 dt_table（原厂 vendor_boot 的 dtb 槽位就是 dt_table，不是裸 FDT）"
python3 "$WS/scripts/mkdtimg.py" create --page_size 2048 -o "$WORK/base_dtb.table" "$DTB"
echo "   dt_table: $(stat -c%s "$WORK/base_dtb.table") 字节"
python3 "$WS/scripts/mkdtimg.py" dump "$WORK/base_dtb.table" | head -6

echo "== 6) 重建 vendor_boot.img（原厂 header 参数 + 我们的 dtb）"
mkbootimg --header_version 4 \
  --vendor_boot "$OUTIMG" \
  --pagesize 4096 \
  --base 0 \
  --kernel_offset 0x40000000 \
  --ramdisk_offset 0x66f00000 \
  --tags_offset 0x47c80000 \
  --dtb "$WORK/base_dtb.table" --dtb_offset 0x47c80000 \
  --vendor_cmdline "bootopt=64S3,32N2,64N2 androidboot.hardware=mt6895 earlycon=uart8250,mmio32,0x11001000 console=ttyS0,921600n8" \
  --board mt6895 \
  --vendor_ramdisk "$WORK/vendor_ramdisk00.new"

echo "== 完成: $OUTIMG ($(stat -c%s "$OUTIMG") 字节, 分区上限 67108864)"
unpack_bootimg --boot_img "$OUTIMG" 2>&1 | head -10
