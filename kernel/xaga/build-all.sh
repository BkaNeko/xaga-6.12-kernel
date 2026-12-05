#!/bin/bash
# ---------------------------------------------------------------------------
# build-all.sh — one-shot build + package for xaga (Redmi Note 11T Pro, MT6895)
#
# Read-only with respect to the source tree: this script only runs make/scripts
# and writes into OUT (default <repo>/out).  It never edits sources, never
# applies patches.  The tree is expected to be in its final state already
# (the patches in scripts/patches/ are applied and committed in git).
#
# Produces the four flashable images:
#
#   boot.img         kernel (gzip -n) + our initramfs (busybox/adbd + modules)
#   vendor_boot.img  STOCK vendor_boot as skeleton (ramdisk/cmdline/bootconfig
#                    kept byte-identical) + OUR base DTB in the dtb slot
#   dtbo.img         xaga.dtbo overlay (page size 4096, like the stock image)
#   vendor_dlkm.img  second-stage modules (EROFS)
#
# Usage:
#   ./build-all.sh                 # full build + package
#   SKIP_VENDOR=1 ./build-all.sh   # skip the (slow) vendor module build
#   SKIP_KERNEL=1 ./build-all.sh   # packaging only
#   STOCK_VBOOT=/path/vendor_boot.img ./build-all.sh
#
# Environment:
#   CLANG          toolchain root           (default /usr = host clang)
#   JOBS           parallel make jobs       (default nproc)
#   STOCK_VBOOT    stock vendor_boot image  (default ../hw/xagapro/vendor_boot_a.orig.img)
#   VENDOR_CMDLINE vendor_boot cmdline      (default: stock + console=tty0 ignore_loglevel)
#   OUT            kernel build dir         (default <repo>/out)
#   IMAGES_OUT     image output dir         (default <repo>/out/images)
# ---------------------------------------------------------------------------
set -euo pipefail

WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$WS"
source "$WS/kernel/xaga/scripts/toolchain.sh"

export CLANG=${CLANG:-/usr}
export JOBS=${JOBS:-$(nproc)}
OUT=${OUT:-$WS/kernel/xaga/out}
IMAGES_OUT=${IMAGES_OUT:-$OUT/images}
STOCK_VBOOT=${STOCK_VBOOT:-$WS/../hw/xagapro/vendor_boot_a.orig.img}
VBOOT_WORK=${VBOOT_WORK:-$IMAGES_OUT/work/vboot-stock}

say() { printf '\n\033[1;36m== %s\033[0m\n' "$*"; }
ok()  { printf '\033[1;32m   OK\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

[ -x "$CLANG/bin/clang" ] || die "no clang at $CLANG/bin/clang (set CLANG=...)"
mkdir -p "$IMAGES_OUT"

# --- 1. kernel config ----------------------------------------------------------
if [ "${SKIP_KERNEL:-0}" != "1" ]; then
    say "1/8 kernel defconfig (gki + mgk + mt6895 + xaga + sign + bringup)"
    ./scripts/build.sh defconfig >/dev/null
    ok "$(grep -c '=y$' "$OUT/.config") =y / $(grep -c '=m$' "$OUT/.config") =m"

    # --- 2. kernel -------------------------------------------------------------
    say "2/8 kernel Image + in-tree modules"
    ./scripts/build.sh kernel
    ok "Image $(stat -c%s "$OUT/arch/arm64/boot/Image" 2>/dev/null || echo '?') bytes"
else
    say "1-2/8 kernel: skipped (SKIP_KERNEL=1)"
fi

# --- 3. vendor device modules --------------------------------------------------
if [ "${SKIP_VENDOR:-0}" != "1" ]; then
    say "3/8 vendor modules (kernel/kernel_device_modules-6.12, two passes)"
    ./scripts/build.sh vendor
    ok "vendor build done"
else
    say "3/8 vendor modules: skipped (SKIP_VENDOR=1)"
fi

# --- 4. module pool + two-stage split -----------------------------------------
say "4/8 module pool + first/second stage split"
./scripts/refresh-pool.sh
./scripts/pack-all.sh layers
ok "stage1 $(wc -l < "$IMAGES_OUT/layers/stage1.names") / stage2 $(wc -l < "$IMAGES_OUT/layers/stage2.names") modules"

# --- 5. initramfs --------------------------------------------------------------
# Built from initramfs/ (busybox + adbd + our init).  Its Makefile copies every
# pool module into /lib/modules and writes etc/modules.load from stage1.names,
# so this must run after step 4.
say "5/8 initramfs (init + busybox/adbd + modules)"
make -C initramfs
ok "initramfs/initramfs.cpio.lz4 $(stat -c%s initramfs/initramfs.cpio.lz4) bytes"

# --- 6. device tree ------------------------------------------------------------
say "6/8 device tree (base dtb + xaga.dtbo) + overlay check"
./scripts/dtb.sh all >/dev/null
./scripts/check-dtb.sh | tail -3
ok "dtb $(stat -c%s ../out/dtb/xiaomi_mt6895_common.dtb) / dtbo $(stat -c%s ../out/dtb/xaga.dtbo) bytes"

# --- 7. images -----------------------------------------------------------------
say "7/8 pack images"

# boot.img: kernel + our own initramfs (not the stock Android GKI ramdisk)
BOOT_RAMDISK=$WS/kernel/xaga/initramfs/initramfs.cpio.lz4 \
    ./scripts/pack-all.sh boot >/dev/null
ok "boot.img $(stat -c%s "$IMAGES_OUT/boot.img") bytes"

# vendor_boot.img: stock skeleton + OUR base DTB (raw FDT, not dt_table).
# Stock ramdisk / bootconfig / cmdline are reused byte-identically; only the
# dtb slot and the appended console args differ.
if [ -f "$STOCK_VBOOT" ]; then
    ./scripts/pack-vendor-boot-xaga.sh extract "$STOCK_VBOOT" "$VBOOT_WORK" >/dev/null
    VENDOR_CMDLINE=${VENDOR_CMDLINE:-"$(cat "$VBOOT_WORK/cmdline.txt") console=tty0 ignore_loglevel"}
    ./scripts/pack-vendor-boot-xaga.sh pack \
        -o "$IMAGES_OUT/vendor_boot.img" \
        --dtb "$WS/../out/dtb/xiaomi_mt6895_common.dtb" \
        --ramdisk "$VBOOT_WORK/vendor_ramdisk.lz4" \
        --bootconfig "$VBOOT_WORK/bootconfig.bin" \
        --cmdline "$VENDOR_CMDLINE" >/dev/null
    ok "vendor_boot.img $(stat -c%s "$IMAGES_OUT/vendor_boot.img") bytes"
else
    echo "   WARN: STOCK_VBOOT=$STOCK_VBOOT not found, skipping vendor_boot"
fi

# dtbo.img: page size 4096 to match the stock dt_table
DTB_TABLE_PAGE=4096 ./scripts/pack-all.sh dtbo >/dev/null
ok "dtbo.img $(stat -c%s "$IMAGES_OUT/dtbo.img") bytes"

# vendor_dlkm.img: second-stage modules (EROFS). Only needed when a userspace
# init loads them; our initramfs ships every module in boot.img.
./scripts/pack-all.sh vendor_dlkm >/dev/null 2>&1 || true
if [ -f "$IMAGES_OUT/vendor_dlkm.img" ]; then
    ok "vendor_dlkm.img $(stat -c%s "$IMAGES_OUT/vendor_dlkm.img") bytes"
fi

# --- 8. report -----------------------------------------------------------------
say "8/8 outputs in $IMAGES_OUT"
printf '   %-18s %12s  %s\n' image bytes sha256
for f in boot.img vendor_boot.img dtbo.img vendor_dlkm.img; do
    [ -f "$IMAGES_OUT/$f" ] || continue
    printf '   %-18s %12s  %s\n' "$f" "$(stat -c%s "$IMAGES_OUT/$f")" \
        "$(sha256sum "$IMAGES_OUT/$f" | cut -c1-16)"
done

cat <<EOF

Next:
  # flash (device in fastboot)
  fastboot flash boot        $IMAGES_OUT/boot.img
  fastboot flash vendor_boot $IMAGES_OUT/vendor_boot.img
  fastboot flash dtbo        $IMAGES_OUT/dtbo.img
  fastboot reboot

  # bring-up log lives in vendor_boot_b (slot B, unused while booting A):
  #   init trace   @ offset 0
  #   kernel log   @ offset 32 MiB (whole 1 MiB ring)
  python3 $WS/../hw/xagapro/parse-vbootb-trace.py <readback-file>
EOF
