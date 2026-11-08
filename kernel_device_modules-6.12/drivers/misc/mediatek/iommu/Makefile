# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 本目录在 OSS 6.12 里没有任何 Makefile（规则被删空），
# 但 drivers/misc/mediatek/Makefile 需要向下挂载它，且 mtk-iommu-util /
# iommu_debug 导出 mtk_iommu_* 系列符号给 smi / mmqos / mediatek-drm 用。
# 依据：同目录 BUILD.bazel 的 ko 目标（mtk_iommu_util / iommu_secure /
# iommu_debug / iommu_engine / iommu_test / mtk_smmu_qos / iommu_gz）。
#
# 父级 Makefile 的挂载方式（本文件生效的前提）：
#   obj-$(CONFIG_MTK_IOMMU_MISC) += iommu/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/iommu
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/iommu/arm/arm-smmu-v3
# XAGA-PORT: mtk_smmu_qos.c 通过 include/trace 机制引用本目录的 events 头，
# 必须把 src 加进头文件路径并指定 TRACE_INCLUDE_PATH，否则 "__TRACE_INCLUDE:
# mtk_smmu_qos_events.h not found"。
ccflags-y += -I$(src)

# XAGA-PORT: mtk_iommu_util = mtk-iommu-util.c（BUILD.bazel: mtk_iommu_util）
# 注意：iommu-secure.o 与 iommu_secure_dummy.o 是同一符号的二选一实现，
# xaga 无 secure iommu 场景时由 CONFIG_MTK_IOMMU_MISC_SECURE 决定。
obj-$(CONFIG_MTK_IOMMU_MISC) += mtk-iommu-util.o

ifeq ($(CONFIG_MTK_IOMMU_MISC_SECURE),m)
obj-$(CONFIG_MTK_IOMMU_MISC) += iommu-secure.o
else
obj-$(CONFIG_MTK_IOMMU_MISC) += iommu_secure_dummy.o
endif

# XAGA-PORT: iommu_debug —— 复合模块名与主源不同名，避免 Kbuild 自聚合
# （BUILD.bazel: iommu_debug，srcs = iommu-debug.c + mtk-smmu-ela.c）
obj-$(CONFIG_MTK_IOMMU_MISC_DBG) += iommu_debug.o
iommu_debug-y := iommu-debug.o mtk-smmu-ela.o

# XAGA-PORT: iommu_test / smmu qos（非开机必需，按 Kconfig 符号挂载）
obj-$(CONFIG_MTK_IOMMU_MISC_TEST) += iommu_test.o
obj-$(CONFIG_DEVICE_MODULES_MTK_SMMU_QOS) += mtk_smmu_qos.o
CFLAGS_mtk_smmu_qos.o := -DTRACE_INCLUDE_PATH=. -I$(src)
