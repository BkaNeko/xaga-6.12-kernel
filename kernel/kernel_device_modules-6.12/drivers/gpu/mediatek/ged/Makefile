# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: 原 Makefile 的 obj 规则被删空（OSS drop）。按本目录 BUILD.bazel 的
# define_mgk_ddk_ko(name="ged") 重建（22 个 src/ged*.c + local_defines + copts）。
# XAGA-PORT: 取自本目录 BUILD.bazel 的 local_defines（GED 的行为全靠这些开关）
ccflags-y += -DMTK_GPUFREQ_V2 -DMTK_GED_KPI -DMET_USER_EVENT_SUPPORT -DMTK_GPU_DVFS \
             -DGED_DVFS_DEBUG_BUF -DMTK_GPU_BM_2 -DCONFIG_MTK_GPU_FW_IDLE \
             -DCONFIG_MTK_GPU_APO_SUPPORT -DCONFIG_MTK_GPU_POWER_ON_OFF_TEST \
             -DMTK_GPU_SLC_POLICY -DMTK_GPU_MEMSYS_UTIL
ccflags-y += -I$(DEVICE_MODULES_PATH)/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/ged/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/ged/include/platform
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/hal
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq/v1/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq/v2/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpufreq/v2_legacy/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpueb/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpueb
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/gpu_bm
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/mediatek/mt-plat
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/gpu/drm/mediatek/mediatek_v2
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/dma-buf/heaps
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/thermal/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/qos
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm/v2
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/cmdq/v3
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat

obj-m += ged.o
ged-y := src/ged.o src/ged_base.o src/ged_main.o src/ged_sysfs.o src/ged_hal.o \
         src/ged_log.o src/ged_bridge.o src/ged_monitor_3D_fence.o \
         src/ged_notify_sw_vsync.o src/ged_hashtable.o src/ged_thread.o \
         src/ged_ge.o src/ged_dvfs.o src/ged_gpu_tuner.o src/ged_kpi.o \
         src/ged_eb.o src/ged_gpu_bm.o src/ged_gpu_slc.o src/ged_mali_event.o \
         src/ged_gpu_memsys.o

ifeq ($(CONFIG_MTK_GPUFREQ_V2),y)
ged-y += src/ged_gpufreq_v2.o src/ged_dcs.o
else
ged-y += src/ged_gpufreq_v1.o
endif
ged-$(CONFIG_DEBUG_FS) += src/ged_debugFS.o
ged-$(CONFIG_SYNC_FILE) += src/ged_sync.o
