#!/bin/bash
# xaga 6.12 构建驱动（复刻 MTK gen_build_config.py 的配置合成链）
#   用法: ./scripts/build.sh {defconfig|build|image|modules|clean}
#   依赖: prebuilts/clang/host/linux-x86/clang-r536225（见 README）
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
CLANG=${CLANG:-/home/zhaoqing412/pt/xaga6-12/prebuilts/clang/host/linux-x86/clang-r536225}
KERNEL=$WS/kernel-6.12
DMREL=kernel_device_modules-6.12
DM=$WS/$DMREL
OUT=${OUT:-$WS/../out}
DEVICE_CFG=${DEVICE_CFG:-$DM/kernel/configs/prague.config}

export PATH=$CLANG/bin:$PATH
export ARCH=arm64 LLVM=1 LLVM_IAS=1
export KCONFIG_EXT_PREFIX=$DM/
export DEVICE_MODULES_REL_DIR=../$DMREL
export DEVICE_MODULES_PATH='$(srctree)/'$DMREL
export DEVCIE_MODULES_INCLUDE='-I$(srctree)/'$DMREL'/include'
JOBS=${JOBS:-$(nproc)}
KMAKE=(make -C "$KERNEL" O="$OUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 WERROR=0 -j"$JOBS")

case "${1:-build}" in
  defconfig)
    rm -rf "$OUT"; mkdir -p "$OUT"
    "${KMAKE[@]}" gki_defconfig
    ( cd "$OUT" && bash "$KERNEL/scripts/kconfig/merge_config.sh" -m .config \
        "$DM/arch/arm64/configs/mgk_64_k612_defconfig" \
        "$DEVICE_CFG" \
        "$DM/kernel/configs/sign.config" \
        "$DM/kernel/configs/xaga_bringup.config" )
    "${KMAKE[@]}" olddefconfig
    echo "== =y: $(grep -c '=y$' "$OUT/.config")  =m: $(grep -c '=m$' "$OUT/.config")"
    ;;
  build)   "${KMAKE[@]}" Image modules dtbs ;;
  image)   "${KMAKE[@]}" Image ;;
  modules) "${KMAKE[@]}" modules ;;
  clean)   "${KMAKE[@]}" mrproper || true; rm -rf "$OUT" ;;
  *)       echo "usage: $0 {defconfig|build|image|modules|clean}"; exit 1 ;;
esac
