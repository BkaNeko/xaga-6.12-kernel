#
# Copyright (C) 2017 MediaTek Inc.
#
# XAGA-PORT: OSS 树把本目录 obj-/ccflags 全注释掉（0 条有效规则），而
# out/.config 里 MTK_PBM=m、MTK_PEAK_POWER_BUDGET=m。
# flashlight.ko 的 kicker_pbm_by_flash / kicker_ppb_request_power 由本目录提供。
# 对象清单照 5.10 基线 drivers/misc/mediatek/pbm/Makefile。

ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/pbm/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/cg_ppt/
# tinysys-scmi 头文件（该目录归属 display-port/config-audit，本处只加 -I 路径不修改其内容）
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/tinysys_scmi/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/power_throttling/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat/
# XAGA-PORT: mtk_pbm.c 需要 mtk_mdpm.h、mtk_peak_power_budget.c 需要 mcupm_ipi_id.h，
# 6.12 树里这两个头分别位于 mdpm_v1/inc 与 mcupm/include（5.10 基线同源）
# 与 5.10 基线一致：CONFIG_MTK_MDPM 用 mdpm/，否则退回 mdpm_v1/inc/
ifneq ($(strip $(CONFIG_MTK_MDPM)),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mdpm/
else
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mdpm_v1/inc/
endif
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mcupm/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq/v2/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpueb/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpueb/include/

obj-$(CONFIG_MTK_PBM)			+= mtk_pbm.o
obj-$(CONFIG_MTK_PEAK_POWER_BUDGET)	+= mtk_peak_power_budget.o
