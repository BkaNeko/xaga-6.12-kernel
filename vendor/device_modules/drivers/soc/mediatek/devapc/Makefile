# SPDX-License-Identifier: GPL-2.0

ifeq ($(CONFIG_MTK_GCOV_KERNEL),y)
GCOV_PROFILE := y
endif

subdir-ccflags-$(CONFIG_MTK_ENG_BUILD) += -DDBG_ENABLE

#obj-$(CONFIG_DEVAPC_ARCH_COMMON) += device-apc-common-legacy.o
#device-apc-common-legacy-$(CONFIG_DEVAPC_ARCH_COMMON) += devapc-mtk-common.o

# XAGA-PORT: devapc 所有规则被 OSS 整段注释（本文件 9..111 行全是 #obj-）。
# MT6895 走 HW v2 架构：DEVAPC_MT6895 select DEVAPC_ARCH_MULTI，
# 因此只需要 device-apc-common.o（multi）+ device-apc-mt6895.o。
# 注意**不要**同时开 DEVAPC_ARCH_COMMON 的 device-apc-common-legacy.o ——
# 两者导出同名 devapc_* 符号，真机上会 "exports duplicate symbol" → init kill
# （参考实现同样只保留 multi 这一支）。
obj-$(CONFIG_DEVAPC_ARCH_MULTI) += device-apc-common.o
# XAGA-PORT: Kbuild 需要在同一处声明复合对象的源文件（bazel 的 srcs ↔ out 改名）。
device-apc-common-$(CONFIG_DEVAPC_ARCH_MULTI) += devapc-mtk-multi-ao.o
#device-apc-common-$(CONFIG_DEVAPC_ARCH_MULTI) += devapc-mtk-multi-ao.o

#ifneq ($(wildcard $(src)/devapc-mt6761.c),)
#obj-$(CONFIG_DEVAPC_MT6761) += device-apc-mt6761.o
#device-apc-mt6761-$(CONFIG_DEVAPC_MT6761) += devapc-mt6761.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6765.c),)
#obj-$(CONFIG_DEVAPC_MT6765) += device-apc-mt6765.o
#device-apc-mt6765-$(CONFIG_DEVAPC_MT6765) += devapc-mt6765.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6768.c),)
#obj-$(CONFIG_DEVAPC_MT6768) += device-apc-mt6768.o
#device-apc-mt6768-$(CONFIG_DEVAPC_MT6768) += devapc-mt6768.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6781.c),)
#obj-$(CONFIG_DEVAPC_MT6781) += device-apc-mt6781.o
#device-apc-mt6781-$(CONFIG_DEVAPC_MT6781) += devapc-mt6781.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6833.c),)
#obj-$(CONFIG_DEVAPC_MT6833) += device-apc-mt6833.o
#device-apc-mt6833-$(CONFIG_DEVAPC_MT6833) += devapc-mt6833.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6853.c),)
#obj-$(CONFIG_DEVAPC_MT6853) += device-apc-mt6853.o
#device-apc-mt6853-$(CONFIG_DEVAPC_MT6853) += devapc-mt6853.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6873.c),)
#obj-$(CONFIG_DEVAPC_MT6873) += device-apc-mt6873.o
#device-apc-mt6873-$(CONFIG_DEVAPC_MT6873) += devapc-mt6873.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6877.c),)
#obj-$(CONFIG_DEVAPC_MT6877) += device-apc-mt6877.o
#device-apc-mt6877-$(CONFIG_DEVAPC_MT6877) += devapc-mt6877.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6878.c),)
#obj-$(CONFIG_DEVAPC_MT6877) += device-apc-mt6878.o
#device-apc-mt6878-$(CONFIG_DEVAPC_MT6878) += devapc-mt6878.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6879.c),)
#obj-$(CONFIG_DEVAPC_MT6879) += device-apc-mt6879.o
#device-apc-mt6879-$(CONFIG_DEVAPC_MT6879) += devapc-mt6879.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6881.c),)
#obj-$(CONFIG_DEVAPC_MT6881) += device-apc-mt6881.o
#device-apc-mt6881-$(CONFIG_DEVAPC_MT6881) += devapc-mt6881.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6886.c),)
#obj-$(CONFIG_DEVAPC_MT6886) += device-apc-mt6886.o
#device-apc-mt6886-$(CONFIG_DEVAPC_MT6886) += devapc-mt6886.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6893.c),)
#obj-$(CONFIG_DEVAPC_MT6893) += device-apc-mt6893.o
#device-apc-mt6893-$(CONFIG_DEVAPC_MT6893) += devapc-mt6893.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6895.c),)
# XAGA-PORT: MT6895 平台表（本 SoC 必需）
obj-$(CONFIG_DEVAPC_MT6895) += device-apc-mt6895.o
device-apc-mt6895-$(CONFIG_DEVAPC_MT6895) += devapc-mt6895.o
#device-apc-mt6895-$(CONFIG_DEVAPC_MT6895) += devapc-mt6895.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6897.c),)
#obj-$(CONFIG_DEVAPC_MT6897) += device-apc-mt6897.o
#device-apc-mt6897-$(CONFIG_DEVAPC_MT6897) += devapc-mt6897.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6983.c),)
#obj-$(CONFIG_DEVAPC_MT6983) += device-apc-mt6983.o
#device-apc-mt6983-$(CONFIG_DEVAPC_MT6983) += devapc-mt6983.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6985.c),)
#obj-$(CONFIG_DEVAPC_MT6985) += device-apc-mt6985.o
#device-apc-mt6985-$(CONFIG_DEVAPC_MT6985) += devapc-mt6985.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6989.c),)
#obj-$(CONFIG_DEVAPC_MT6989) += device-apc-mt6989.o
#device-apc-mt6989-$(CONFIG_DEVAPC_MT6989) += devapc-mt6989.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6991.c),)
#obj-$(CONFIG_DEVAPC_MT6991) += device-apc-mt6991.o
#device-apc-mt6991-$(CONFIG_DEVAPC_MT6991) += devapc-mt6991.o
#endif
#
#ifneq ($(wildcard $(src)/devapc-mt6993.c),)
#obj-$(CONFIG_DEVAPC_MT6993) += device-apc-mt6993.o
#device-apc-mt6993-$(CONFIG_DEVAPC_MT6993) += devapc-mt6993.o
#endif
