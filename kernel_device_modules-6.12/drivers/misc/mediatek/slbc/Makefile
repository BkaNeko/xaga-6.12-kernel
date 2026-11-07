#
# Copyright (C) 2015 MediaTek Inc.
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License version 2 as
# published by the Free Software Foundation.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details.
#

ccflags-y += \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/tinysys_scmi/ \
	-I$(DEVICE_MODULES_PATH)/drivers/dma-buf/heaps \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm/v3 \
	-I$(srctree)/include \
	-I$(src) \

ifeq ($(CONFIG_MTK_L3C_PART),y)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/l3c_part
endif

ifneq (strip $(CONFIG_MTK_SLBC),)
obj-$(CONFIG_MTK_SLBC} += mtk_slbc.o
#mtk_slbc-y += slbc.o
endif

ifneq ($(wildcard $(src)/slbc_mt6895.c),)
obj-$(CONFIG_MTK_SLBC_MT6895} += slbc_mt6895.o
endif

ifneq ($(wildcard $(src)/slbc_mt6991.c),)
obj-$(CONFIG_MTK_SLBC_MT6991} += slbc_mt6991.o
endif

ifneq ($(wildcard $(src)/slbc_mt6993.c),)
obj-$(CONFIG_MTK_SLBC_MT6993} += slbc_mt6993.o
endif

obj-$(CONFIG_MTK_SLBC_IPI} += slbc_ipi.o
obj-$(CONFIG_MTK_SLBC_TRACE} += slbc_trace.o

obj-$(CONFIG_MTK_SLBC_MMSRAM} += mmsram.o


# XAGA-PORT: slbc -- 原文件把 obj 规则全注释且用了错误的 ${CONFIG_x} 写法（make 不认），
# 依据本目录 BUILD.bazel：mtk_slbc(slbc.c) / slbc_trace / slbc_ipi / mmsram + 每芯片 slbc_mtXXXX。
obj-$(CONFIG_MTK_SLBC)        += mtk_slbc.o
obj-$(CONFIG_MTK_SLBC)        += slbc_trace.o slbc_ipi.o mmsram.o
obj-$(CONFIG_MTK_SLBC_MT6895) += slbc_mt6895.o
