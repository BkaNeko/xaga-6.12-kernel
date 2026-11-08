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

# XAGA-PORT: slbc —— OSS drop 里这一段被写坏（`obj-$(CONFIG_X}` 少右括号、ifneq 用错语法），
# make 直接报 "未终止的变量引用"。按本目录 BUILD.bazel 的 define_mgk_ddk_ko() 逐个恢复：
#   mtk_slbc(slbc.c) / slbc_trace(slbc_trace.c) / slbc_ipi(slbc_ipi.c) / mmsram(mmsram.c)
#   + 每芯片一份 slbc_mtXXXX.c
obj-$(CONFIG_MTK_SLBC)        += mtk_slbc.o
mtk_slbc-y                    := slbc.o
obj-$(CONFIG_MTK_SLBC)        += slbc_trace.o slbc_ipi.o mmsram.o
obj-$(CONFIG_MTK_SLBC_MT6895) += slbc_mt6895.o
obj-$(CONFIG_MTK_SLBC_MT6893) += slbc_mt6893.o

ccflags-y += -I$(src)
