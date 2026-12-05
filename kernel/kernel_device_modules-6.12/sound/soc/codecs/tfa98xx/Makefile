# make sure that the environment variables ARCH and CROSS_COMPILE
# are set for your architecture and cross compiler
#
# e.g. for Beaglebone black:
# export ARCH := arm
# export CROSS_COMPILE := arm-linux-gnueabihf-
#
# e.g. Samsung Galaxy S6:
# export ARCH := arm64
# export CROSS_COMPILE := aarch64-linux-android-

#MODULE_NAME = snd-soc-tfa98xx

# additional debugging
#TFA_DEBUG=1

subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/common

# debugging support (also enables trace_printk)
ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/codecs/tfa98xx/inc
ccflags-y += -DDEBUG -DTFA_NON_DSP_SOLUTION
ccflags-y += -Werror
ccflags-y += $(call cc-option,-Wno-date-time,)

# XAGA-PORT: OSS drop 把 snd-soc-tfa98xx 的 objs/obj 规则和 TFA_DEBUG 分支
# 全注释了，成品 vendor_dlkm 里的 snd-soc-tfa98xx.ko 从未产出。按本目录
# BUILD.bazel 的 define_mgk_ddk_ko(name="snd-soc-tfa98xx", srcs=[src/tfa98xx.c
# src/tfa_container.c src/tfa_dsp.c src/tfa_init.c], local_defines=
# ["TFA_NON_DSP_SOLUTION"]) 恢复。
snd-soc-tfa98xx-objs += src/tfa98xx.o
snd-soc-tfa98xx-objs += src/tfa_container.o
snd-soc-tfa98xx-objs += src/tfa_dsp.o
snd-soc-tfa98xx-objs += src/tfa_init.o

ifdef TFA_DEBUG
ccflags-y += -DTFA_DEBUG -DDEBUG
snd-soc-tfa98xx-objs += src/tfa_debug.o
endif

obj-$(CONFIG_SND_SOC_TFA9874) += snd-soc-tfa98xx.o

