# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: 原始 Makefile 的 obj 规则被注释（OSS drop），按本目录 BUILD.bazel
# (`define_mgk_ddk_ko(name = "tinysys-scmi", srcs = ["tinysys-scmi-drv.c", "tinysys.c"])`) 恢复。
obj-$(CONFIG_MTK_TINYSYS_SCMI) += tinysys-scmi.o

tinysys-scmi-y := tinysys-scmi-drv.o tinysys.o

ccflags-y += -I$(srctree)/drivers/firmware/arm_scmi

ccflags-y += -DTINYSYS_SCMI_DEBUG
