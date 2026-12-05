#
# Makefile for misc devices that really don't fit anywhere else.
#

# XAGA-PORT: lens 目录原本整组 obj- 规则被注释（OSS drop），导致
# lens/vcm 及其下所有 V4L2 AF 驱动无法从顶层到达。成品 ramdisk 里有
# ak7375c/ak7377a/bu64253gwz/dw9800v/dw9800w/gt9764/gt9772a/gt9772b/
# lc898229/camera_af_media，故按 CONFIG_MTK_V4L2_LENS 恢复 vcm/ 入口；
# ois/tof 本仓未移植，保持注释。
obj-$(CONFIG_MTK_V4L2_LENS) += vcm/
#obj-y   += ois/
#obj-y   += tof/