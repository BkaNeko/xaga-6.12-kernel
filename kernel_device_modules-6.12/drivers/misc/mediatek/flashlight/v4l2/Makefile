# XAGA-PORT: 恢复被 OSS 注释的 LM3643/LM3644 规则（Kconfig 符号与 .c 均已在树内，
# out/.config 里 MTK_VIDEO_LM3643/3644 都是 =m，但原来永远不会被编译）。
obj-$(CONFIG_MTK_VIDEO_LM3643)     += lm3643.o
obj-$(CONFIG_MTK_VIDEO_LM3644)     += lm3644.o
# XAGA-PORT: xaga 双色温闪光灯 KTD2687（源码从 5.10 基线
# drivers/misc/mediatek/flashlight/v4l2/ktd2687.c 迁入，compatible=mediatek,ktd2687，
# 对应 xaga_mt6895_camera_v4l2.dtsi:392 的 ktd2687@63 节点）
obj-$(CONFIG_MTK_VIDEO_KTD2687)    += ktd2687.o
obj-$(CONFIG_MTK_VIDEO_OCP81377)   += ocp81377.o
obj-$(CONFIG_MTK_VIDEO_SGM37864)   += sgm37864.o
MTK_CUSTOM_PATH := $(DEVICE_MODULES_PATH)/drivers/misc/mediatek
subdir-ccflags-y += \
	-I$(MTK_CUSTOM_PATH)/flashlight
