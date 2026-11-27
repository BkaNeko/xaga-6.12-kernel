# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 本目录在 OSS 6.12 里没有 Makefile（规则被删空）。
# extcon-mtk-usb.ko 导出 extcon_get_state/extcon_set_state_sync 的 MTK 实现，
# 是 mtu3（USB2/OTG 角色切换）与 typec/tcpc 的依赖方；缺它 mtu3 probe 会
# 一直 defer → 无 UDC → adb/充电识别都会受影响。
# 依据：同目录 BUILD.bazel 的 ko 目标 extcon-mtk-usb（srcs extcon-mtk-usb.c）。
#
# 父级 Makefile 的挂载方式：
#   obj-$(CONFIG_EXTCON_MTK_USB) += extcon/
#
# XAGA-PORT: extcon-mtk-usb.c 用到 charger 侧的 mtk_charger.h（charger_notify /
# mtk_charger_type 结构），必须显式加 include 路径，否则 fatal error。
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/power/supply
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/typec/tcpc/inc
obj-$(CONFIG_EXTCON_MTK_USB) += extcon-mtk-usb.o
