# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: 本目录原本没有 Makefile。按 BUILD.bazel 重建：mtk_gpu_hal.ko <- mtk_gpu_utility.c
ccflags-y += -I$(src)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/ged/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq/v2/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpueb/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/mt-plat
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include

obj-m += mtk_gpu_hal.o
mtk_gpu_hal-y := mtk_gpu_utility.o
