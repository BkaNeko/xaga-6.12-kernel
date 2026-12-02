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

ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/clk/mediatek/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/soc/mediatek/mmdvfs/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mmdebug/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mmdvfs/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/smi/


# XAGA-PORT: OSS drop 把本目录 obj 规则全删了（只剩 ccflags），按本目录 BUILD.bazel 恢复。
# mediatek-drm / mtk-mml 需要 mmdvfs_debug_status_dump / mmdvfs_stop_record
# （提供者就是本目录的 mtk-mmdvfs-debug.c）。
obj-$(CONFIG_MTK_MMDVFS) += mtk-mmdvfs-debug.o
obj-$(CONFIG_MTK_MMDVFS) += mtk-mmdvfs-ftrace.o

ifeq ($(CONFIG_MTK_TINYSYS_VCP_SUPPORT),y)
obj-$(CONFIG_MTK_MMDVFS) += mtk-mmdvfs-debug-v3.o
obj-$(CONFIG_MTK_MMDVFS) += mtk-mmdvfs-v3-start.o
endif
