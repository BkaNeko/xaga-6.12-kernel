# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: OSS drop 把本目录 Makefile 清空，CONFIG_MTK_GATE_IC=y 却什么都没编，
# 导致 _gate_ic_backlight_set 无提供者（leds-mtk-disp 依赖它）。
# 这里按 BUILD.bazel 的 rt4831a 驱动强制成模块，供 vendor_dlkm 加载。
obj-m += rt4831a_drv.o
