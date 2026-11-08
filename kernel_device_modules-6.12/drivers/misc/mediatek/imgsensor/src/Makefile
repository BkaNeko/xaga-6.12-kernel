# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2020 MediaTek Inc.
# XAGA-PORT: 原始 obj 规则被注释（OSS drop），且 mt6895 走 isp6s。只恢复 xaga 需要的一套：
#   isp6s/（CONFIG_MTK_IMGSENSOR）  —— 其余 isp3_z/isp3_m/isp4_t/isp4_c/isp6s_mon/mou/lag 不编
# XAGA-PORT: 本版 .config 里 CONFIG_MTK_IMGSENSOR 未开、只开了
#   CONFIG_CUSTOM_KERNEL_IMGSENSOR="xaga*" + CONFIG_MTK_IMGSENSOR_PLATFORM_SUPPORT=y
# 因此以 CUSTOM_KERNEL_IMGSENSOR 非空作为兜底门控。

subdir-ccflags-y += \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/ \
	-I$(DEVICE_MODULES_PATH)/drivers/i2c/busses/ \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/ccu/inc \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/imgsensor/inc \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/cam_cal/inc \

ifneq (,$(filter $(CONFIG_MTK_IMGSENSOR), m y))
obj-$(CONFIG_MTK_IMGSENSOR) += isp6s/
else ifneq ($(strip $(CONFIG_CUSTOM_KERNEL_IMGSENSOR)),)
obj-m += isp6s/
endif

$(info imgsensor: CUSTOM_KERNEL_IMGSENSOR = $(CONFIG_CUSTOM_KERNEL_IMGSENSOR))
