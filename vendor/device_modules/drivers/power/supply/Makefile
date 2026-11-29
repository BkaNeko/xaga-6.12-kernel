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
# 对象清单来源：vendor/device_modules/drivers/power/supply/BUILD.bazel 的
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
# XAGA-PORT: 恢复 MTK 内置电量计（BATTERY_MT6359P=m 在 out/.config 里是开的）。
# 6.12 OSS 树只删掉了 mt6359p_battery-objs 定义、留下孤立的 obj 规则（kbuild 报
# "没有规则可制作 mt6359p_battery.o"）。对象清单按 5.10 mediatek/Makefile 第 10 行，
# 并补上 6.12 才拆出来的 mtk_battery_interface.c（见 BUILD.bazel 的 mt6359p_battery 目标）。
# 注意：本目录没有 mt6375-battery 规则，所以 mtk_battery.o 不会被第二个模块共用。
# Xaga uses the MT6375 gauge. Select one gauge core, not two copies
# of mtk_battery.c; the split 6.12 manager owns the battery power_supply.
ifeq ($(CONFIG_GAUGE_MT6375),m)
obj-m += mt6375-battery.o mtk_battery_manager.o
mt6375-battery-objs := mtk_battery_coulomb_service.o mtk_battery.o \
	mtk_battery_algo.o mt6375-gauge.o mtk_battery_daemon.o mtk_battery_interface.o
mtk_battery_manager-objs := mtk-battery-manager.o mtk_battery_interface.o
else
obj-$(CONFIG_BATTERY_MT6359P) += mt6359p_battery.o
endif
mt6359p_battery-objs := mtk_battery_coulomb_service.o mtk_battery.o mtk_battery_algo.o \
			mt6359p-gauge.o mtk_battery_daemon.o mtk_battery_interface.o
obj-$(CONFIG_DEVICE_MODULES_CHARGER_MT6360) += mt6360_charger.o
obj-$(CONFIG_DEVICE_MODULES_CHARGER_MT6370)	+= mt6370-charger.o
obj-$(CONFIG_DEVICE_MODULES_CHARGER_MT6360)	+= mt6360_pmu_chg.o
obj-$(CONFIG_CHARGER_MT6362)	+= mt6362-chg.o
obj-$(CONFIG_CHARGER_MT6375)	+= mt6375-charger.o
obj-$(CONFIG_CHARGER_MT6379)	+= mt6379-chg.o
mt6379-chg-objs := mt6379-charger.o mt6379-chgdev.o

ifneq ($(wildcard $(src)/k6985v1_64_alpha),)
obj-$(CONFIG_GAUGE_BQ28Z610)      += k6985v1_64_alpha/
endif

obj-$(CONFIG_CHARGER_GAUGE_MAX17332) += max1720x_battery.o
#obj-$(CONFIG_BATTERY_MM8013) += mm8013.o

obj-$(CONFIG_CHARGER_TYPE_MT6357) += mt6357-charger-type.o
obj-$(CONFIG_MTK_CHARGER_TYPE_DETECT)	+= mtk_chg_type_det.o
obj-$(CONFIG_MTK_HVBP_SUPPORT) += mtk_hvbpc.o
mtk_hvbpc-objs := mtk_hvbp.o mtk_hvbp_hal.o
obj-$(CONFIG_MTK_PUMP_EXPRESS_PLUS_20_SUPPORT) += mtk_pep20.o
mtk_pep20-objs := mtk_pe2.o mtk_pe2_hal.o
obj-$(CONFIG_MTK_PUMP_EXPRESS_PLUS_SUPPORT) += mtk_pep.o
mtk_pep-objs := mtk_pe.o mtk_pe_hal.o
obj-$(CONFIG_MTK_PUMP_EXPRESS_40_SUPPORT) += mtk_pep40.o
mtk_pep40-objs := mtk_pe4.o mtk_pe4_hal.o
obj-$(CONFIG_MTK_PUMP_EXPRESS_45_SUPPORT) += mtk_pep45.o
mtk_pep45-objs := mtk_pe4_5.o mtk_pe4_5_hal.o
obj-$(CONFIG_MTK_PUMP_EXPRESS_50_SUPPORT) += mtk_pep50.o
mtk_pep50-objs := mtk_pe5.o mtk_pe5_hal.o
obj-$(CONFIG_MTK_PUMP_EXPRESS_50_PLUS_SUPPORT) += mtk_pep50p.o
mtk_pep50p-objs := mtk_pe5p.o mtk_pe5p_hal.o
obj-$(CONFIG_CURRENT_SELECTOR_MAX17332) += max1720x_battery.o
obj-$(CONFIG_CURRENT_SELECTOR_MTK_2P_CHARGER) += mtk_2p_charger.o
obj-$(CONFIG_CHARGER_RT9759)	+= rt9759.o
obj-$(CONFIG_CHARGER_RT9490)	+= rt9490-charger.o
obj-$(CONFIG_CHARGER_RT9758)	+= rt9758-charger.o
obj-$(CONFIG_UFCS_CLASS)	+= ufcs/

#obj-$(CONFIG_CHARGER_BQ2589X)	+= bq2589x_charger.o

# XAGA-PORT: bq28z610 -- xaga 电量计；OSS 原 obj 规则挂在已不存在的 k6985v1_64_alpha/ 下
obj-$(CONFIG_GAUGE_BQ28Z610) += bq28z610.o

# ---------------------------------------------------------------------------
# XAGA-PORT: 充电泵 + PD 管理器接线
#
# 取向完全对齐 5.10 drivers/power/supply/mediatek/Makefile 第 33-40 行，
# 符号名与 5.10 vendor/xaga.config 一致（未改名）：
#   XMEXT_SC8551A_CHG_PUMP -> sc8551.o         (xaga 实机充电泵 SC8551A)
#   XMEXT_LN8000_CHG_PUMP  -> ln8000_charger.o (lionsemi,ln8000 / -secondary)
#   XMEXT_CHG_PUMP         -> sc8561.o         (DTS 里也有 sc8561_master/slave 节点)
#   XM_PD_MANAGER          -> pd_cp_manager.o  (xaga 产品名不是 daumier，见下)
#   XMEXT_SC8541/SC8585    -> 仅保持可编译，xaga DT 无对应节点，默认不开
#
# sc8551.c / sc8561.c 是从 5.10 移植进来的（6.12 OSS drop 掉了这两个文件，
# 只留下了 sc8541/sc8585 两个不同 compatible 的 Southchip 版本）。
# 依赖符号提供者 charger_class.ko / adapter_class.ko / mtk_charger_framework.ko。
# ---------------------------------------------------------------------------
obj-$(CONFIG_XMEXT_CHG_PUMP)		+= sc8561.o
obj-$(CONFIG_XMEXT_SC8551A_CHG_PUMP)	+= sc8551.o
obj-$(CONFIG_XMEXT_LN8000_CHG_PUMP)	+= ln8000_charger.o
obj-$(CONFIG_XMEXT_SC8541_CHG_PUMP)	+= sc8541_charger.o
obj-$(CONFIG_XMEXT_SC8585_CHG_PUMP)	+= sc8585_charger.o

# 5.10 用产品名二选一：daumier 用 pd_single_cp_manager.o，其它产品用 pd_cp_manager.o。
# xaga 的 5.10 CONFIG_BUILD_PRODUCT_NAME="xaga"（≠ daumier）→ pd_cp_manager.o；
# 两者都绑定 DTS compatible "pd_cp_manager"，绝不能同时编进来。
ifeq ($(CONFIG_BUILD_PRODUCT_NAME),"daumier")
obj-$(CONFIG_XM_PD_MANAGER)		+= pd_single_cp_manager.o
else
obj-$(CONFIG_XM_PD_MANAGER)		+= pd_cp_manager.o
endif
