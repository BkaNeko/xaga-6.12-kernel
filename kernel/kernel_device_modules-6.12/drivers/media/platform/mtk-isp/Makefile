# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: enable-mtk-isp-modules -- 本目录下 mtk-ipesys-me/mtk-hcp/imgsys 三个
# 子目录各自都有完整 Makefile（内部已按 obj-$(CONFIG_...) 定义产物），但没有被
# 父级引用，于是 mtk-ipesys-me.ko / mtk_hcp.ko / mtk_imgsys_v4l2.ko /
# mtk_imgsys_cmdq.ko 完全不参与编译（成品 vendor_dlkm 里前三个都存在）。
# 按子目录 Makefile 里的 CONFIG 名补 obj- 规则（三者在 out/.config 均为 =m）。
obj-$(CONFIG_VIDEO_MTK_ISP_IPESYS) += mtk-ipesys-me/
obj-$(CONFIG_VIDEO_MTK_ISP_HCP) += mtk-hcp/
obj-$(CONFIG_VIDEO_MTK_ISP_IMGSYS) += imgsys/
