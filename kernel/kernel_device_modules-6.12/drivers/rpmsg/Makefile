# SPDX-License-Identifier: GPL-2.0

ccflags-y += -I$(srctree)/drivers/rpmsg

obj-$(CONFIG_RPMSG_MTK)	+= mtk_rpmsg_mbox.o

# XAGA-PORT: rpmsg -- 取消注释（mtk_tinysys_ipi 依赖 mtk_rpmsg_create_channel 等）
obj-$(CONFIG_MTK_RPMSG) += mtk_rpmsg_mbox.o

# XAGA-PORT: from kurukurunel-xaga reference tree (ccd-rpmsg)
# mtk_ccd_rpmsg / mtk_ccd_rpmsg_ipi 由参考树 vendor/.../ccd-rpmsg 拷入。
obj-$(CONFIG_RPMSG_MTK_CCD) += ccd_rpmsg.o
ccd_rpmsg-y := mtk_ccd_rpmsg.o mtk_ccd_rpmsg_ipi.o
