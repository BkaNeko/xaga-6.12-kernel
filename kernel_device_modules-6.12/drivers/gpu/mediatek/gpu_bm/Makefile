# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: 原 Makefile 的 obj 规则被删空（OSS drop）。按 BUILD.bazel 重建：
#   mtk_gpu_qos_bringup.ko <- gpu_bm_bringup.c ；mtk_gpu_qos.ko <- gpu_bm.c
ccflags-y += -I$(src)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq/v2/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/ged/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpueb/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/mt-plat
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/qos
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat

obj-m += mtk_gpu_qos_bringup.o
mtk_gpu_qos_bringup-y := gpu_bm_bringup.o

obj-m += mtk_gpu_qos.o
mtk_gpu_qos-y := gpu_bm.o
