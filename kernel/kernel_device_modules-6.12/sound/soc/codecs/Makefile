# SPDX-License-Identifier: GPL-2.0

ifneq ($(CONFIG_MTK_TINYSYS_SCP_SUPPORT),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/scp/include
endif

ifneq ($(CONFIG_DEVICE_MODULES_SND_SOC_MEDIATEK),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/common
endif

snd-soc-mt6338-objs := mt6338.o
snd-soc-mt6351-objs := mt6351.o
snd-soc-mt6358-objs := mt6358.o
snd-soc-mt6359-objs := mt6359.o
snd-soc-mt6660-objs := mt6660.o
snd-soc-mt6359-accdet-objs := mt6359-accdet.o
snd-soc-mt6359p-accdet-objs := mt6359p-accdet.o
# XAGA-PORT: snd-soc-mt6368.ko 在成品 vendor_dlkm 里，OSS 把下面两条规则注释了。
# 按本目录 BUILD.bazel 的 define_mgk_ddk_ko(name="snd-soc-mt6368",
# srcs=["mt6368.c","mt6368.h"]) 恢复。
snd-soc-mt6368-objs := mt6368.o
#snd-soc-mt6681-objs := mt6681.o
snd-soc-hdmi-codec-objs := hdmi-codec.o
snd-soc-rt5509-objs += rt5509.o rt5509-calib.o
#snd-soc-mt6366-objs := mt6358.o

obj-$(CONFIG_SND_SOC_MT6338)	+= snd-soc-mt6338.o
obj-$(CONFIG_DEVICE_MODULES_SND_SOC_MT6351)	+= snd-soc-mt6351.o
obj-$(CONFIG_DEVICE_MODULES_SND_SOC_MT6358)	+= snd-soc-mt6358.o
obj-$(CONFIG_DEVICE_MODULES_SND_SOC_MT6359)	+= snd-soc-mt6359.o
obj-$(CONFIG_DEVICE_MODULES_SND_SOC_MT6359P)	+= snd-soc-mt6359.o
obj-$(CONFIG_DEVICE_MODULES_SND_SOC_MT6359_ACCDET) += mt6359-accdet.o
# XAGA-PORT: mt6368-accdet.ko 在成品 vendor_dlkm 里（BUILD.bazel 的
# define_mgk_ddk_ko(name="mt6368-accdet", srcs=["mt6368-accdet.c"])），
# OSS 的 Makefile 完全没有这条规则，按 bazel 补上；Kconfig 符号为
# SND_SOC_MT6368_ACCDET（不是 DEVICE_MODULES_ 前缀）。
obj-$(CONFIG_SND_SOC_MT6368_ACCDET) += mt6368-accdet.o
obj-$(CONFIG_DEVICE_MODULES_SND_SOC_MT6660)	+= snd-soc-mt6660.o
# XAGA-PORT: snd-soc-mt6368.ko 见上（源码同目录 mt6368.c）
obj-$(CONFIG_SND_SOC_MT6368)	+= snd-soc-mt6368.o
#obj-$(CONFIG_SND_SOC_MT6681)	+= snd-soc-mt6681.o
obj-$(CONFIG_DEVICE_MODULES_SND_SOC_HDMI_CODEC)	+= snd-soc-hdmi-codec.o
obj-$(CONFIG_SND_SOC_RT5512)	+= richtek/
obj-$(CONFIG_SND_SOC_AW883XX)	+= aw883xx/
obj-$(CONFIG_SND_SOC_TFA9874)	+= tfa98xx/
#for AWINIC AW882XX Smart PA
obj-$(CONFIG_SND_SMARTPA_AW882XX)	+= aw882xx/
obj-$(CONFIG_SND_SOC_RT5509) 	+= snd-soc-rt5509.o
obj-$(CONFIG_SND_SOC_AK7709)	+= ak7709/
obj-$(CONFIG_SND_SOC_HFDA80X)	+= hfda80x/
#obj-$(CONFIG_DEVICE_MODULES_SND_SOC_MT6366)	+= snd-soc-mt6366.o
obj-$(CONFIG_SND_SOC_FS16XX)    += fs18xx/
obj-$(CONFIG_USB_SWITCH_ET7480) += et7480/
obj-$(CONFIG_SND_SOC_ES8311_AUTO)	+= es8311/
obj-$(CONFIG_SND_SOC_AW85601)	+= aw85601/
obj-$(CONFIG_SND_SOC_AW836XX)	+= aw836xx/
obj-$(CONFIG_SND_SOC_SIA91XX)	+= sia91xx/
