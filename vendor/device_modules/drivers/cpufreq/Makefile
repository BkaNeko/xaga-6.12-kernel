# SPDX-License-Identifier: GPL-2.0-only
#
# XAGA-PORT: 原树只有 kleaf 的 BUILD.bazel，没有 Kbuild Makefile，
# 导致 CONFIG_DEVICE_MODULES_ARM_MEDIATEK_CPUFREQ_HW=m 从来没有被真正
# 编译过（config 里有符号但没有 obj 规则）。这里补齐，用于 M= 外部编译。
obj-$(CONFIG_DEVICE_MODULES_ARM_MEDIATEK_CPUFREQ_HW) += mediatek-cpufreq-hw.o
mediatek-cpufreq-hw-y := mediatek-cpufreq-hw_main.o mediatek-cpufreq-hw_fdvfs.o
