#
# Makefile for misc devices that really don't fit anywhere else.
#

# XAGA-PORT: from kurukurunel-xaga reference tree (camera-af-media)
# 源码已在树内（mtk-composite.c 为 6.12 适配版），此处仅恢复构建规则。
obj-$(CONFIG_MTK_V4L2_LENS) += camera_af_media.o
camera_af_media-y += mtk-composite.o
ccflags-y += -D__XIAOMI_CAMERA__ -DXAGA_CAM
