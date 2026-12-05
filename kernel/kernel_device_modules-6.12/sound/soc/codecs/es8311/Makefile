# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: OSS drop 只给了 es8311/BUILD.bazel，没有 Makefile，导致
# kbuild 无法下潜该目录（clean/全树构建会报错）。按 BUILD.bazel 的
# define_mgk_ddk_ko(name="snd-soc-es8311") 目标转写。对应 CONFIG 未启用，
# 因此默认不产出 .ko。
obj-$(CONFIG_SND_SOC_ES8311_AUTO) += snd-soc-es8311.o
snd-soc-es8311-objs := es8311.o
