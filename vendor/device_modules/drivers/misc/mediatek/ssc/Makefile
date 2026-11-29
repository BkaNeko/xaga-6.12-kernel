#SSC_BUILD_FOLDER=$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/ssc

#ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
#ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/tinysys_scmi/

# include gpu header
#ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq/v2/include/

#ccflags-y += -I$(SSC_BUILD_FOLDER)/inc/

#SSC_MODULE += ssc_module.o

#Generic build
#SSC_SRC = $(SSC_MODULE)
obj-$(CONFIG_MTK_SSC_MODULE) = mtk-ssc.o
# XAGA-PORT: composite object list was commented out, so mtk-ssc.o had no rule.
mtk-ssc-objs += ssc_module.o

#Generic subdir build
obj-$(CONFIG_MTK_SSC_MODULE) += debug/
