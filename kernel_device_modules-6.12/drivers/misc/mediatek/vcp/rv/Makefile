# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 本目录 Makefile 在 OSS drop 里缺失。按 BUILD.bazel
# （define_mgk_ddk_ko(name="vcp_status", ...) + name="vcp", ...）+ 5.10 基线恢复。
# 产物：vcp_status.ko（vcp_A_register_notify_ex 等）、vcp.ko

obj-$(CONFIG_MTK_TINYSYS_VCP_SUPPORT) += vcp_status.o

obj-$(CONFIG_MTK_TINYSYS_VCP_SUPPORT) += vcp.o
vcp-y := vcp_helper.o
vcp-y += vcp_excep.o
vcp-y += vcp_irq.o
vcp-y += vcp_logger.o
vcp-y += vcp_l1c.o
vcp-y += vcp_vcpctl.o
vcp-y += vcp_feature_table.o
vcp-y += vcp_awake.o
vcp-y += vcp_hwvoter_dbg.o

# Keep the kernel small code model: dynamic SCS requires PREL32 CIE records.
ccflags-y += -D DEBUG_DO -fno-pic
ccflags-y += -I$(src)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/soc/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/dma-buf/heaps
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/clk/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/iommu/arm/arm-smmu-v3
