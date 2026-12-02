ifneq ($(CONFIG_MTK_TINYSYS_SCMI),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/tinysys_scmi/
endif
# XAGA-PORT: OSS drop 只给了 ccflags，obj 规则缺失。BUILD.bazel:
# name="pmsr_v2", conditional_srcs CONFIG_MTK_PMSR -> pmsr_v2.c。
obj-$(CONFIG_MTK_PMSR) += pmsr_v2.o
