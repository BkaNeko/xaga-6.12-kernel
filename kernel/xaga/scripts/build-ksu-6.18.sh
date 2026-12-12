#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
KSU_SRC=$(realpath "${1:?path to a full KernelSU v3.3.2 checkout}")
D=$PWD/out/xaga-ksu-config
mkdir -p "$D"
export XAGA_KERNEL_SERIES=6.18 KERNEL_SRC=$PWD/kernel-6.18 OUT=$PWD/out/gki-device-6.18-ksu
export KCONFIG_EXT_PREFIX=$PWD/kernel/kernel_device_modules-6.12/
source kernel/xaga/scripts/toolchain.sh
test "$(git -C "$KSU_SRC" rev-parse HEAD)" = fdd2012b811825045f757d6dc502707558f140f7
[ "$(git -C "$KERNEL_SRC" rev-parse HEAD)" = 58e1a36bc54cdd07a88ad6196c92340ba2797a9f ]
[ "$(git -C "$KSU_SRC" rev-list --count HEAD)" = 2767 ]
if [ ! -e "$OUT" ]; then cp -a --reflink=auto out/gki-device-6.18 "$OUT"; fi
ln -s "$KSU_SRC/kernel" "$KERNEL_SRC/xaga_ksu"
trap 'unlink "$KERNEL_SRC/xaga_ksu"' EXIT
cat "$KERNEL_SRC/Kconfig" >"$D/Kconfig"
echo 'source "xaga_ksu/Kconfig"' >>"$D/Kconfig"
args=( -C "$KERNEL_SRC" O="$OUT" ARCH=arm64 LLVM="$LLVM" RUSTC="$RUSTC" BINDGEN="$BINDGEN" KBUILD_KCONFIG="$D/Kconfig" ARCH_DRIVERS=xaga_ksu/ )
"$KERNEL_SRC/scripts/config" --file "$OUT/.config" "${REBOOT_MODE_OPT:--e}" SYSCON_REBOOT_MODE
make "${args[@]}" olddefconfig
grep '^CONFIG_KSU=y' "$OUT/.config"
make "${args[@]}" -j"${JOBS:-16}" Image modules
bash kernel/xaga/scripts/gki-6.18-build.sh audit
cmp out/gki-device-6.18/include/config/kernel.release "$OUT/include/config/kernel.release"
grep -E ' [Tt] kernelsu_init$' "$OUT/System.map"
