#!/bin/bash
# XAGA-PORT: build the Goodix GF3626ZS9 SPI fingerprint driver.
# Source was ported from the XagaForge/Rengoku 6.12 module tree; the OSS
# prague vendor tree has no drivers/input/fingerprint directory at all.
set -e
DM=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)
K=$DM/Kconfig.ext
M=$DM/Makefile.ext
grep -q 'XAGA-PORT: goodix-fingerprint' "$K" && { echo "已打过补丁"; exit 0; }
grep -q 'drivers/input/fingerprint/Kconfig' "$K" || \
  printf '\n# XAGA-PORT: goodix-fingerprint -- GF3626ZS9 SPI 指纹驱动\nsource "$(KCONFIG_EXT_PREFIX)drivers/input/fingerprint/Kconfig"\n' >> "$K"
grep -q 'drivers/input/fingerprint/' "$M" || \
  printf '\n# XAGA-PORT: goodix-fingerprint\nobj-y += $(DEVICE_MODULES_PATH)/drivers/input/fingerprint/\n' >> "$M"
echo "已接入 goodix_cap 指纹驱动"
