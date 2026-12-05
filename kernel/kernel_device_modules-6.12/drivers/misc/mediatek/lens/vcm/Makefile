#
# Makefile for misc devices that really don't fit anywhere else.
#

# XAGA-PORT: OSS drop 把 v4l2/ 入口注释掉了，导致 v4l2/Makefile 里声明的
# camera_af_media + 9 个 VCM 马达驱动全部断链；成品 ramdisk 中存在这些模块，
# 按 CONFIG_MTK_V4L2_LENS 恢复。
obj-$(CONFIG_MTK_V4L2_LENS)   += v4l2/
obj-$(CONFIG_MTK_LENS)   += proprietary/