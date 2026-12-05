# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: vendor copy of the in-tree MediaTek XS-PHY driver
# (drivers/phy/mediatek/phy-mtk-xsphy.c) carrying the xaga bootloader UTMI
# override clean-up in u2_phy_instance_power_on().  Mirrors the
# `obj-$(CONFIG_DEVICE_MODULES_PHY_MTK_XSPHY) += phy-mtk-xsphy.o` rule from
# kernel-6.12/drivers/phy/mediatek/Makefile, renamed so it cannot collide
# with the in-tree phy-mtk-xsphy.ko nor with the 4875-line MTK vendor
# xsphy in drivers/phy/mediatek/.
#
# phy-mtk-io.h is copied next to the source because the in-tree driver
# includes it with "phy-mtk-io.h"; the vendor copy in drivers/phy/mediatek/
# is a different (extended) header that this driver was not built against.

obj-$(CONFIG_DEVICE_MODULES_PHY_MTK_XSPHY_XAGA) += phy-mtk-xsphy_xaga.o

phy-mtk-xsphy_xaga-y := phy-mtk-xsphy.o
