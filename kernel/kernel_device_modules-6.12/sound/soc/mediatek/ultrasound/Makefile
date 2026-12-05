# SPDX-License-Identifier: GPL-2.0

# scp ultra include path
# XAGA-PORT: OSS drop 没有在这个父 Makefile 里挂两个子目录的规则，成品 ramdisk
# 里的 mtk-scp-ultra.ko（ultra_common）和 snd-soc-mtk-scp-ultra.ko（ultra_scp）
# 从未被编出。按两个子目录 BUILD.bazel 的 define_mgk_ddk_ko 目标恢复。
obj-$(CONFIG_MTK_ULTRASND_PROXIMITY) += ultra_common/
obj-$(CONFIG_MTK_ULTRASND_PROXIMITY) += ultra_scp/
