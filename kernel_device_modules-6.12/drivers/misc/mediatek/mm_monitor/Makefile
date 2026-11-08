# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 本目录在 OSS 6.12 里没有 Makefile（规则被删空）。
# mtk-mm-monitor-controller.ko 导出 mtk_mmmc_* 系列（MM 带宽监控），
# 是 mmqos-common / interconnect MTK 的依赖方；mm-monitor-platform-mt6895.ko
# 提供 mt6895 的平台数据（mt6895 上电时序/寄存器表）。
# 依据：同目录 BUILD.bazel 的 ko 目标 mtk-mm-monitor-controller +
# mm-monitor-platform-{mt6881,mt6858,mt6789,mt6855,mt6895,mt6991,mt6993}。
#
# 父级 Makefile 的挂载方式：
#   obj-$(CONFIG_MTK_MM_MONITOR) += mm_monitor/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/iommu/
# XAGA-PORT: mtk-mm-monitor-controller.c include "mtk-smmu-v3.h"（SMMU PMU/MPAM
# 统计接口），该头在 dm 树的 drivers/iommu/arm/arm-smmu-v3/ 下。
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/iommu/arm/arm-smmu-v3
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/iommu/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
ccflags-y += -I$(src)

obj-$(CONFIG_MTK_MM_MONITOR) += mtk-mm-monitor-controller.o

# XAGA-PORT: 只挂 mt6895 的平台数据；其它平台文件在本 SoC 上无意义。
obj-$(CONFIG_MTK_MM_MONITOR) += mm-monitor-platform-mt6895.o
