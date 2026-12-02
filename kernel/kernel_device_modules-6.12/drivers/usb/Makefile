# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: vendor USB controller drivers.  The OSS drop never shipped a
# drivers/usb/Makefile, so nothing under this directory was reachable from
# the vendor Kbuild (MTK's legacy 5.10-style drivers/usb/mtu3/ has only a
# BUILD.bazel and is intentionally left alone / unbuilt).
#
# mtu3_xaga/ is the vendor copy of the in-tree drivers/usb/mtu3 with the
# xaga force-vbus and PHY hand-off changes (see mtu3_xaga/Kconfig).  The
# actual module is gated inside mtu3_xaga/Makefile by
# CONFIG_DEVICE_MODULES_USB_MTU3_XAGA, so descend with obj-y (same reason as
# drivers/phy/mediatek/Makefile: keeps this directory out of the per-directory
# build list so mtu3_xaga/ is built on its own).

obj-y += mtu3_xaga/
