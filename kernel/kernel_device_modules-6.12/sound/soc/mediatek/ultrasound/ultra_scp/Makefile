# SPDX-License-Identifier: GPL-2.0

# MTK Platform Support

# include path
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/common/
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/ultrasound/ultra_common

ifneq ($(CONFIG_MTK_TINYSYS_SCP_SUPPORT),)
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/scp/include
endif

# XAGA-PORT: BUILD.bazel 定义 snd-soc-mtk-scp-ultra.ko，srcs 比 OSS 注释里的
# objs 多一个 mtk-scp-ultra_dump.c（platform-driver 调用 ultra_dump_init /
# ultra_start_dump，漏掉会在链接后留下未定义符号）。按 bazel 恢复完整列表。
snd-soc-mtk-scp-ultra-objs := \
	mtk-scp-ultra-pcm.o \
	mtk-scp-ultra-mem-control.o \
	mtk-scp-ultra-platform-driver.o \
	mtk-scp-ultra-common.o \
	mtk-scp-ultra_dump.o \
	ultra_ipi.o

obj-$(CONFIG_MTK_ULTRASND_PROXIMITY) += snd-soc-mtk-scp-ultra.o
