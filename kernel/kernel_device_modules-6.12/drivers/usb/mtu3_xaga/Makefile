# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: vendor copy of the in-tree MediaTek USB3 dual-role controller
# (drivers/usb/mtu3) carrying the xaga force-vbus / PHY hand-off changes.
# Mirrors kernel-6.12/drivers/usb/mtu3/Makefile, with the dual-role and debugfs
# objects selected below (upstream gates them on USB_MTU3_{HOST,GADGET,DUAL_ROLE,
# DEBUG}, which are in-tree symbols and no longer exist once CONFIG_DEVICE_MODULES_USB_MTU3
# is turned off).  Produces mtu3_xaga.ko so it can never be confused with,
# or collide with, the in-tree mtu3.ko or MTK's legacy vendor mtu3.ko.
#
# Do NOT add -Werror here: the xaga vendor build relies on $(XAGA_WERROR)
# being empty during bring-up (scripts/patches/03-vendor-werror.sh).

# Queue/completion dev_dbg() calls run for every ADB packet. Keep them disabled
# by default and available through dynamic_debug without changing the GKI config.
ccflags-$(CONFIG_DYNAMIC_DEBUG_CORE) += -DDYNAMIC_DEBUG_MODULE

# mtu3_dr.h selects real implementations vs static-inline stubs with
# IS_ENABLED(CONFIG_DEVICE_MODULES_USB_MTU3_DUAL_ROLE).  Those are in-tree symbols that no
# longer exist once CONFIG_DEVICE_MODULES_USB_MTU3 is off, so define the one we hard-code.
ccflags-y += -DCONFIG_DEVICE_MODULES_USB_MTU3_DUAL_ROLE=1

# Our own headers must win over the flattened vendor-inc pool, which carries
# MTK's legacy mtu3.h of the same name.
ccflags-y += -I$(src)

# define_trace.h needs to know how to find our header
CFLAGS_mtu3_trace.o := -I$(src)

obj-$(CONFIG_DEVICE_MODULES_USB_MTU3_XAGA) += mtu3_xaga.o

# Dual role: host + gadget + role switch, always (matches the previous
# CONFIG_DEVICE_MODULES_USB_MTU3_DUAL_ROLE=y build).
mtu3_xaga-y := mtu3_plat.o
mtu3_xaga-y += mtu3_host.o
mtu3_xaga-y += mtu3_core.o mtu3_gadget_ep0.o mtu3_gadget.o mtu3_qmu.o
mtu3_xaga-y += mtu3_dr.o

ifneq ($(CONFIG_TRACING),)
	mtu3_xaga-y += mtu3_trace.o
endif

ifneq ($(CONFIG_DEBUG_FS),)
	mtu3_xaga-y += mtu3_debugfs.o
endif
