#source files
LPM_CPUIDLE_GOV_OBJS += lpm-mhsp.o
LPM_CPUIDLE_GOV_OBJS += lpm_gov_dbg_fs.o

LPM_CPUIDLE_GOV_NAME=lpm-gov-$(subst ",,${CONFIG_MTK_CPU_IDLE_GOV_VERSION})

#Generic build
BUILD_MTK_GOV=${LPM_CPUIDLE_GOV_NAME}
obj-$(CONFIG_MTK_CPU_IDLE_GOV) += ${BUILD_MTK_GOV}.o

${BUILD_MTK_GOV}-objs += $(LPM_CPUIDLE_GOV_OBJS)
ccflags-y += -I$(src)

# Standalone governor profile: the full low-power module is not selected,
# but retention controls still need the native sysfs implementation.
ifeq ($(filter y m,$(CONFIG_MTK_LOW_POWER_MODULE)),)
LPM_GOV_FS_DIR := ../../mtk_lpm_fs
${BUILD_MTK_GOV}-objs += $(LPM_GOV_FS_DIR)/mtk_cpuidle_sysfs.o \
 $(LPM_GOV_FS_DIR)/mtk_lp_sysfs.o $(LPM_GOV_FS_DIR)/mtk_suspend_sysfs.o \
 $(LPM_GOV_FS_DIR)/mtk_spm_sysfs.o $(LPM_GOV_FS_DIR)/mtk_lpm_sysfs.o \
 $(LPM_GOV_FS_DIR)/mtk_lp_sysfs_procfs.o $(LPM_GOV_FS_DIR)/mtk_gov_sysfs.o
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/lpm/mtk_lpm_fs
endif
