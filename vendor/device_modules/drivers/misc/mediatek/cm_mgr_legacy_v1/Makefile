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
# XAGA-PORT: 这个 Makefile 被 OSS drop 删得只剩版权头（连 ccflags 都没留）。
# 按本目录 BUILD.bazel 重建 classic Kbuild。注意 xaga 走的是 legacy_v1 这一代
# （kernel/kleaf/mgk_64.bzl: entry_level_legacy 段把 cm_mgr 那套 pop 掉，
#  换成 cm_mgr_legacy_v1:mtk_cm_mgr_legacy_v1 / mtk_cm_ipi_legacy_v1 /
#  mtk_cm_mgr_mt6895(mt6895)），原厂 vendor_dlkm 里的三个 ko 也就是
#  mtk_cm_ipi.ko / mtk_cm_mgr.ko / mtk_cm_mgr_mt6895.ko。
#
# 模块名沿用原厂 ko 名（mgk_64.bzl 的 module 列表写的是
# cm_mgr_legacy_v1/mtk_cm_mgr.ko，不是 mtk_cm_mgr_legacy_v1.ko）：
#   mtk_cm_ipi.ko           <- mtk_cm_ipi.c
#   mtk_cm_mgr.ko           <- mtk_cm_mgr_common.c
#   mtk_cm_mgr_mt6895.ko    <- mtk_cm_mgr_mt6895.c

ccflags-y += -iquote$(src)

ccflags-y += \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/cm_mgr_legacy_v1 \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/tinysys_scmi \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/qos \
	-I$(DEVICE_MODULES_PATH)/drivers/gpu/drm/mediatek/mediatek_v2 \
	-I$(DEVICE_MODULES_PATH)/drivers/thermal/mediatek \
	-I$(srctree)/include

ifeq ($(CONFIG_MTK_TINYSYS_SSPM_V2),y)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm/v2
endif

# XAGA-PORT: mtk_cm_ipi —— cm_mgr 与 MCUSYS 之间的 IPI 层。
# BUILD.bazel: name="mtk_cm_ipi_legacy_v1", srcs=["mtk_cm_ipi.c"]。
obj-$(CONFIG_MTK_CM_IPI) += mtk_cm_ipi.o

# XAGA-PORT: mtk_cm_mgr —— cm_mgr 公共层，导出 cm_mgr_* 系列
# （fpsgo / power_throttling 依赖）。BUILD.bazel: name="mtk_cm_mgr_legacy_v1",
# srcs=["mtk_cm_mgr_common.c"]，故 -y 只含该单文件。
obj-$(CONFIG_MTK_CM_MGR_LEGACY_V1) += mtk_cm_mgr.o
mtk_cm_mgr-y := mtk_cm_mgr_common.o

# XAGA-PORT: 各平台实现。BUILD.bazel 里每个平台一个独立 ko target，
# srcs 单文件，故直接用同名 obj 规则。
ifneq ($(wildcard $(src)/mtk_cm_mgr_mt6781.c),)
obj-$(CONFIG_MTK_CM_MGR_MT6781) += mtk_cm_mgr_mt6781.o
endif
ifneq ($(wildcard $(src)/mtk_cm_mgr_mt6789.c),)
obj-$(CONFIG_MTK_CM_MGR_MT6789) += mtk_cm_mgr_mt6789.o
endif
ifneq ($(wildcard $(src)/mtk_cm_mgr_mt6833.c),)
obj-$(CONFIG_MTK_CM_MGR_MT6833) += mtk_cm_mgr_mt6833.o
endif
ifneq ($(wildcard $(src)/mtk_cm_mgr_mt6853.c),)
obj-$(CONFIG_MTK_CM_MGR_MT6853) += mtk_cm_mgr_mt6853.o
endif
ifneq ($(wildcard $(src)/mtk_cm_mgr_mt6855.c),)
obj-$(CONFIG_MTK_CM_MGR_MT6855) += mtk_cm_mgr_mt6855.o
endif
ifneq ($(wildcard $(src)/mtk_cm_mgr_mt6877.c),)
obj-$(CONFIG_MTK_CM_MGR_MT6877) += mtk_cm_mgr_mt6877.o
endif
ifneq ($(wildcard $(src)/mtk_cm_mgr_mt6893.c),)
obj-$(CONFIG_MTK_CM_MGR_MT6893) += mtk_cm_mgr_mt6893.o
endif
ifneq ($(wildcard $(src)/mtk_cm_mgr_mt6895.c),)
obj-$(CONFIG_MTK_CM_MGR_MT6895) += mtk_cm_mgr_mt6895.o
endif
ifneq ($(wildcard $(src)/mtk_cm_mgr_mt6768.c),)
obj-$(CONFIG_MTK_CM_MGR_MT6768) += mtk_cm_mgr_mt6768.o
endif
