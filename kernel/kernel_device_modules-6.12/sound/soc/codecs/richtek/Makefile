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

#MODULE_NAME = snd-soc-rt

# additional debugging
#TFA_DEBUG=1

# MTK include path
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/audio_dsp
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/common
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/audio_ipi/include
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include
subdir-ccflags-y += -I$(srctree)/drivers/base

# debugging support (also enables trace_printk)
ccflags-y += -Werror
ccflags-y += $(call cc-option,-Wno-date-time,)

# XAGA-PORT: BUILD.bazel 在本目录定义两个独立模块：
#   name="snd-soc-rt5512"      srcs=["rt5512.c"]
#   name="richtek_spm_cls"     srcs=["richtek_spm_cls.c"]
# OSS 把两条 obj/objs 规则都注释掉了，这里按 bazel 恢复。
# 注意：richtek_spm_cls 用的是 richtek_spm_cls.c，不是 rt5512.c。
snd-soc-rt5512-objs += rt5512.o

obj-$(CONFIG_SND_SOC_RT5512) += snd-soc-rt5512.o richtek_spm_cls.o
