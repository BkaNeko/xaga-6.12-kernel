# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 本目录在 OSS 里没有 Makefile（规则只在 ../BUILD.bazel 的
# touch_boost ko 目标里）。触摸提频（input boost）走它。
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/touch_boost/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/include/
ccflags-y += -I$(src)                 # trace events

obj-$(CONFIG_MTK_PERFORMANCE_MODULE) += touch_boost.o
