# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: OSS 树把本目录的 obj- 规则与 include 全部注释掉了（0 条有效规则），
# 而 out/.config 里 PMIC_LBAT_SERVICE / MTK_*_POWER_THROTTLING 全是 =m。
# 对象清单照 5.10 基线 drivers/misc/mediatek/power_throttling/Makefile，
# 另补 6.12 新增的 apu/gpu/hw/dual_lbat/lvsys 源文件（符号见同目录 Kconfig）。

ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/power_throttling/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq/v2/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sched/core_ctl/

ifeq ($(CONFIG_MTK_GCOV_KERNEL),y)
GCOV_PROFILE_mtk_bp_thl.o := y
endif

obj-$(CONFIG_PMIC_LBAT_SERVICE)			+= pmic_lbat_service.o
obj-$(CONFIG_PMIC_DUAL_LBAT_SERVICE)		+= pmic_dual_lbat_service.o
obj-$(CONFIG_PMIC_LVSYS_NOTIFY)			+= pmic_lvsys_notify.o
obj-$(CONFIG_MTK_BATTERY_OC_POWER_THROTTLING)	+= mtk_battery_oc_throttling.o
obj-$(CONFIG_MTK_BATTERY_PERCENT_THROTTLING)	+= mtk_bp_thl.o
obj-$(CONFIG_MTK_BATTERY_PERCENT_THROTTLING_DEBUG) += mtk_bp_thl_dbg.o
obj-$(CONFIG_MTK_DYNAMIC_LOADING_POWER_THROTTLING) += mtk_dynamic_loading_throttling.o
obj-$(CONFIG_MTK_LOW_BATTERY_POWER_THROTTLING)	+= mtk_low_battery_throttling.o
obj-$(CONFIG_MTK_MD_POWER_THROTTLING)		+= mtk_md_power_throttling.o
obj-$(CONFIG_MTK_CPU_POWER_THROTTLING)		+= mtk_cpu_power_throttling.o
obj-$(CONFIG_MTK_GPU_POWER_THROTTLING)		+= mtk_gpu_power_throttling.o
obj-$(CONFIG_MTK_APU_POWER_THROTTLING)		+= mtk_apu_power_throttling.o
obj-$(CONFIG_MTK_HW_POWER_THROTTLING)		+= mtk_hw_power_throttling.o
