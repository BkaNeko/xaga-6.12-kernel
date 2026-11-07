# SPDX-License-Identifier: GPL-2.0
subdir-ccflags-$(CONFIG_POWER_SUPPLY_DEBUG) := -DDEBUG
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/usb/usb20/
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/typec/tcpc/inc
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/power_throttling
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/power/supply/ufcs
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/power/supply/wireless_chg
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/drm/mediatek/mediatek_v2/mi_disp

ifeq ($(CONFIG_CHARGER_SGM41516D),m)
obj-$(CONFIG_CHARGER_SGM41516D) +=  mtk_chg_det.o
endif

# ---------------------------------------------------------------------------
# XAGA-PORT: 恢复被 6.12 OSS 树注释掉的充电框架接线（原第 12/14 行）。
# 用途：xaga 的 /charger、/xagapro_charger、&pdc 节点全部依赖 mtk_charger 框架，
#       不接线则 CONFIG_MTK_CHARGER=m 是空转（充电全栈不可用）。
# 对象清单来源：kernel_device_modules-6.12/drivers/power/supply/BUILD.bazel 的
#   define_mgk_ddk_ko(name="mtk_charger_framework"/"charger_class"/"adapter_class"/
#                        "mtk_charger_algorithm_class"/"mtk_pd_charging"/
#                        "mtk_pd_adapter"/"mtk_ufcs_adapter")
# 符号：全部挂在既有的 CONFIG_MTK_CHARGER 下（与 5.10 drivers/power/supply/
#       mediatek/Makefile 第 20 行同一取向），不新增 Kconfig 符号。
# ---------------------------------------------------------------------------
mtk_charger_framework-objs := mtk_charger.o mtk_charger_intf.o mtk_basic_charger.o \
			      mtk_pulse_charger.o mtk_adapter_switch.o \
			      step_jeita_charge.o pmic_voter.o charger_partition.o
mtk_pd_charging-objs := mtk_pd.o mtk_pd_hal.o

obj-$(CONFIG_MTK_CHARGER) += charger_class.o adapter_class.o mtk_charger_algorithm_class.o
obj-$(CONFIG_MTK_CHARGER) += mtk_charger_framework.o mtk_pd_charging.o \
			     mtk_pd_adapter.o mtk_ufcs_adapter.o
#obj-$(CONFIG_CHARGER_RT9465)	+= rt9465.o
#obj-$(CONFIG_BATTERY_MT6359P) += mt6359p_battery.o
#obj-$(CONFIG_DEVICE_MODULES_CHARGER_MT6360) += mt6360_charger.o
#obj-$(CONFIG_DEVICE_MODULES_CHARGER_MT6370)	+= mt6370-charger.o
#obj-$(CONFIG_DEVICE_MODULES_CHARGER_MT6360)	+= mt6360_pmu_chg.o
#obj-$(CONFIG_CHARGER_MT6362)	+= mt6362-chg.o
#obj-$(CONFIG_CHARGER_MT6375)	+= mt6375-charger.o
#obj-$(CONFIG_CHARGER_MT6379)	+= mt6379-chg.o
#mt6379-chg-objs := mt6379-charger.o mt6379-chgdev.o

ifneq ($(wildcard $(src)/k6985v1_64_alpha),)
obj-$(CONFIG_GAUGE_BQ28Z610)      += k6985v1_64_alpha/
endif

obj-$(CONFIG_CHARGER_GAUGE_MAX17332) += max1720x_battery.o
#obj-$(CONFIG_BATTERY_MM8013) += mm8013.o

obj-$(CONFIG_CHARGER_TYPE_MT6357) += mt6357-charger-type.o
#obj-$(CONFIG_MTK_CHARGER_TYPE_DETECT)	+= mtk_chg_type_det.o
#obj-$(CONFIG_MTK_HVBP_SUPPORT) += mtk_hvbpc.o
#mtk_hvbpc-objs := mtk_hvbp.o mtk_hvbp_hal.o
#obj-$(CONFIG_MTK_PUMP_EXPRESS_PLUS_20_SUPPORT) += mtk_pep20.o
#mtk_pep20-objs := mtk_pe2.o mtk_pe2_hal.o
#obj-$(CONFIG_MTK_PUMP_EXPRESS_PLUS_SUPPORT) += mtk_pep.o
#mtk_pep-objs := mtk_pe.o mtk_pe_hal.o
#obj-$(CONFIG_MTK_PUMP_EXPRESS_40_SUPPORT) += mtk_pep40.o
#mtk_pep40-objs := mtk_pe4.o mtk_pe4_hal.o
#obj-$(CONFIG_MTK_PUMP_EXPRESS_45_SUPPORT) += mtk_pep45.o
#mtk_pep45-objs := mtk_pe4_5.o mtk_pe4_5_hal.o
#obj-$(CONFIG_MTK_PUMP_EXPRESS_50_SUPPORT) += mtk_pep50.o
#mtk_pep50-objs := mtk_pe5.o mtk_pe5_hal.o
#obj-$(CONFIG_MTK_PUMP_EXPRESS_50_PLUS_SUPPORT) += mtk_pep50p.o
#mtk_pep50p-objs := mtk_pe5p.o mtk_pe5p_hal.o
obj-$(CONFIG_CURRENT_SELECTOR_MAX17332) += max1720x_battery.o
#obj-$(CONFIG_CURRENT_SELECTOR_MTK_2P_CHARGER) += mtk_2p_charger.o
#obj-$(CONFIG_CHARGER_RT9759)	+= rt9759.o
#obj-$(CONFIG_CHARGER_RT9490)	+= rt9490-charger.o
#obj-$(CONFIG_CHARGER_RT9758)	+= rt9758-charger.o
obj-$(CONFIG_UFCS_CLASS)	+= ufcs/

#obj-$(CONFIG_CHARGER_BQ2589X)	+= bq2589x_charger.o

# XAGA-PORT: bq28z610 -- xaga 电量计；OSS 原 obj 规则挂在已不存在的 k6985v1_64_alpha/ 下
obj-$(CONFIG_GAUGE_BQ28Z610) += bq28z610.o
