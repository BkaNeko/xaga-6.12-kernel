# SPDX-License-Identifier: GPL-2.0

subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/typec/tcpc
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/power/supply/

obj-$(CONFIG_MTK_USB_TYPEC_MUX) += mux/

# XAGA-PORT: 原始 typec/Makefile 只挂了 mux/，没有进 tcpc/（tcpc/Makefile 本身也缺失）。
# tcpc/ 提供 tcpci_set_cc / tcpm_* 等 Type-C + USB PD 核心符号。
obj-$(CONFIG_TCPC_CLASS) += tcpc/

