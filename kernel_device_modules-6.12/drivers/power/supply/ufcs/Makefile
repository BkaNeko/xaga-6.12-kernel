# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: 原始 Makefile 的 obj 规则被注释（OSS drop），按本目录 BUILD.bazel 的
# define_mgk_ddk_ko(name="ufcs_class"/"ufcs_<mod>") 源清单恢复。
# 符号使用者：drivers/power/supply 的 mtk_ufcs_adapter.o（适配层）→
#   ufcs_port_get_by_name / ufcs_port_dpm_reaction / register_ufcs_dev_notifier
obj-$(CONFIG_UFCS_CLASS)		+= ufcs_class.o
obj-$(CONFIG_UFCS_MT6379)		+= ufcs_mt6379.o
