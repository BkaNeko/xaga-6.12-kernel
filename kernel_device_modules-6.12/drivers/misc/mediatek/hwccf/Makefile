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
MFD_TOP = $(DEVICE_MODULES_PATH)/drivers/mfd
ccflags-y += -I$(MFD_TOP)/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/hwccf/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/clk/mediatek/

# XAGA-PORT: hwccf -- OSS 把 obj 规则注释掉了（依据本目录 BUILD.bazel：name="hwccf"，
# srcs 含 hwccf_api.c / hwccf_dbg.c / hwccf_port.c）。显示与 mminfra 依赖它导出的
# hwccf_irq_voter_ctrl / clkchk_external_dump / register_mtk_clk_external_api_cb。
obj-$(CONFIG_MTK_HWCCF) += hwccf.o
hwccf-y += src/hwccf_api.o src/hwccf_dbg.o src/hwccf_port.o
#hwccf-y += src/hwccf_port.o
