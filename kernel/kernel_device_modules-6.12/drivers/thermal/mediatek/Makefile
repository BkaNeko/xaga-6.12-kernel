ccflags-y += \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/ \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm/v2 \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mcupm/include \
	-I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq \
	-I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq/v2/include \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/connectivity/power_throttling \
	-I$(DEVICE_MODULES_PATH)/drivers/leds
# XAGA-PORT: 上面多加了 gpufreq/v2/include —— thermal_interface.c include
# "gpufreq_v2.h"（GPU 频点/温度联动），OSS 的 -I 只到 gpufreq/ 一层。
CFLAGS_md_cooling.o := -I$(srctree)/drivers/thermal
CFLAGS_soc_temp_lvts.o := -I$(srctree)/drivers/thermal
CFLAGS_soc_temp_ldro.o := -I$(srctree)/drivers/thermal
CFLAGS_vtskin_temp.o := -I$(srctree)/drivers/thermal
CFLAGS_thermal_trace.o := -I$(DEVICE_MODULES_PATH)/drivers/thermal/mediatek
# XAGA-PORT: board_temp/pmic_temp include "thermal_core.h" from the kernel
# thermal core; same include the BUILD.bazel copts carry.
CFLAGS_board_temp.o := -I$(srctree)/drivers/thermal
CFLAGS_pmic_temp.o := -I$(srctree)/drivers/thermal

ifneq ($(CONFIG_MTK_GPU_LEGACY),y)
ifneq ($(CONFIG_MTK_TINYSYS_GPUEB_SUPPORT),)
ccflags-y += \
	-I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpueb/include/
ccflags-y += -DGPU_POWERCHK
endif
endif

obj-$(CONFIG_MTK_SOC_THERMAL)	+= soc_temp.o
# XAGA-PORT: LVTS 规则被 OSS 注释 —— MT6895 的片上温度传感器就是 LVTS
# （mt6895.dts 的 lvts 节点），缺它所有 thermal zone 读不到温度，
# thermal HAL / 充电降流 / 温控策略全部失效。
obj-$(CONFIG_MTK_SOC_THERMAL_LVTS)	+= soc_temp_lvts.o
# XAGA-PORT: 基带温控冷却设备（thermal zone 里的 md 节点用）。
# XAGA-PORT: 【暂缓】MD 温控冷却（thermal zone 的 md 节点）。正确的模块形态是
# 复合模块 md_cooling_all.o（下方 34-35 行的 -y 列表本来就是这么写的，
# 说明 OSS 注释里的 md_cooling_all.o 名字是对的，我之前误判为 md_cooling.c）。
# 暂缓原因：md_cooling.c 调 exec_ccci_kern_func()（CCCI/modem 侧导出），
# 本树没有编 ccci 模块 → 仍有 1 个未定义符号，不满足"发布集 0 undefined"。
# 待 ccci 模块接入后改成：
#   obj-$(CONFIG_MTK_MD_THERMAL) += md_cooling_all.o
#   md_cooling_all-y += md_cooling.o
#   md_cooling_all-$(CONFIG_DEBUG_FS) += md_cooling_debugfs.o
#obj-$(CONFIG_MTK_MD_THERMAL)	+= md_cooling.o
#md_cooling_all-y 		+= md_cooling.o
#md_cooling_all-$(CONFIG_DEBUG_FS) += md_cooling_debugfs.o

# XAGA-PORT: thermal trace 事件（met/thermal HAL 采样用）
obj-$(CONFIG_MTK_THERMAL_TRACE) += thermal_trace.o

obj-$(CONFIG_MTK_THERMAL_IPI)	+= thermal_ipi.o

# XAGA-PORT: /proc/driver/thermal 与 thermal HAL 的 ioctl 接口
obj-$(CONFIG_MTK_THERMAL_INTERFACE)	+= thermal_interface.o

#obj-$(CONFIG_MTK_VTSKIN_THERMAL)	+= vtskin_temp.o

obj-$(CONFIG_MTK_FAN_THERMAL) += fan_cooling.o

obj-$(CONFIG_MTK_CPU_ISOLATE_THERMAL) += cpu_isolate_cooling.o

# XAGA-PORT: restore the four thermal/cooling modules whose obj rules the
# OSS push dropped; Kconfig symbols and sources are both already here.
obj-$(CONFIG_MTK_BOARD_THERMAL)     += board_temp.o
obj-$(CONFIG_MTK_PMIC_THERMAL)      += pmic_temp.o
obj-$(CONFIG_MTK_CHARGER_THERMAL)   += charger_cooling.o
obj-$(CONFIG_MTK_BACKLIGHT_THERMAL) += backlight_cooling.o

# XAGA-PORT: MI thermal interface (Xiaomi userspace thermal glue);
# source from the xaga 6.12 reference tree.
obj-$(CONFIG_MI_THERMAL_INTERFACE) += mi_thermal_interface.o

# XAGA-PORT: md_cooling needs exec_ccci_kern_func(); ccci_md_all now
# exports it, so this 5.10 composite module can be enabled.
obj-$(CONFIG_MTK_MD_THERMAL) += md_cooling_all.o
md_cooling_all-y += md_cooling.o
md_cooling_all-$(CONFIG_DEBUG_FS) += md_cooling_debugfs.o
