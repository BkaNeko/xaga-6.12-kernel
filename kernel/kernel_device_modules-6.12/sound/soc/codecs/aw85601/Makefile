# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: OSS drop 只给了 aw85601/BUILD.bazel，没有 Makefile，导致
# kbuild 无法下潜该目录（clean/全树构建会报错）。按 BUILD.bazel 的
# define_mgk_ddk_ko(name="snd-soc-aw85601") 目标转写。对应 CONFIG 未启用，
# 因此默认不产出 .ko。
obj-$(CONFIG_SND_SOC_AW85601) += snd-soc-aw85601.o
snd-soc-aw85601-objs := aw85601.o
