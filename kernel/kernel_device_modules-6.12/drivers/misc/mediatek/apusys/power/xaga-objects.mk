# SPDX-License-Identifier: GPL-2.0
# Generated from BUILD.bazel by scripts/gen-apusys-kbuild.py.
# Do not add Kbuild-generated .mod.o files to these lists.
obj-$(CONFIG_MTK_APUSYS_SUPPORT) += apu_top.o
apu_top-y := \
	2.5/backward_compatible/apu_power_table.o \
	2.5/common/apu-clk.o \
	2.5/common/apu-common.o \
	2.5/common/apu-dbg.o \
	2.5/common/apu-driver.o \
	2.5/common/apu-of.o \
	2.5/common/apu-plat.o \
	2.5/common/apu-regulator.o \
	2.5/common/apu-rpc.o \
	2.5/common/apu-trace.o \
	2.5/devices/dev-cb.o \
	2.5/devices/dev-freq-conn.o \
	2.5/devices/dev-freq-core.o \
	2.5/devices/dev-freq-iommu.o \
	2.5/devices/dev-freq-mdla.o \
	2.5/devices/dev-freq-vpu.o \
	2.5/devices/dev-vb.o \
	2.5/governor/common.o \
	2.5/governor/gov-apusys-pe.o \
	2.5/governor/gov-apusys.o \
	2.5/governor/gov-constrain.o \
	2.5/governor/gov-user.o \
	3.0/aputop_cdev.o \
	3.0/aputop_drv.o \
	3.0/aputop_rpmsg.o \
	apu_top_entry.o \
	3.0/platform/mt6881_aputop.o \
	3.0/platform/mt6895_aputop.o \
	3.0/platform/mt6991_aputop.o \
	3.0/platform/mt6993_aputop.o \
	3.0/platform/mt6881_pwr_func.o \
	3.0/platform/mt6895_pwr_func.o \
	3.0/platform/mt6991_pwr_func.o \
	3.0/platform/mt6993_pwr_func.o \
	3.0/platform/mt6881_ao.o \
	3.0/platform/mt6993_ao.o \
	3.0/platform/mt6993_pwr_ce.o \
	3.0/platform/mt6993_apuce_impl.o
ccflags-y += -iquote$(src)/2.5/common -I$(src)/2.5/common
ccflags-y += -iquote$(src)/2.5/inc -I$(src)/2.5/inc
ccflags-y += -iquote$(src)/2.5/inc/events -I$(src)/2.5/inc/events
ccflags-y += -iquote$(src)/3.0/inc -I$(src)/3.0/inc
ccflags-y += -iquote$(src)/3.0/inc/platform -I$(src)/3.0/inc/platform
ccflags-y += -iquote$(src)/. -I$(src)/.
ccflags-y += -DMT6881_PLAT_DATA
ccflags-y += -DMT6895_PLAT_DATA
ccflags-y += -DMT6991_PLAT_DATA
ccflags-y += -DMT6993_PLAT_DATA
ccflags-y += -I$(srctree)/drivers/devfreq
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/soc/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/apusys/debug
ccflags-y += -I$(DEVICE_MODULES_PATH)/include/linux/soc/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/apusys/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/power_throttling/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat
