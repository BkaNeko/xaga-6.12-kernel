# SPDX-License-Identifier: GPL-2.0

# scp ultra include path
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/common
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/ultrasound/ultra_common

# XAGA-PORT: BUILD.bazel 定义 mtk-scp-ultra.ko（srcs=mtk-scp-ultra.c）。
# OSS 把 obj 规则注释掉了，按 bazel 恢复。
obj-$(CONFIG_MTK_ULTRASND_PROXIMITY) += mtk-scp-ultra.o
