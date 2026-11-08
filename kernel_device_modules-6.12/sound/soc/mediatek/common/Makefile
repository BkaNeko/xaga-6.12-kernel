# SPDX-License-Identifier: GPL-2.0

ifeq ($(CONFIG_MTK_GCOV_KERNEL),y)
GCOV_PROFILE := y
endif
DSP_VERSION := hifi3_v2

# adsp include path
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/audio_ipi/include
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/adsp/include
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/scp/include
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/scp/rv

# common driver
#obj-$(CONFIG_DEVICE_MODULES_SND_SOC_MEDIATEK) += snd-soc-mtk-common.o
#snd-soc-mtk-common-objs += mtk-afe-platform-driver.o mtk-afe-fe-dai.o mtk-mmap-ion.o mtk-usb-offload-ops.o
#ifeq ($(CONFIG_MTK_USIP_DRIVER), m)
#    snd-soc-mtk-common-m += mtk-usip.o
#else
#    snd-soc-mtk-common-$(CONFIG_MTK_ECCCI_DRIVER) += mtk-usip.o
#endif
#snd-soc-mtk-common-$(CONFIG_SND_SOC_MTK_SRAM) += mtk-sram-manager.o
#snd-soc-mtk-common-$(CONFIG_SND_SOC_MTK_SMART_PHONE) += mtk-sp-pcm-ops.o mtk-afe-debug.o

# functions for external modules
# XAGA-PORT: 恢复 mtk-afe-external 模块（BUILD.bazel: define_mgk_ddk_ko(name="mtk-afe-external")）。
# mediatek-drm 的 mtk_drm_ddp.c 需要它导出的 notify_vb_audio_control（VP audio trigger）。
obj-$(CONFIG_SND_SOC_MTK_SMART_PHONE) += mtk-afe-external.o

# speaker dynamic detect
#obj-$(CONFIG_SND_SOC_MTK_SMART_PHONE) += mtk-sp-spk-amp.o

# XAGA-PORT: afe-external -- mtk-afe-external.c 导出 notify_vb_audio_control（显示栈依赖）。
# OSS 里 common/Makefile 的 obj 规则被删空，按 BUILD.bazel 恢复最小集。
obj-m += snd-soc-mtk-common.o
snd-soc-mtk-common-y := mtk-afe-platform-driver.o mtk-afe-fe-dai.o
obj-m += mtk-afe-external.o
