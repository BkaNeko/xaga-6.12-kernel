#!/bin/bash
# XAGA-PORT: build the subpmic extdev_io class.
# The OSS drop ships subpmic/extdev_io_class.c but neither a Makefile nor a
# parent obj rule; rt5133-regulator needs devm_extdev_io_device_register.
set -e
DM=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)
F=$DM/drivers/misc/mediatek/Makefile
M=$DM/drivers/misc/mediatek/subpmic/Makefile
grep -q 'XAGA-PORT: subpmic-extdev' "$F" && [ -f "$M" ] && { echo "已打过补丁"; exit 0; }
if [ ! -f "$M" ]; then
  cat > "$M" <<'MK'
# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: restored from the 5.10 XagaForge tree; the OSS 6.12 drop has
# the sources but no Makefile.  extdev_io_class is needed by rt5133-regulator.
obj-$(CONFIG_MTK_SUBPMIC_DEBUGFS)	+= generic_debugfs.o
obj-$(CONFIG_MTK_SUBPMIC_MISC)		+= extdev_io_class.o
obj-$(CONFIG_MT6360_DBG)		+= mt6360-dbg.o
obj-$(CONFIG_MT6375_DBG)		+= mt6375-dbg.o
MK
fi
grep -q 'XAGA-PORT: subpmic-extdev' "$F" || cat >> "$F" <<'MK'

# XAGA-PORT: subpmic-extdev -- extdev_io_class 供 rt5133-regulator 使用
obj-$(CONFIG_MTK_SUBPMIC_MISC) += subpmic/
MK
echo "已接入 subpmic/extdev_io_class"
