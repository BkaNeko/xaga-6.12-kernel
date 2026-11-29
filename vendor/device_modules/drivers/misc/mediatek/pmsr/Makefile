ifneq ($(CONFIG_MTK_TINYSYS_SSPM_V2),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm/v2
else ifneq ($(CONFIG_MTK_TINYSYS_SCMI),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/tinysys_scmi/
endif

obj-$(CONFIG_MTK_PMSR) += v2/
obj-$(CONFIG_MTK_PMSR) += v3/
obj-$(CONFIG_MTK_PMSR) += v4/

# XAGA-PORT: pmsr —— OSS drop 只留了 v2/v3/v4 三个子目录的 obj 规则，顶层 pmsr.c
# 的规则被删空。BUILD.bazel: name="pmsr", conditional_srcs CONFIG_MTK_PMSR -> pmsr.c，
# 且 mgk_64.bzl 把 pmsr 这个 target 指给 mt6789/mt6855/mt6895 —— xaga 要的是
# 顶层 pmsr.ko（原厂 vendor_dlkm 清单里也只有 pmsr.ko）。
obj-$(CONFIG_MTK_PMSR) += pmsr.o
