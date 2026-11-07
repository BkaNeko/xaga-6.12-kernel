# SPDX-License-Identifier: GPL-2.0
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/memory/mediatek/


# XAGA-PORT: 本文件只有 ccflags，obj 规则被删空（OSS drop）→ mtk_dramc_get_ddr_type
# 等符号无人提供。按本目录 BUILD.bazel（name="mtk_dramc", srcs=["dramc.c"]）+ 5.10 基线恢复。
# XAGA-PORT: dramc -- 源文件名是 dramc.c，原规则写 mtk_dramc.o 导致从未编译
obj-$(CONFIG_MTK_DRAMC)    += dramc.o
dramc-y := dramc.o
mtk_dramc-objs	+= dramc.o dramc_bin.o
