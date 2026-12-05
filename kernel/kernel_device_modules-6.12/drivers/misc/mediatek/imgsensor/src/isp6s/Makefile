# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2020 MediaTek Inc.

MTK_PLATFORM := isp6s

MTK_SENSOR_PROJECT :=
MTK_DERIVED_PLATFORM :=

IMGSENSOR_DRIVER_PATH := $(DEVICE_MODULES_PATH)/drivers/misc/mediatek/imgsensor/src
COMMON_VERSION := v1_1
subdir-ccflags-y += -I$(IMGSENSOR_DRIVER_PATH)/common/$(COMMON_VERSION) \
	-I$(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/seninf/ \
	-I$(DEVICE_MODULES_PATH)/drivers/i2c/busses/ \
	-I$(srctree)/drivers/thermal

obj-$(CONFIG_MTK_IMGSENSOR) += imgsensor_isp6s.o
# XAGA-PORT: CONFIG_MTK_IMGSENSOR 未开时（本版 .config 只开了 CUSTOM_KERNEL_IMGSENSOR）
# 兜底编出 imgsensor_isp6s.ko
ifneq (,$(strip $(CONFIG_CUSTOM_KERNEL_IMGSENSOR)))
ifneq (,$(filter $(CONFIG_MTK_IMGSENSOR), m y))
else
obj-m += imgsensor_isp6s.o
endif
endif
imgsensor_isp6s-objs :=
imgsensor_isp6s-objs += ../common/$(COMMON_VERSION)/imgsensor.o
imgsensor_isp6s-objs += ../common/$(COMMON_VERSION)/imgsensor_hw.o
imgsensor_isp6s-objs += ../common/$(COMMON_VERSION)/imgsensor_i2c.o
imgsensor_isp6s-objs += ../common/$(COMMON_VERSION)/imgsensor_legacy.o
imgsensor_isp6s-objs += ../common/$(COMMON_VERSION)/imgsensor_proc.o
imgsensor_isp6s-objs += ../common/$(COMMON_VERSION)/imgsensor_pwr_seq.o
imgsensor_isp6s-objs += ../common/$(COMMON_VERSION)/imgsensor_sensor_list.o
imgsensor_isp6s-objs += ../common/$(COMMON_VERSION)/seninf_clk.o
imgsensor_isp6s-objs += ../common/$(COMMON_VERSION)/seninf.o

IMG_COMMON_CODE_PATH := ../common/$(COMMON_VERSION)
# This target is also selected by CUSTOM_KERNEL_IMGSENSOR. Its shared
# N3D Makefile otherwise checks only CONFIG_MTK_IMGSENSOR and drops the
# functions called unconditionally by imgsensor.c.
imgsensor_isp6s-objs += $(IMG_COMMON_CODE_PATH)/n3d_fsync/n3d.o \
 $(IMG_COMMON_CODE_PATH)/n3d_fsync/n3d_clk.o \
 $(IMG_COMMON_CODE_PATH)/n3d_fsync/n3d_hw.o \
 $(IMG_COMMON_CODE_PATH)/n3d_fsync/vsync_recorder.o \
 $(IMG_COMMON_CODE_PATH)/n3d_fsync/frame-sync/frame_sync.o \
 $(IMG_COMMON_CODE_PATH)/n3d_fsync/frame-sync/frame_sync_algo.o \
 $(IMG_COMMON_CODE_PATH)/n3d_fsync/frame-sync/frame_monitor.o
N3D_DRIVER_PATH := $(IMGSENSOR_DRIVER_PATH)/common/$(COMMON_VERSION)/n3d_fsync
subdir-ccflags-y += -I$(N3D_DRIVER_PATH) -I$(N3D_DRIVER_PATH)/frame-sync

# for adding sensor driver
define add_subdrv
$(eval subdrv-rpath = $1)
$(info path: $(src)/$1/Makefile)
$(eval include $(src)/$1/Makefile)
endef

define FILTER_DRV
ifeq ($(wildcard $(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/camera_project/$(MTK_SENSOR_PROJECT)/$(1)),)
ifeq ($(wildcard $(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/$(1)),)
ifeq ($(wildcard $(IMGSENSOR_DRIVER_PATH)/common/$(COMMON_VERSION)/$(1)),)
unknown_drv += $(1)
else
common_drv += $(1)
endif
else
platform_drv += $(1)
endif
else
project_drv += $(1)
endif
endef

$(foreach drv,$(subst $\",,$(CONFIG_CUSTOM_KERNEL_IMGSENSOR)),$(eval $(call FILTER_DRV,$(drv))))

CUSTOM_KERNEL_KNOWN_DRV := $(filter-out $(unknown_drv),$(subst $\",,$(CONFIG_CUSTOM_KERNEL_IMGSENSOR)))
CUSTOM_KERNEL_FLAGS := $(addprefix -D, $(shell echo $(CUSTOM_KERNEL_KNOWN_DRV) | tr a-z A-Z))
subdir-ccflags-y += $(CUSTOM_KERNEL_FLAGS)

ifneq ($(unknown_drv),)
$(info unknown_drv: $(unknown_drv))
endif

ifneq ($(common_drv),)
$(info common_drv : $(common_drv))
$(foreach drv,$(common_drv),$(eval $(call add_subdrv,../common/$(COMMON_VERSION)/$(drv))))
endif
ifneq ($(platform_drv),)
$(info platform_drv : $(platform_drv))
$(foreach drv,$(platform_drv),$(eval $(call add_subdrv,$(drv))))
endif
ifneq ($(project_drv),)
$(info project_drv : $(project_drv))
$(foreach drv, $(project_drv), $(eval $(call add_subdrv,camera_project/$(MTK_SENSOR_PROJECT)/$(drv))))
endif

ifeq (,$(wildcard $(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/camera_project/$(MTK_SENSOR_PROJECT)/camera_hw))
ifeq (,$(wildcard $(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/camera_hw_$(MTK_DERIVED_PLATFORM)))
subdir-ccflags-y += -I$(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/camera_hw
$(eval $(call add_subdrv,camera_hw))
else
$(eval $(call add_subdrv,camera_hw_$(MTK_DERIVED_PLATFORM)))
subdir-ccflags-y		+= -I$(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/camera_hw_$(MTK_DERIVED_PLATFORM)
subdir-ccflags-y		+= -I$(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/camera_hw
endif
ifneq ($(project_drv),)
$(eval $(call add_subdrv,camera_project/$(MTK_SENSOR_PROJECT)/camera_hw))
endif
else
$(eval $(call add_subdrv,camera_project/$(MTK_SENSOR_PROJECT)/camera_hw))
subdir-ccflags-y		+= -I$(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/camera_project/$(MTK_SENSOR_PROJECT)/camera_hw
subdir-ccflags-y		+= -I$(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/camera_hw_$(MTK_DERIVED_PLATFORM)
subdir-ccflags-y		+= -I$(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/camera_hw
endif

subdir-ccflags-y		+= -I$(IMGSENSOR_DRIVER_PATH)/common/$(COMMON_VERSION)/camera_hw

## Enable parallelism
# subdir-ccflags-y += -DSENSOR_PARALLEISM

ifneq (,$(wildcard $(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/seninf_$(MTK_DERIVED_PLATFORM)))
subdir-ccflags-y += -I$(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/seninf_$(MTK_DERIVED_PLATFORM)/
$(eval $(call add_subdrv,seninf_$(MTK_DERIVED_PLATFORM)))
else
$(eval $(call add_subdrv,seninf))
endif

# XAGA-PORT: ../common/v1_1/*.c 与 6 颗 xaga 传感器都需要这些 include
#   1) seninf_cfg.h / seninf_clk.h 在 isp6s/seninf/ 下（subdir-ccflags 覆盖不到 ../common）
#   2) xaga 传感器是 v4l2 风味，要 kd_imgsensor_define_v4l2.h（本仓只在外部树 mtkcam/imgsensor/inc）
ccflags-y += -I$(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/seninf
ccflags-y += -I$(IMGSENSOR_DRIVER_PATH)/common/$(COMMON_VERSION)
ccflags-y += -I$(srctree)/../vendor/mediatek/kernel_modules/mtkcam/imgsensor/inc

subdir-ccflags-y += -DNO_I2C_MTK -DNO_CLK_METER -DSENINF_USE_RPM -DDFS_CTRL_BY_OPP
subdir-ccflags-y += -DSENINF_N3D_SUPPORT

# XAGA-PORT: 本目录/本风味的 -I 必须排在 KCFLAGS 的 -I$(OUT)/vendor-inc 之前。
# vendor-inc 是 scripts/vendor-includes.txt 里 466 个目录扁平化的产物，里面还留着
# imgsensor/src/common/v1（旧 v1 风味）和 isp3_m/camera_hw 的同名头，于是
# imgsensor_hw.h / imgsensor_i2c.h / imgsensor_sensor.h / imgsensor_cfg_table.h
# 会被解析成别的风味，报 redefinition of 'IMGSENSOR_HW_CFG'、
# field has incomplete type 'struct IMGSENSOR_I2C_CFG' / 'struct i2c_adapter'。
# LINUXINCLUDE 在 c_flags 里排在 KCFLAGS/ccflags-y 之前，因此把本风味的平铺目录
# 提上去；camera_hw 本身不能提（它带 regulator/、gpio/、mclk/ 子目录，
# 会把内核 <regulator/regulator.h> 抢过去），改用 -include 先占住 include guard。
IMGSENSOR_HW_INC := $(IMGSENSOR_DRIVER_PATH)/common/$(COMMON_VERSION)/camera_hw
LINUXINCLUDE := 	-I$(IMGSENSOR_DRIVER_PATH)/common/$(COMMON_VERSION) \
	-I$(IMGSENSOR_DRIVER_PATH)/$(MTK_PLATFORM)/seninf \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/imgsensor/inc \
	$(LINUXINCLUDE)
ccflags-y += -include $(IMGSENSOR_HW_INC)/imgsensor_platform.h
ccflags-y += -include $(IMGSENSOR_HW_INC)/imgsensor_cfg_table.h

$(info imgsensor_isp6s-objs : $(imgsensor_isp6s-objs))
$(info imgsensor_isp6s subdir-ccflags-y : $(subdir-ccflags-y))
