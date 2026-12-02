# SPDX-License-Identifier: GPL-2.0

CFLAGS_core.o				:= -I$(src)
mtk-icc-core-objs			:= core.o

# XAGA-PORT: obj 规则被注释（OSS drop）→ of_mtk_icc_get / mtk_icc_set_bw 等无人提供
obj-$(CONFIG_INTERCONNECT_MTK_EXTENSION)	+= mtk-icc-core.o
