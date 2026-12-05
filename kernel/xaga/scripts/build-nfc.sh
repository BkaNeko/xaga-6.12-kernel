#!/bin/bash
# Build the NXP NFC/eSE providers needed before Android's eSE HAL starts.
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
source "$WS/kernel/xaga/scripts/toolchain.sh"
export OUT=${OUT:-$WS/out}
bash "$WS/kernel/xaga/scripts/build-vendor-one.sh" drivers/misc/mediatek/nfc
mkdir -p "$OUT/vb-modules"
while read -r module; do
  case "$module" in
    nxp_i2c) dir=nxp-i2c ;;
    p73) dir=p73-spi ;;
    *) echo "Unknown NFC module: $module" >&2; exit 1 ;;
  esac
  "${CLANG:-/usr}/bin/llvm-strip" --strip-debug \
    "$WS/kernel/kernel_device_modules-6.12/drivers/misc/mediatek/nfc/$dir/$module.ko" \
    -o "$OUT/vb-modules/$module.ko"
done < "$WS/kernel/xaga/scripts/nfc/xaga-nfc-stage.names"
