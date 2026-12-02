#
# Copyright (C) 2016 MediaTek Inc.
#
# This program is free software; you can redistribute it and/or modify
# it under the terms of the GNU General Public License version 2 as
# published by the Free Software Foundation.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
# See http://www.gnu.org/licenses/gpl-2.0.html for more details.
#

ifeq ($(CONFIG_MTK_GCOV_KERNEL),y)
GCOV_PROFILE := y
endif

#subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mtprof/
#subdir-ccflags-y += -I$(srctree)/kernel/
# XAGA-PORT: 6.12 的 debug_kinfo.h 在 drivers/android/；mrdump.h 在 mt-plat（已由 -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/ 覆盖，这里显式补 mt-plat）
ccflags-y += -I$(srctree)/drivers/android/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat/
#subdir-ccflags-y += -I$(srctree)/drivers/android/

ccflags-y += -DTEXT_OFFSET=$(TEXT_OFFSET)
# XAGA-PORT: OSS drop 把 mrdump 的 obj 规则整段注释掉了，按本目录 BUILD.bazel
# (define_mgk_ddk_ko(name = "mrdump", srcs = [...])) 恢复。
# mediatek-drm / mtk-mml / mtk_heap_debug 依赖它导出的 mrdump_mini_add_extra_file。
obj-$(CONFIG_MTK_AEE_IPANIC) += mrdump.o

mrdump-y := mboot_params.o \
	mrdump_control.o \
	mrdump_mini.o \
	mrdump_panic.o \
	mrdump_helper.o

mrdump-$(CONFIG_ARM64) += mrdump_arm64.o

ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/drm/mediatek/mediatek_v2/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/aee/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/log_store/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mtprof/
ccflags-y += -I$(srctree)/kernel/
# XAGA-PORT: 6.12 的 debug_kinfo.h 在 drivers/android/；mrdump.h 在 mt-plat（已由 -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/ 覆盖，这里显式补 mt-plat）
ccflags-y += -I$(srctree)/drivers/android/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat/

KASAN_SANITIZE := n

# XAGA-PORT: mrdump -- obj 规则被删空；依据 BUILD.bazel name="mrdump"
# srcs = mboot_params/mrdump_control/mrdump_helper/mrdump_mini/mrdump_panic + arm64 分支
# 导出 mrdump_mini_add_extra_file / mrdump_set_extra_dump（显示/blocktag/UFS 都要）
obj-m += mrdump.o
mrdump-y := mboot_params.o mrdump_control.o mrdump_helper.o mrdump_mini.o mrdump_panic.o
mrdump-$(CONFIG_ARM64) += mrdump_arm64.o
mrdump-$(CONFIG_ARM) += mrdump_arm.o
