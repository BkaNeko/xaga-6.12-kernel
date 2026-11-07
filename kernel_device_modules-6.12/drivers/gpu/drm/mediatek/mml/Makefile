# SPDX-License-Identifier: GPL-2.0
#
# Copyright (C) 2021 MediaTek Inc.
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
# XAGA-PORT: 本文件在 OSS drop 里 ccflags/obj 规则被整体注释（0 条 obj- 生效，
# 导致 mml_drm_submit_timeout 等符号无人提供）。这里按本目录 BUILD.bazel 的
# define_mgk_ddk_ko 源清单重建 obj 规则：
#   mtk-mml            -> 38 个 .c（含 / 不含 mmp、test 按 config 条件）
#   mtk-mml-<platform> -> mtk-mml-tp-<platform>.c（本机只保留 mt6895）

ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/drm/mediatek/mediatek_v2 \
             -I$(DEVICE_MODULES_PATH)/drivers/gpu/drm/mediatek/dpc \
             -I$(DEVICE_MODULES_PATH)/drivers/devfreq \
             -I$(DEVICE_MODULES_PATH)/drivers/dma-buf/heaps/ \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mmdvfs \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/smi \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat \
             -I$(DEVICE_MODULES_PATH)/drivers/iommu \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mtk-interconnect \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/cmdq/mailbox \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/slbc \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mmp \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/tinysys_scmi \
             -I$(DEVICE_MODULES_PATH)/drivers/iommu/arm/arm-smmu-v3 \
             -I$(DEVICE_MODULES_PATH)/drivers/media/platform/mtk-vcodec \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mminfra/ \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/aee/aed \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/hwccf/include \
             -I$(DEVICE_MODULES_PATH)/drivers/interconnect/mediatek

ifneq ($(filter y m, $(CONFIG_MTK_MME_SUPPORT)),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mme
endif

ccflags-y += -DMML_STASH_SUPPORT

ifeq ($(strip $(MGK_INTERNAL)),true)
ccflags-y += -DMML_DL_SUPPORT
ccflags-y += -DMML_IR_SUPPORT
endif

# CONFIG_MTK_MML_LEGACY 与 CONFIG_MTK_MML 互斥（xaga 用 MTK_MML）
obj-$(CONFIG_MTK_MML_LEGACY) += mtk-mml-legacy.o
mtk-mml-legacy-y := mtk-mml.o

obj-$(CONFIG_MTK_MML) += mtk-mml.o

mtk-mml-y += mtk-mml-driver.o
mtk-mml-y += mtk-mml-core.o
mtk-mml-y += mtk-mml-tile.o
mtk-mml-y += mtk-mml-pq-core.o
mtk-mml-y += mtk-mml-monitor.o
mtk-mml-y += mtk-mml-adaptor.o
mtk-mml-y += mtk-mml-drm-adaptor.o
mtk-mml-y += mtk-mml-dle-adaptor.o
mtk-mml-y += mtk-mml-m2m-adaptor.o
mtk-mml-y += mtk-mml-buf.o
mtk-mml-y += mtk-mml-sys.o
mtk-mml-y += tile_core.o
mtk-mml-y += tile_mdp_func.o
mtk-mml-y += DpTileScaler.o
# device components
mtk-mml-y += mtk-mml-aal.o
mtk-mml-y += mtk-mml-color.o
mtk-mml-y += mtk-mml-fg.o
mtk-mml-y += mtk-mml-fg-fw.o
mtk-mml-y += mtk-mml-hdr.o
mtk-mml-y += mtk-mml-mutex.o
mtk-mml-y += mtk-mml-rdma.o
mtk-mml-y += mtk-mml-rsz.o
mtk-mml-y += mtk-mml-rsz-fw.o
mtk-mml-y += mtk-mml-pq-rdma.o
mtk-mml-y += mtk-mml-pq-birsz.o
mtk-mml-y += mtk-mml-pq-birsz-fw.o
mtk-mml-y += mtk-mml-tcc.o
mtk-mml-y += mtk-mml-tdshp.o
mtk-mml-y += mtk-mml-wrot.o
mtk-mml-y += mtk-mml-rrot.o
mtk-mml-y += mtk-mml-merge.o
mtk-mml-y += mtk-mml-c3d.o
mtk-mml-y += mtk-mml-dpc.o
mtk-mml-y += mtk-mml-wdma.o
mtk-mml-y += mtk-mml-chist.o
mtk-mml-y += mtk-mml-dbgtp.o
mtk-mml-y += mtk-mml-mat-fw.o
# mml call sspm support
mtk-mml-y += mtk-mml-scmi.o

ifneq (,$(strip $(CONFIG_MMPROFILE)))
mtk-mml-y += mtk-mml-mmp.o
endif

ifeq ($(strip $(CONFIG_MTK_MML_DEBUG)),y)
mtk-mml-y += mtk-mml-test.o
endif

# 平台 tp 模块（BUILD.bazel: platforms = mt6878/mt6881/mt6895/mt6991/mt6993）
ifneq ($(wildcard $(src)/mtk-mml-tp-mt6895.c),)
obj-$(CONFIG_MTK_MML) += mtk-mml-mt6895.o
mtk-mml-mt6895-y := mtk-mml-tp-mt6895.o
endif
