# SPDX-License-Identifier: GPL-2.0-only
#
# Phy drivers for Mediatek devices
#
# XAGA-PORT: the OSS drop shipped this directory with BUILD.bazel only (no
# Makefile), so none of the MTK vendor PHY drivers here were ever reachable
# from the vendor Kbuild.  Only the xaga XS-PHY copy is wired for now; the
# sibling drivers (phy-mtk-tphy.c, phy-mtk-ufs.c, ...) stay as-is until
# their rules are restored from BUILD.bazel.
#
# xsphy_xaga/ is the vendor copy of the in-tree phy-mtk-xsphy with the
# bootloader UTMI-override clean-up (see xsphy_xaga/Kconfig).  The actual
# module is gated inside xsphy_xaga/Makefile by
# CONFIG_DEVICE_MODULES_PHY_MTK_XSPHY_XAGA, so descend with obj-y: the
# per-directory vendor build (scripts/build-vendor.sh) treats a directory
# whose Makefile mentions an =m CONFIG as a build unit and then drops all of
# its subdirectories -- using obj-y here keeps this directory out of that
# list so xsphy_xaga/ is built on its own.

obj-y += xsphy_xaga/

# Restore the UFS PHY target from BUILD.bazel; the host is a real dependency.
obj-$(CONFIG_DEVICE_MODULES_PHY_MTK_UFS) += phy-mtk-ufs.o
CFLAGS_phy-mtk-ufs.o += -I$(DEVICE_MODULES_PATH)/drivers/ufs
