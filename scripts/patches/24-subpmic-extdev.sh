#!/bin/bash
# XAGA-PORT: build the subpmic extdev_io class.
# The OSS drop ships subpmic/extdev_io_class.c but neither a Makefile nor a
# parent obj rule; rt5133-regulator needs devm_extdev_io_device_register.
set -e
DM=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../vendor/device_modules" && pwd)
F=$DM/drivers/misc/mediatek/Makefile
M=$DM/drivers/misc/mediatek/subpmic/Makefile
grep -q 'XAGA-PORT: subpmic-extdev' "$F" && [ -f "$M" ] && { echo "已打过补丁"; exit 0; }
if [ ! -f "$M" ]; then
  cat > "$M" <<'MK'
# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: the OSS drop ships extdev_io_class.c but no Makefile; subpmic is
# needed by rt5133-regulator (devm_extdev_io_device_register).
obj-$(CONFIG_MTK_SUBPMIC_MISC) += extdev_io_class.o
MK
fi
grep -q 'XAGA-PORT: subpmic-extdev' "$F" || cat >> "$F" <<'MK'

# XAGA-PORT: subpmic-extdev -- extdev_io_class 供 rt5133-regulator 使用
obj-$(CONFIG_MTK_SUBPMIC_MISC) += subpmic/
MK
echo "已接入 subpmic/extdev_io_class"
