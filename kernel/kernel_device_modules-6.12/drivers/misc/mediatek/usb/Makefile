# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: usb 目录在 OSS drop 里只剩 Kconfig，没有任何 Makefile（10 个子目录
# 全部没有），于是 usb_rndis 的 mtk_u_ether.ko / mtk_usb_f_rndis.ko 不参与编译
# （两者在成品 vendor_dlkm 里都存在，见 docs/stock-reference/vendor_dlkm-modules.txt）。
# 本文件按各子目录 BUILD.bazel 的 define_mgk_ddk_ko target 接回目录规则；
# 各子目录内部（usb_rndis/Kbuild）已按 CONFIG_MTK_USB_U_ETHER /
# CONFIG_MTK_USB_F_RNDIS 定义具体 .ko 产物，这里用 obj-y 保证目录被下钻。
#
# 本次只恢复 usb_rndis；其余子目录（usb20/usb_boost/usb_logger/usb_meta/
# usb_offload/usb_sram/usb_xhci）的 Makefile 仍缺失，不在当前任务范围内，
# 需要时再按各自 BUILD.bazel 的 target 补建。
obj-y += usb_rndis/
