# SPDX-License-Identifier: GPL-2.0
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat

ifneq ($(filter y m, $(CONFIG_MTK_MME_SUPPORT)),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mme
endif

obj-$(CONFIG_DRM_PANEL_M12A_36_02_0A_DSC_CMD) += panel-m12a-36-02-0a-dsc-cmd.o
obj-$(CONFIG_DRM_PANEL_M12A_42_02_0B_DSC_CMD) += panel-m12a-42-02-0b-dsc-cmd.o

obj-$(CONFIG_DRM_PANEL_NT37801_MSYNC2_RTE) += panel-nt37801-msync2-rte.o
obj-$(CONFIG_DRM_PANEL_BOE_TV106C9MLL0) += ocp2138_i2c.o
obj-$(CONFIG_DRM_PANEL_MAXIAM_MAX96851) += panel-maxiam-max96851.o
obj-$(CONFIG_DRM_PANEL_VTDR6126A_VDO_144HZ) += panel-vtdr6126a-vdo-144hz.o

# XAGA-PORT: xaga(Redmi Note 11T Pro) 面板与屏 bias —— 由 5.10 baseline 移植
# 来源: src/xaga-baseline/drivers/gpu/drm/panel/{panel-l16-*-dsc-vdo.c,leds-ktz8863a.c}
obj-$(CONFIG_DRM_PANEL_L16_42_02_0A_DSC_VDO) += panel-l16-42-02-0a-dsc-vdo.o
obj-$(CONFIG_DRM_PANEL_L16_36_02_0B_DSC_VDO) += panel-l16-36-02-0b-dsc-vdo.o
obj-$(CONFIG_DRM_PANEL_LEDS_KTZ8863A) += leds-ktz8863a.o

ccflags-$(CONFIG_DRM_MEDIATEK_PANEL) += -I$(DEVICE_MODULES_PATH)/drivers/leds/

# XAGA-PORT: mtk_drm_gateic 提供 mtk_drm_gateic_set_backlight（leds-mtk-disp/drm 依赖），
# OSS 没给规则。

# XAGA-PORT: gateic-composite -- gateic 直接引用 panel-i2c/RT4831A/RT4801H 的非导出符号
obj-m += mtk-drm-gateic.o
mtk-drm-gateic-y := mtk_drm_gateic.o mtk_drm_panel_i2c.o \
                    mtk_drm_gateic_rt4831a.o mtk_drm_gateic_rt4801h.o
