# SPDX-License-Identifier: GPL-2.0

ccflags-y += -I$(srctree)/drivers/remoteproc

# XAGA-PORT: from kurukurunel-xaga reference tree (mtk-ccu)
# 源码已在树内（mtk_ccu_isp71.c / mtk_ccu_common.c / mtk_ccu_ipi.c），此处恢复构建规则。
obj-$(CONFIG_MTK_CCU_RPROC)		+= mtk_ccu.o
#obj-$(CONFIG_MTK_CCU_RPROC)		+= mtk_ccu_mssv.o
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mtk-interconnect/ \
			 -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include \
			 -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/iommu \
			 -I$(DEVICE_MODULES_PATH)/drivers/iommu/arm/arm-smmu-v3 \
			 -I$(DEVICE_MODULES_PATH)/drivers/dma-buf/heaps

mtk_ccu-objs += mtk_ccu_isp71.o mtk_ccu_common.o mtk_ccu_ipi.o
#mtk_ccu_mssv-objs += mtk_ccu_isp71_mssv.o mtk_ccu_common_mssv.o mtk_ccu_ipi_mssv.o

# XAGA-PORT: from kurukurunel-xaga reference tree (mtk-ccd-remoteproc)
# mtk_ccd.c / mtk_ccd_mem.c 由参考树 vendor/.../mtk-ccd-remoteproc 拷入。
obj-$(CONFIG_MTK_CCD_REMOTEPROC)	+= mtk_ccd_remoteproc.o
mtk_ccd_remoteproc-objs := mtk_ccd.o mtk_ccd_mem.o
