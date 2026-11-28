# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: 本目录 Makefile 在 OSS drop 里缺失。按 BUILD.bazel 的
# define_mgk_ddk_ko 源清单重建（xaga/mt6895 只编 wrapper + mt6895 两套）：
#   mtk_gpufreq_wrapper.ko <- gpufreq_v2.c gpufreq_history.c gpufreq_debug.c
#   mtk_gpufreq_mt6895.ko  <- gpufreq_mt6895.c gpuppm.c gpufreq_history_mt6895.c
# 上层 gpufreq/Makefile 已有 CONFIG_MTK_GPUFREQ_V2=y → obj-y += v2/（不用改）

ccflags-y += -Wno-unused-variable -Wno-unused-function -Wno-unused-but-set-variable
ccflags-y += -I$(src)/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/ged/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpueb/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/mt-plat
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/base/power/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/clk/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/power_throttling
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/pbm
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/aee/aed

# XAGA-PORT: CONFIG_MTK_GPUFREQ_V2 是 bool(不是 tristate)，obj-$(...) 会展开成 obj-y →
# 外部模块构建（M=）下 obj-y 只编进 built-in.a、不产 .ko。这里显式用 obj-m。
ifeq ($(CONFIG_MTK_GPUFREQ_V2),y)
obj-m += mtk_gpufreq_wrapper.o
mtk_gpufreq_wrapper-y := gpufreq_v2.o gpufreq_xaga_legacy.o gpufreq_history.o gpufreq_debug.o

# XAGA-PORT: 只编 mt6895（其余平台同理可加，源文件都在本目录）
ifneq (,$(filter y m,$(CONFIG_MTK_GPU_MT6895_SUPPORT)))
obj-m += mtk_gpufreq_mt6895.o
mtk_gpufreq_mt6895-y := gpufreq_mt6895.o gpuppm.o gpufreq_history_mt6895.o
endif
endif
