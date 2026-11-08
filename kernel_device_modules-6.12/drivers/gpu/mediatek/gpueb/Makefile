# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: 原 Makefile 的 obj 规则被删空（OSS drop）。按 BUILD.bazel 重建：
#   mtk_gpueb.ko（11 个 .c）；mtk_ghpm_mt6991/mt6993 只属于那两个平台，本 SoC 不编。
ccflags-y += -I$(src)/include -I$(src)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include

obj-m += mtk_gpueb.o
mtk_gpueb-y := gpueb.o gpueb_ipi.o gpueb_logger.o gpueb_plat_service.o \
               gpueb_reserved_mem.o gpueb_gpumpu.o gpueb_hwvoter_dbg.o \
               gpueb_debug.o gpueb_timesync.o ghpm_wrapper.o ghpm_debug.o
