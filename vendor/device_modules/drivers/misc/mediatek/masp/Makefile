# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2021 MediaTek Inc.

MASP_DRIVER_DIR := $(DEVICE_MODULES_PATH)/drivers/misc/mediatek/masp
ASF_VER := asfv3

subdir-ccflags-y += \
             -I$(MASP_DRIVER_DIR)/$(ASF_VER)/inc \
             -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include

include $(MASP_DRIVER_DIR)/$(ASF_VER)/Makefile.sec

sec-y += $(sec_obj)

# XAGA-PORT: BUILD.bazel define_mgk_ddk_ko(name="sec", srcs=[asfv3/sec/*.c])。
# OSS 把 obj 规则注释掉了，导致 6 个 sec_*.c 无人编译、asf 接口全缺。
obj-$(CONFIG_MTK_SECURITY_SW_SUPPORT) += sec.o

