# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 本目录在 OSS 里没有 Makefile（规则只在 ../BUILD.bazel 的
# mtk_pelt_hint ko 目标里）。PELT hint 给调度器提供提频提示，
# perf_ioctl_magt / fpsgo 依赖它的头与符号。
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/pelt_hint/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sched/
ccflags-y += -I$(srctree)/kernel
ccflags-y += -I$(src)

obj-$(CONFIG_MTK_PELT_HINT) += mtk_pelt_hint.o
mtk_pelt_hint-y := src/pelt_hint_main.o src/pelt_hint_sysfs.o
