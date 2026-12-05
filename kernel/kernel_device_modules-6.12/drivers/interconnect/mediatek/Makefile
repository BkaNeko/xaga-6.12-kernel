# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 本文件在 OSS drop 里只剩一行 SPDX，obj 规则被整段删空（0 条 obj 生效），
# 导致所有 mmqos-* / mtk-emi / mtk-emibus-icc 模块都不产出。这里按本目录 BUILD.bazel
# 的 define_mgk_ddk_ko 源清单 + 5.10 基线重建。
# 上游门控：interconnect/Makefile 的 obj-$(CONFIG_DEVICE_MODULES_INTERCONNECT_MTK) += mediatek/（=y）

ccflags-y += -I$(src)
ccflags-y += -I$(srctree)/drivers/interconnect
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/iommu
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mtk-interconnect
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/qos
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/rv
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mmdvfs
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/soc/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mm_monitor
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/smi

# ---- EMI / EMI-bus interconnect ---------------------------------------------
obj-$(CONFIG_INTERCONNECT_MTK_EMI) += mtk-emi.o
obj-$(CONFIG_INTERCONNECT_MTK_EMI) += mtk-emibus-icc.o

# ---- MMQOS 公共层 ------------------------------------------------------------
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_COMMON) += mmqos-common.o
mmqos-common-objs := mmqos-mtk.o mmqos-hrt.o mmqos-test.o
ifneq (,$(filter y m,$(CONFIG_MTK_MMQOS_VCP)))
mmqos-common-objs += mmqos-vcp.o mmqos-mmup.o
endif

# ---- MMQOS 平台层（只对目录里真实存在 .c 的平台生成规则）---------------------
ifneq ($(wildcard $(src)/mmqos-mt6761.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6761) += mmqos-mt6761.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6765.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6765) += mmqos-mt6765.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6768.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6768) += mmqos-mt6768.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6781.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6781) += mmqos-mt6781.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6789.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6789) += mmqos-mt6789.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6833.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6833) += mmqos-mt6833.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6853.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6853) += mmqos-mt6853.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6855.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6855) += mmqos-mt6855.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6858.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6858) += mmqos-mt6858.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6877.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6877) += mmqos-mt6877.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6881.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6881) += mmqos-mt6881.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6893.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6893) += mmqos-mt6893.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6895.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6895) += mmqos-mt6895.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6991.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6991) += mmqos-mt6991.o
endif
ifneq ($(wildcard $(src)/mmqos-mt6993.c),)
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_MT6993) += mmqos-mt6993.o
endif
