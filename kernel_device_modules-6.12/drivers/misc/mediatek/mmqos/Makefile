#
# Copyright (C) 2015 MediaTek Inc.
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License version 2 as
# published by the Free Software Foundation.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details.
#

# XAGA-PORT: OSS 把本目录的构建规则删空（原文件只剩注释头）。
# mmqos_wrapper.c 导出 mtk_icc_* 系列包装（interconnect MTK / mmqos-common 的
# 上层入口）。依据同目录 BUILD.bazel：ko 目标 mmqos_wrapper，srcs =
# mmqos_wrapper.c，copts 需要 mtk-interconnect 头路径。
# 父级挂载：obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_COMMON) += mmqos/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mtk-interconnect/
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_COMMON) += mmqos_wrapper.o
