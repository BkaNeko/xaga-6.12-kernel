# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: 原始 Makefile 的 obj 规则被注释（OSS drop），按本目录 BUILD.bazel
# (`define_mgk_ddk_ko(name = "tinysys-scmi", srcs = ["tinysys-scmi-drv.c", "tinysys.c"])`) 恢复。
# XAGA-PORT-TEMP: 真实实现按厂商 6.12 SCMI 内部 API 编写，本内核未导出该 API，
# 暂不编译；由 xaga-scmi-stub.o 提供同名符号（见 stub 顶部说明）。
# obj-$(CONFIG_MTK_TINYSYS_SCMI) += tinysys-scmi.o

tinysys-scmi-y := tinysys-scmi-drv.o tinysys.o

ccflags-y += -I$(srctree)/drivers/firmware/arm_scmi

ccflags-y += -DTINYSYS_SCMI_DEBUG

# XAGA-PORT: 真正的 tinysys SCMI 驱动需要 6.12 未导出的 SCMI 内部 API，暂时编不过；
# 这里编出最小 stub 提供 get_scmi_tinysys_info / scmi_tinysys_common_set，
# 让显示链符号闭合（详见 xaga-scmi-stub.c 顶部说明）。
obj-m += xaga-scmi-stub.o
