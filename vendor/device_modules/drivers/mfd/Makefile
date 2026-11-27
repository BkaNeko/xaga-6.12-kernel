# SPDX-License-Identifier: GPL-2.0

ifdef CONFIG_GRT_HYPERVISOR
obj-$(CONFIG_MFD_MT6685)	+= hyp-mt6685-core.o
obj-$(CONFIG_MFD_MTK_SPMI_PMIC)	+= hyp-mtk-spmi-pmic.o
else
obj-$(CONFIG_MFD_MTK_SPMI_PMIC)	+= mtk-spmi-pmic.o
# XAGA-PORT: OSS drop 只在 CONFIG_GRT_HYPERVISOR 下编 hyp 变体，正常路径
# 根本没编 mt6685-core，导致 /spmi@1c804000/mt6685_mfd 无驱动、rtc/充电/auxadc
# 全部拿不到父设备。这里补正常路径。
obj-$(CONFIG_MFD_MT6685)	+= mt6685-core.o
obj-$(CONFIG_MT6685_AUDCLK)	+= mt6685-audclk.o
endif

obj-$(CONFIG_REGULATOR_MT6362)	+= mt6362-core.o
# XAGA-PORT: mfd-mt6375（mt6375.c 存在、Kconfig 有符号，但 Makefile 没有规则）
obj-$(CONFIG_MFD_MT6375)	+= mt6375.o
