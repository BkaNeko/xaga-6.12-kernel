# SPDX-License-Identifier: GPL-2.0
# Match BUILD.bazel without modifying the GKI configuration.
ccflags-y += -Werror -I$(src) -I$(src)/../mtk-vcodec
ccflags-y += -iquote$(DEVICE_MODULES_PATH)/include/linux/soc/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/include/linux/soc/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/rv
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/rv_v2
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/trusted_mem
ccflags-y += -I$(srctree)/arch/arm
obj-$(CONFIG_VIDEO_MEDIATEK_VCU) += mtk-vcu.o
mtk-vcu-y := mtk_vcu.o mtk_vcodec_mem.o
