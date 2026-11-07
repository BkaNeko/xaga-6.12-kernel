# SPDX-License-Identifier: GPL-2.0
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/memory/mediatek/

# XAGA-PORT: OSS 把 obj 规则删空了 → mtk_dramc_get_ddr_type 等符号无人提供。
# 依据本目录 BUILD.bazel（name="mtk_dramc", srcs=["dramc.c","dramc_bin.c"]）+ 5.10 基线恢复。
# 注意：源文件名是 dramc.c，模块名是 mtk_dramc（早期写成 dramc-y := dramc.o 会自引用死循环）。
obj-$(CONFIG_MTK_DRAMC) += mtk_dramc.o
mtk_dramc-objs := dramc.o dramc_bin.o
