# SPDX-License-Identifier: GPL-2.0
#
# Copyright (c) 2021 MediaTek Inc.
#

ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/iommu \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/iommu/ \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mach/$(MTK_PLATFORM)/include \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mdp/$(MTK_PLATFORM) \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mmp/ \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/smi/ \
             -I$(DEVICE_MODULES_PATH)/drivers/iommu/arm/arm-smmu-v3 \
             -I$(DEVICE_MODULES_PATH)/drivers/dma-buf/heaps/ \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/rv/ \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/include/ \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mminfra/

ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/cmdq/virtio

ifeq ($(CONFIG_VHOST_CMDQ),m)
ccflags-y += -I$(KERNEL_SRC)/include/
endif

ifneq ($(CONFIG_VIRTIO_CMDQ),m)
ccflags-$(CONFIG_DEBUG_FS) += -DCONFIG_CMDQ_MMPROFILE_SUPPORT
endif

ifneq ($(filter y m,$(CONFIG_MICROTRUST_TEE_SUPPORT)),)
include $(DEVICE_MODULES_PATH)/drivers/tee/teei/Makefile.include
endif

ifneq ($(filter y m,$(CONFIG_TRUSTONIC_TEE_SUPPORT)),)
include $(DEVICE_MODULES_PATH)/drivers/tee/gud/Makefile.include
endif

ifneq ($(filter y m,$(CONFIG_MTK_GZ_TZ_SYSTEM)),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/geniezone/public
ccflags-y += -DCMDQ_SECURE_MTEE_SUPPORT

ccflags-y += -DCMDQ_SECURE_SUPPORT

ccflags-y += -DCMDQ_SECURE_CPR_SUPPORT

# XAGA-PORT: 安全通道（MTEE/PKVM）模块，跟随 geniezone 一起编
obj-$(CONFIG_MTK_CMDQ_MBOX_EXT) += cmdq-sec-drv.o
cmdq-sec-drv-y := cmdq_sec_mtee.o cmdq_sec_pkvm.o cmdq-sec-mailbox.o cmdq-sec-helper.o
endif

#ccflags-y += -DCMDQ_SKIP_BY_CMDQ_BUILT
ccflags-y += -DCMDQ_DCACHE_INVAL

# XAGA-PORT: 本文件在 OSS drop 里 obj 规则被整段删除（只剩 ccflags-y，0 条 obj 规则生效），
# cmdq_pkt_*/cmdq_mbox_*/cmdq_util_* 全部无人提供。这里按本目录 BUILD.bazel 的
# define_mgk_ddk_ko 源清单 + 5.10 基线重建：
#   mtk-cmdq-drv-ext  -> mtk-cmdq-mailbox-ext.c / mtk-cmdq-helper-ext.c / cmdq-util.c
#   cmdq-sec-drv      -> 见上面 geniezone 块
#   cmdq-platform-<p> -> cmdq-platform-<p>.c（本机只保留 mt6895）
#   cmdq-test         -> cmdq-test.c（CONFIG_MTK_CMDQ_DEBUG 控制）
obj-$(CONFIG_MTK_CMDQ_MBOX_EXT) += mtk-cmdq-drv-ext.o
mtk-cmdq-drv-ext-y := mtk-cmdq-mailbox-ext.o mtk-cmdq-helper-ext.o cmdq-util.o

ifneq ($(wildcard $(src)/cmdq-platform-mt6895.c),)
obj-$(CONFIG_MTK_CMDQ_MBOX_EXT) += cmdq-platform-mt6895.o
endif

obj-$(CONFIG_MTK_CMDQ_DEBUG) += cmdq-test.o
