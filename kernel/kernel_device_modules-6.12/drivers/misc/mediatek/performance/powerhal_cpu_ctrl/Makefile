# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 本目录在 OSS 里没有 Makefile（规则只在 ../BUILD.bazel 的
# powerhal_cpu_ctrl ko 目标里）。它给 perf HAL 提供 cpu_ctrl 的 sysfs/ioctl，
# 是 fpsgo_v3 的 ko_deps。
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/powerhal_cpu_ctrl/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sched/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/perf_ioctl/
ccflags-y += -I$(srctree)/kernel
ccflags-y += -I$(src)

obj-$(CONFIG_MTK_PERFORMANCE_MODULE) += powerhal_cpu_ctrl.o
