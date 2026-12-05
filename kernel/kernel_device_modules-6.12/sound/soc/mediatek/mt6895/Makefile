# SPDX-License-Identifier: GPL-2.0

# MENU Governor Predict(low power) include path
ifneq ($(CONFIG_MTK_ACAO_SUPPORT),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/base/power/mcdi/include/
endif

# adsp include path
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/audio_ipi/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/audio_dsp

# spm include path
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/base/power/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat/$(MTK_PLATFORM)/include

# XAGA-PORT: OSS drop 的 mt6895/Makefile 只有 ccflags，没有本平台的 obj 规则，
# 成品 ramdisk 里的 snd-soc-mt6895-afe.ko / mt6895-mt6368.ko 从未产出。按本目录
# BUILD.bazel 的两个 define_mgk_ddk_ko 目标恢复（srcs 列表一一对应）。
# platform driver
snd-soc-mt6895-afe-objs := \
	mt6895-afe-pcm.o \
	mt6895-afe-clk.o \
	mt6895-afe-gpio.o \
	mt6895-dai-adda.o \
	mt6895-afe-control.o \
	mt6895-dai-i2s.o \
	mt6895-dai-hw-gain.o \
	mt6895-dai-src.o \
	mt6895-dai-pcm.o \
	mt6895-dai-hostless.o \
	mt6895-misc-control.o \
	mt6895-dai-tdm.o

obj-$(CONFIG_DEVICE_MODULES_SND_SOC_MT6895) += snd-soc-mt6895-afe.o

# machine driver
obj-$(CONFIG_DEVICE_MODULES_SND_SOC_MT6895_MT6368) += mt6895-mt6368.o
