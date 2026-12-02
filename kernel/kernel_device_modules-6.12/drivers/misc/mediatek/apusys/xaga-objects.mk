# SPDX-License-Identifier: GPL-2.0
# Generated from BUILD.bazel by scripts/gen-apusys-kbuild.py.
# Do not add Kbuild-generated .mod.o files to these lists.
obj-$(CONFIG_MTK_APUSYS_SUPPORT) += apusys.o
apusys-y := \
	core/apusys_core.o \
	util/apusys_trace.o \
	util/apu_bmap.o \
	secure_mem/smmu_device.o \
	midware/3.0/mdw_cb_appendix.o \
	midware/3.0/mdw_cmd.o \
	midware/3.0/mdw_cmn.o \
	midware/3.0/mdw_dbg.o \
	midware/3.0/mdw_dev.o \
	midware/3.0/mdw_drv.o \
	midware/3.0/mdw_fence.o \
	midware/3.0/mdw_hs.o \
	midware/3.0/mdw_import.o \
	midware/3.0/mdw_ioctl.o \
	midware/3.0/mdw_mem.o \
	midware/3.0/mdw_mem_pool.o \
	midware/3.0/mdw_sysfs.o \
	midware/3.0/mdw_util.o \
	midware/3.0/plat/ap/mdw_ap.o \
	midware/3.0/plat/ap/mdw_ap_cmd.o \
	midware/3.0/plat/ap/mdw_ap_dispr.o \
	midware/3.0/plat/ap/mdw_ap_queue.o \
	midware/3.0/plat/ap/mdw_ap_queue_deadline.o \
	midware/3.0/plat/ap/mdw_ap_queue_norm.o \
	midware/3.0/plat/ap/mdw_ap_rsc.o \
	midware/3.0/plat/ap/mdw_ap_sched.o \
	midware/3.0/plat/ap/mdw_ap_tag.o \
	midware/3.0/plat/ap/sample/mdw_sample.o \
	midware/3.0/plat/cmd_history/mdw_ch.o \
	midware/3.0/plat/dvfs_policy/mdw_dplcy.o \
	midware/3.0/plat/ext/mdw_ext_cmd.o \
	midware/3.0/plat/ext/mdw_ext_drv.o \
	midware/3.0/plat/ext/mdw_ext_hs.o \
	midware/3.0/plat/ext/mdw_ext_ioctl.o \
	midware/3.0/plat/mdw_plat_v2.o \
	midware/3.0/plat/mdw_plat_v4.o \
	midware/3.0/plat/mdw_plat_v6.o \
	midware/3.0/plat/power_budget/mdw_pb.o \
	midware/3.0/plat/rv/mdw_rv.o \
	midware/3.0/plat/rv/mdw_rv_dev.o \
	midware/3.0/plat/rv/mdw_rv_tag.o \
	midware/3.0/plat/sanity/mdw_sanity.o \
	apu_mem/apu_mem_export.o \
	apu_mem/apu_sysmem_aram.o \
	apu_mem/apu_sysmem_dbg.o \
	apu_mem/apu_sysmem_dmaheap.o \
	apu_mem/apu_sysmem_drv.o \
	apu_mem/apu_sysmem_pages.o \
	apu_mem/apummu/common/apummu_boot.o \
	apu_mem/apummu/common/apummu_dbg.o \
	apu_mem/apummu/common/apummu_drv.o \
	apu_mem/apummu/common/apummu_export.o \
	apu_mem/apummu/common/apummu_import.o \
	apu_mem/apummu/common/apummu_mem.o \
	apu_mem/apummu/common/apummu_mgt.o \
	apu_mem/apummu/common/apummu_remote.o \
	apu_mem/apummu/common/apummu_remote_cmd.o \
	apu_mem/apummu/platform/apummu_device.o \
	apu_mem/apummu/platform/apummu_plat.o \
	apu_mem/apummu/platform/mt6881_boot.o \
	apu_mem/apummu/platform/mt6993_boot.o \
	apu_mem/reviser/2.0/common/reviser_dbg.o \
	apu_mem/reviser/2.0/common/reviser_drv.o \
	apu_mem/reviser/2.0/common/reviser_export.o \
	apu_mem/reviser/2.0/common/reviser_hw_mgt.o \
	apu_mem/reviser/2.0/common/reviser_import.o \
	apu_mem/reviser/2.0/common/reviser_mem.o \
	apu_mem/reviser/2.0/common/reviser_power.o \
	apu_mem/reviser/2.0/common/reviser_remote.o \
	apu_mem/reviser/2.0/common/reviser_remote_cmd.o \
	apu_mem/reviser/2.0/common/reviser_table_mgt.o \
	apu_mem/reviser/2.0/platform/reviser_device.o \
	apu_mem/reviser/2.0/platform/reviser_plat.o \
	apu_mem/reviser/2.0/platform/v_1_0/reviser_hw_v1_0.o \
	apu_mem/reviser/2.0/platform/v_1_0/reviser_plat_v1_0.o \
	apu_mem/reviser/2.0/platform/v_1_0/reviser_reg_v1_0.o \
	apu_mem/reviser/2.0/platform/v_rv/reviser_hw_vrv.o \
	apu_mem/reviser/2.0/platform/v_rv/reviser_plat_vrv.o \
	edma/edma_cmd_hnd.o \
	edma/edma_dbgfs.o \
	edma/edma_driver.o \
	edma/edma_plat_device.o \
	edma/edma_rv.o \
	edma/edma_v20.o \
	edma/edma_v30.o \
	mnoc/1.5/common/mnoc_drv.o \
	mnoc/1.5/common/mnoc_pmu.o \
	mnoc/1.5/common/mnoc_rv.o \
	mnoc/1.5/common/mnoc_tag.o \
	mnoc/1.5/platform/mnoc_plat_device.o \
	mnoc/1.5/platform/v1_50/mnoc_hw_v1_50.o \
	mnoc/1.5/platform/v1_51/mnoc_hw_v1_51.o \
	mnoc/1.5/platform/v1_52/mnoc_hw_v1_52.o \
	mnoc/1.5/utilities/mnoc_util.o \
	power/2.5/common/apu-tag.o \
	pbm/apu_power_budget.o \
	mdla/common/mdla_cmd_proc.o \
	mdla/common/mdla_driver.o \
	mdla/common/mdla_ioctl.o \
	mdla/common/mdla_main.o \
	mdla/common/mdla_power_ctrl.o \
	mdla/common/mdla_scheduler.o \
	mdla/interface/mdla_cmd_proc_v1_0.o \
	mdla/interface/mdla_cmd_proc_v1_x.o \
	mdla/interface/mdla_cmd_proc_v1_x_sched.o \
	mdla/interface/mdla_cmd_proc_v2_0.o \
	mdla/interface/mdla_cmd_proc_v2_0_hw_sched.o \
	mdla/interface/mdla_cmd_proc_v2_0_sw_sched.o \
	mdla/interface/mdla_power_ctrl_v1_0.o \
	mdla/interface/mdla_power_ctrl_v1_x.o \
	mdla/interface/mdla_power_ctrl_v2_0.o \
	mdla/platform/mdla_plat_device.o \
	mdla/platform/mdla_plat_driver.o \
	mdla/platform/rv/mdla_data.o \
	mdla/platform/rv/mdla_rv.o \
	mdla/platform/v1_0/mdla_irq_v1_0.o \
	mdla/platform/v1_0/mdla_pmu_v1_0.o \
	mdla/platform/v1_0/mdla_v1_0.o \
	mdla/platform/v1_x/mdla_irq_v1_x.o \
	mdla/platform/v1_x/mdla_pmu_v1_x.o \
	mdla/platform/v1_x/mdla_sched_v1_x.o \
	mdla/platform/v1_x/mdla_v1_x.o \
	mdla/platform/v2_0/mdla_irq_v2_0.o \
	mdla/platform/v2_0/mdla_pmu_v2_0.o \
	mdla/platform/v2_0/mdla_sched_v2_0.o \
	mdla/platform/v2_0/mdla_v2_0.o \
	mdla/utilities/mdla_debug.o \
	mdla/utilities/mdla_ipi.o \
	mdla/utilities/mdla_profile.o \
	mdla/utilities/mdla_trace.o \
	mdla/utilities/mdla_util.o \
	devapc/dapc.o \
	devapc/dapc_cfg.o \
	aiste/aiste_debug.o \
	aiste/aiste_drv.o \
	aiste/aiste_ioctl.o \
	aiste/aiste_qos.o \
	aiste/aiste_scmi.o \
	aiste/aiste_thread.o \
	apusys_rv/aov_recovery.o \
	apusys_rv/apu_config.o \
	apusys_rv/apu_coredump.o \
	apusys_rv/apu_debug.o \
	apusys_rv/apu_deepidle.o \
	apusys_rv/apu_excep.o \
	apusys_rv/apu_ipi.o \
	apusys_rv/apu_ipi_ut.o \
	apusys_rv/apu_mbox.o \
	apusys_rv/apu_mem.o \
	apusys_rv/apu_procfs.o \
	apusys_rv/apu_regdump.o \
	apusys_rv/apu_rproc.o \
	apusys_rv/apu_timesync.o \
	apusys_rv/apusys_rv_tag.o \
	apusys_rv/1.0/mt6893_plat.o \
	apusys_rv/2.0/mt6895_plat.o \
	apusys_rv/3.0/mt6881_plat.o \
	apusys_rv/3.0/mt6991_plat.o \
	apusys_rv/4.0/mt6993_plat.o \
	apusys_ce/1.0/apu_ce_excep_v1.o \
	apusys_ce/2.0/apu_ce_excep_v2.o \
	apusys_ce/apu_ce_excep.o \
	ipi/mtk_apu_rpmsg.o \
	hw_logger/1.0/logger_v1.o \
	hw_logger/2.0/logger_v2.o \
	hw_logger/2.0/logger_v2_ipi.o \
	hw_logger/2.0/logger_v2_procfs.o \
	hw_logger/hw_logger.o \
	sw_logger/sw_logger.o \
	mvpu/common/mvpu_config.o \
	mvpu/common/mvpu_driver.o \
	mvpu/common/mvpu_plat.o \
	mvpu/common/mvpu_sysfs.o \
	mvpu/platform/v2/2.0/mvpu20_handler.o \
	mvpu/platform/v2/2.0/mvpu20_ipi.o \
	mvpu/platform/v2/2.0/mvpu20_platdata.o \
	mvpu/platform/v2/2.0/mvpu20_sec.o \
	mvpu/platform/v2/2.0/mvpu20_valid.o \
	mvpu/platform/v2/2.5/mvpu25_handler.o \
	mvpu/platform/v2/2.5/mvpu25_ipi.o \
	mvpu/platform/v2/2.5/mvpu25_platdata.o \
	mvpu/platform/v2/2.5/mvpu25_sec.o \
	mvpu/platform/v2/2.5/mvpu25_valid.o \
	mvpu/platform/v2/mvpu2_preempt.o \
	mvpu/platform/v3/3.0/mvpu30_handler.o \
	mvpu/platform/v3/3.0/mvpu30_ipi.o \
	mvpu/platform/v3/3.0/mvpu30_platdata.o \
	mvpu/platform/v3/3.0/mvpu30_sec.o \
	mvpu/platform/v3/3.0/mvpu30_valid.o \
	mvpu/platform/v3/mvpu3_preempt.o \
	aps/aps_driver.o \
	aps/aps_ipi.o \
	aps/aps_sysfs.o \
	hds/hds_cmd.o \
	hds/hds_dev.o \
	hds/hds_drv.o \
	hds/hds_sysfs.o \
	hds/platform/1.0/hds_plat_1_0.o \
	hds/platform/1.0/hds_plat_1_0_tag.o \
	hds/platform/hds_plat.o

ifneq ($(filter y m,$(CONFIG_MTK_APUSYS_DEBUG)),)
apusys-y += debug/apu_tags.o debug/apu_tp.o debug/1.0/common/debug_drv.o debug/1.0/platform/debug_plat_device.o debug/1.0/platform/debug_platform.o
endif

ifneq ($(filter y m,$(CONFIG_MTK_APUSYS_VPU_DEBUG)),)
apusys-y += vpu/4.5/vpu_tag.o vpu/4.5/vpu_met.o
endif

ifneq ($(filter y m,$(CONFIG_MTK_APUSYS_VPU)),)
apusys-y += vpu/4.5/vpu_main.o vpu/4.5/vpu_algo.o vpu/4.5/vpu_cmd.o vpu/4.5/vpu_hw.o vpu/4.5/vpu_mem.o vpu/4.5/vpu_power.o vpu/4.5/vpu_cfg.o vpu/4.5/vpu_debug.o vpu/4.5/vpu_dump.o
endif

ifneq ($(filter y m,$(CONFIG_MTK_QOS_FRAMEWORK)),)
apusys-y += mnoc/1.5/common/mnoc_dbg.o mnoc/1.5/common/mnoc_qos.o mnoc/1.5/common/mnoc_qos_sys.o
endif
ccflags-y += -iquote$(src)/include -I$(src)/include
ccflags-y += -iquote$(src)/debug -I$(src)/debug
ccflags-y += -iquote$(src)/midware/3.0 -I$(src)/midware/3.0
ccflags-y += -iquote$(src)/midware/3.0/plat -I$(src)/midware/3.0/plat
ccflags-y += -iquote$(src)/midware/3.0/plat/ap -I$(src)/midware/3.0/plat/ap
ccflags-y += -iquote$(src)/midware/3.0/plat/ap/sample -I$(src)/midware/3.0/plat/ap/sample
ccflags-y += -iquote$(src)/midware/3.0/plat/cmd_history -I$(src)/midware/3.0/plat/cmd_history
ccflags-y += -iquote$(src)/midware/3.0/plat/dvfs_policy -I$(src)/midware/3.0/plat/dvfs_policy
ccflags-y += -iquote$(src)/midware/3.0/plat/ext -I$(src)/midware/3.0/plat/ext
ccflags-y += -iquote$(src)/midware/3.0/plat/power_budget -I$(src)/midware/3.0/plat/power_budget
ccflags-y += -iquote$(src)/midware/3.0/plat/rv -I$(src)/midware/3.0/plat/rv
ccflags-y += -iquote$(src)/midware/3.0/plat/sanity -I$(src)/midware/3.0/plat/sanity
ccflags-y += -iquote$(src)/apu_mem -I$(src)/apu_mem
ccflags-y += -iquote$(src)/apu_mem/reviser/2.0/common -I$(src)/apu_mem/reviser/2.0/common
ccflags-y += -iquote$(src)/apu_mem/reviser/2.0/platform -I$(src)/apu_mem/reviser/2.0/platform
ccflags-y += -iquote$(src)/apu_mem/reviser/2.0/platform/v_1_0 -I$(src)/apu_mem/reviser/2.0/platform/v_1_0
ccflags-y += -iquote$(src)/apu_mem/reviser/2.0/platform/v_rv -I$(src)/apu_mem/reviser/2.0/platform/v_rv
ccflags-y += -iquote$(src)/apu_mem/apummu/common -I$(src)/apu_mem/apummu/common
ccflags-y += -iquote$(src)/apu_mem/apummu/platform -I$(src)/apu_mem/apummu/platform
ccflags-y += -iquote$(src)/edma -I$(src)/edma
ccflags-y += -iquote$(src)/mnoc/1.5/common -I$(src)/mnoc/1.5/common
ccflags-y += -iquote$(src)/mnoc/1.5/platform -I$(src)/mnoc/1.5/platform
ccflags-y += -iquote$(src)/mnoc/1.5/platform/v1_50 -I$(src)/mnoc/1.5/platform/v1_50
ccflags-y += -iquote$(src)/mnoc/1.5/platform/v1_51 -I$(src)/mnoc/1.5/platform/v1_51
ccflags-y += -iquote$(src)/mnoc/1.5/platform/v1_52 -I$(src)/mnoc/1.5/platform/v1_52
ccflags-y += -iquote$(src)/mnoc/1.5/utilities -I$(src)/mnoc/1.5/utilities
ccflags-y += -iquote$(src)/mnoc/1.5/interface -I$(src)/mnoc/1.5/interface
ccflags-y += -iquote$(src)/debug/1.0/common -I$(src)/debug/1.0/common
ccflags-y += -iquote$(src)/debug/1.0/platform -I$(src)/debug/1.0/platform
ccflags-y += -iquote$(src)/debug/1.0/interface -I$(src)/debug/1.0/interface
ccflags-y += -iquote$(src)/power/2.5/inc -I$(src)/power/2.5/inc
ccflags-y += -iquote$(src)/power/3.0/inc -I$(src)/power/3.0/inc
ccflags-y += -iquote$(src)/power/3.0/inc/platform -I$(src)/power/3.0/inc/platform
ccflags-y += -iquote$(src)/pbm -I$(src)/pbm
ccflags-y += -iquote$(src)/mdla -I$(src)/mdla
ccflags-y += -iquote$(src)/devapc -I$(src)/devapc
ccflags-y += -iquote$(src)/aiste -I$(src)/aiste
ccflags-y += -iquote$(src)/vpu/4.5 -I$(src)/vpu/4.5
ccflags-y += -iquote$(src)/apusys_rv -I$(src)/apusys_rv
ccflags-y += -iquote$(src)/apusys_rv/4.0 -I$(src)/apusys_rv/4.0
ccflags-y += -iquote$(src)/apusys_ce -I$(src)/apusys_ce
ccflags-y += -iquote$(src)/apusys_ce/1.0 -I$(src)/apusys_ce/1.0
ccflags-y += -iquote$(src)/apusys_ce/2.0 -I$(src)/apusys_ce/2.0
ccflags-y += -iquote$(src)/ipi -I$(src)/ipi
ccflags-y += -iquote$(src)/sw_logger -I$(src)/sw_logger
ccflags-y += -iquote$(src)/hw_logger -I$(src)/hw_logger
ccflags-y += -iquote$(src)/hw_logger/1.0 -I$(src)/hw_logger/1.0
ccflags-y += -iquote$(src)/hw_logger/2.0 -I$(src)/hw_logger/2.0
ccflags-y += -iquote$(src)/mvpu/common -I$(src)/mvpu/common
ccflags-y += -iquote$(src)/mvpu/platform/v2 -I$(src)/mvpu/platform/v2
ccflags-y += -iquote$(src)/mvpu/platform/v2/2.0 -I$(src)/mvpu/platform/v2/2.0
ccflags-y += -iquote$(src)/mvpu/platform/v2/2.5 -I$(src)/mvpu/platform/v2/2.5
ccflags-y += -iquote$(src)/mvpu/platform/v3 -I$(src)/mvpu/platform/v3
ccflags-y += -iquote$(src)/mvpu/platform/v3/3.0 -I$(src)/mvpu/platform/v3/3.0
ccflags-y += -iquote$(src)/aps -I$(src)/aps
ccflags-y += -iquote$(src)/hds -I$(src)/hds
ccflags-y += -iquote$(src)/hds/platform -I$(src)/hds/platform
ccflags-y += -iquote$(src)/hds/platform/1.0 -I$(src)/hds/platform/1.0
ccflags-y += -iquote$(src)/util -I$(src)/util
ccflags-y += -DMT6893_APUSYS_RV_PLAT_DATA
ccflags-y += -DMT6895_APUSYS_RV_PLAT_DATA
ccflags-y += -DMT6881_APUSYS_RV_PLAT_DATA
ccflags-y += -DMT6991_APUSYS_RV_PLAT_DATA
ccflags-y += -DMT6993_APUSYS_RV_PLAT_DATA
ccflags-y += -DLOGGER_V1_PLAT_DATA
ccflags-y += -DLOGGER_V2_PLAT_DATA
ccflags-y += -DMVPU_V20_PLAT_DATA
ccflags-y += -DMVPU_V25_PLAT_DATA
ccflags-y += -DMVPU_V30_PLAT_DATA
ccflags-y += -DMT6993_APU_MMU_PLAT_DATA
ccflags-y += -DMT6881_APU_MMU_PLAT_DATA
ccflags-y += -I$(DEVICE_MODULES_PATH)/include/linux/soc/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/staging/android/ion
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/tinysys_scmi/
ccflags-y += -I$(srctree)/drivers/rpmsg
