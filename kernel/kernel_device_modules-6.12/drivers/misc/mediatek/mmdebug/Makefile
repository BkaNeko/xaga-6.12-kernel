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

ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mmdebug/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/rv/

# XAGA-PORT: OSS 把本目录的 obj 规则删空（只剩 -I）。mtk-mmdebug-vcp-stub.ko
# 提供 mmdebug_is_init_done / mtk_mmdebug_status_dump_register_notifier，
# 是 mtk-mmdvfs-v3 / mmdvfs-debug 的依赖方。
# 只编 stub、不编真实现 mtk-mmdebug-vcp.c：两者导出同一组符号（真实现还需要
# vcp core + IPI），同时加载会 "exports duplicate symbol" → init kill。
obj-$(CONFIG_MTK_MMDEBUG) += mtk-mmdebug-vcp-stub.o
