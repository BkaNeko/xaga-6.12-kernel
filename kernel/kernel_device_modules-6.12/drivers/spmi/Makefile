# SPDX-License-Identifier: GPL-2.0-only
#
# Makefile for kernel SPMI framework.
#

obj-$(CONFIG_DEVICE_MODULES_SPMI_MTK_PMIF) += spmi-mtk-pmif-vendor.o
spmi-mtk-pmif-vendor-y := spmi-mtk-pmif-core.o spmi-mtk-debug.o

# XAGA-PORT: BUILD.bazel define_mgk_ddk_ko(name="spmi-mtk-mpu", srcs=["spmi-mtk-mpu.c"],
# includes=["include"])。OSS 没有任何 obj 规则，这里补上。
obj-$(CONFIG_DEVICE_MODULES_SPMI_MTK_MPU) += spmi-mtk-mpu.o
