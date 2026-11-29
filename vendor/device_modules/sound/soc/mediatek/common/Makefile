# SPDX-License-Identifier: GPL-2.0
# Classic Kbuild equivalent of this directory's BUILD.bazel.
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/audio_ipi/include
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/adsp/include
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/scp/include
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/scp/rv
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/ultrasound/ultra_common
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/power_throttling
obj-$(CONFIG_DEVICE_MODULES_SND_SOC_MEDIATEK) += snd-soc-mtk-common.o
snd-soc-mtk-common-y := mtk-afe-platform-driver.o mtk-afe-fe-dai.o \
 mtk-mmap-ion.o mtk-usb-offload-ops.o mtk-sram-manager.o \
 mtk-sp-pcm-ops.o mtk-afe-debug.o
snd-soc-mtk-common-$(CONFIG_MTK_ECCCI_DRIVER) += mtk-usip.o
obj-$(CONFIG_SND_SOC_MTK_SMART_PHONE) += mtk-afe-external.o mtk-sp-spk-amp.o
