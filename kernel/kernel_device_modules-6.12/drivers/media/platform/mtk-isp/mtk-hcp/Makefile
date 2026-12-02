#
# Copyright (C) 2018 MediaTek Inc.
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

subdir-ccflags-y += -Werror
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/m4u/2.4
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/m4u/$(MTK_PLATFORM)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mtk-interconnect/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/media/platform/mtk-isp/imgsys/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/media/platform/mtk-isp/imgsys
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/media/platform/mtk-isp/mtk-hcp
ccflags-y += -I$(srctree)/include/media

ifeq ($(CONFIG_MTK_ION),y)
    ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/staging/android/mtk_ion/
    ccflags-y  += -I$(DEVICE_MODULES_PATH)/drivers/staging/android/mtk_ion/mtk/
else
    ccflags-$(CONFIG_ION) += -I$(DEVICE_MODULES_PATH)/drivers/staging/android/aosp_ion/
endif

ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat/$(MTK_PLATFORM)/include/ \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat/ \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/ \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/iommu/ \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/slbc/ \
             -I$(DEVICE_MODULES_PATH)/drivers/dma-buf/heaps/ \
             -I$(DEVICE_MODULES_PATH)/drivers/iommu
mtk_hcp-objs := \
mtk-hcp.o \
mtk-hcp_isp71.o \
mtk-hcp_isp7s.o \
mtk-hcp_kernelfence.o \
mtk-hcp_isp7sp.o
#mem/hcp_videobuf2-memops.o \
#mem/hcp_videobuf2-vmalloc.o \
#mem/hcp_videobuf2-dma-contig.o

obj-${CONFIG_VIDEO_MTK_ISP_HCP} += mtk_hcp.o

# XAGA-PORT: 6.12 适配（本目录代码来自 5.10 口径，只补 Makefile 层面的差异）
#
# 1) KCFLAGS 里的 -I$(OUT)/vendor-inc 是按 scripts/vendor-includes.txt 扁平化的
#    466 个目录，里面 videobuf2-dma-contig.h 被 mtk-dpe/isp_7sp 的同名头占了，
#    于是 mtk-hcp.c 拿不到 6.12 的 vb2_dma_contig_memops 声明
#    （error: use of undeclared identifier 'vb2_dma_contig_memops'）。
#    LINUXINCLUDE 在 c_flags 里排在 KCFLAGS 之前，把内核 media 头提上去。
LINUXINCLUDE := -I$(srctree)/include/media $(LINUXINCLUDE)
#
# 2) mtk-hcp.h 里按值持有 struct cdev，却没有自己 include <linux/cdev.h>
#    （5.10 时代靠 fs.h 传递，6.12 的 fs.h 只有前向声明：
#     error: field has incomplete type 'struct cdev'）。统一 -include 补上。
ccflags-y += -include linux/cdev.h
