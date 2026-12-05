# XAGA-PORT: enable-more-vendor-modules -- 以下目录在成品 ramdisk 里有对应模块，
# 但 OSS 的 Makefile 完全没写规则（adsp/audio_ipi/btif/cache-auditor/ccmni/
# ccci_util/vmm_regulator），或把规则注释掉了（vdec_fmt/widevine_drm）。
obj-$(CONFIG_MTK_ADSP_V2) += adsp/
obj-$(CONFIG_MTK_AUDIO_IPI) += audio_ipi/
obj-$(CONFIG_MTK_BTIF) += btif/
obj-$(CONFIG_MTK_CPUQOS_V3) += cache-auditor/
obj-$(CONFIG_MTK_NET_CCMNI) += ccmni/
obj-$(CONFIG_MTK_ECCCI_DRIVER) += ccci_util/
obj-$(CONFIG_MTK_USB_CONFIGFS_RNDIS) += usb/
obj-$(CONFIG_MTK_NET_RPS) += rps/
obj-$(CONFIG_MTK_CONN_SCP) += conn_scp/
# XAGA-PORT: enable-vendor-modules -- 放开 trusted_mem/geniezone/jpeg/flashlight/mddp：
#   trusted_mem 导出 mali_kbase 需要的 trusted_mem_ffa_query_pa；geniezone 供
#   mtk_sec_heap/gz_tz_system；其余三个在成品 ramdisk 中存在但 OSS 注释掉了。
# SPDX-License-Identifier: GPL-2.0
export MTK_PLATFORM := $(subst ",,$(CONFIG_MTK_PLATFORM))
# XAGA-PORT: slbc —— OSS 注释掉。slbc.ko 导出 slbc_request/slbc_release，
# mediatek-drm 与 mtk-mml 依赖它（CONFIG_MTK_SLBC=m）。规则按 BUILD.bazel 恢复。
obj-$(CONFIG_MTK_SLBC) += slbc/
# XAGA-PORT: tinysys-scmi —— OSS 没给目录规则（BUILD.bazel 有 name="tinysys-scmi"）。
# tinysys-scmi.ko 导出 get_scmi_tinysys_info 等，mediatek-drm / sspm / adsp 依赖它。
obj-$(CONFIG_MTK_TINYSYS_SCMI) += tinysys_scmi/
# XAGA-PORT: blocktag —— OSS 没给目录规则。blocktag.ko 导出 mtk_btag_ufs_*，
# ufs-mediatek-mod.ko 依赖它（CONFIG_MTK_BLOCK_IO_TRACER=m）。
obj-$(CONFIG_MTK_BLOCK_IO_TRACER) += blocktag/
obj-$(CONFIG_MTK_CM_MGR) += cm_mgr/
obj-$(CONFIG_MTK_CM_MGR_LEGACY_V0) += cm_mgr_legacy_v0/
# XAGA-PORT: cm_mgr_legacy_v1 —— OSS 注释掉。xaga(MT6895) 用的是 legacy_v1 这一代
# cm_mgr（见 kernel/kleaf/mgk_64.bzl entry_level_legacy 段：pop 掉 cm_mgr 的
# mtk_cm_mgr/mtk_cm_ipi，换成 cm_mgr_legacy_v1 的 mtk_cm_mgr / mtk_cm_ipi /
# mtk_cm_mgr_mt6895）。两代互斥，只开一边。
obj-$(CONFIG_MTK_CM_MGR_LEGACY_V1) += cm_mgr_legacy_v1/
# XAGA-PORT: pmsr —— OSS 没给目录规则（Kconfig 有 CONFIG_MTK_PMSR，pmsr/Kconfig 已被
# 本文件上方的 Kconfig source 收录，但 Makefile 里没有任何 obj 规则引用它）。
obj-$(CONFIG_MTK_PMSR) += pmsr/
obj-$(CONFIG_MTK_QOS_FRAMEWORK) += qos/
obj-$(CONFIG_NFC_CHIP_SUPPORT) += nfc/
obj-$(CONFIG_MTK_ECCCI_DRIVER) +=  eccci/
obj-$(CONFIG_MTK_MEMORY_BLOCK) += memblock/
obj-$(CONFIG_MTK_TINYSYS_SSPM_SUPPORT) += sspm/
obj-$(CONFIG_MTK_TINYSYS_MCUPM_SUPPORT) += mcupm/
obj-$(CONFIG_MTK_ET) += et/
obj-$(CONFIG_MMPROFILE) += mmp/
obj-$(CONFIG_MMEVENT) += mme/
obj-$(CONFIG_MTK_APUSYS_SUPPORT) += apusys/
obj-$(CONFIG_MTK_TRUSTED_MEMORY_SUBSYSTEM) += trusted_mem/
obj-$(CONFIG_MTK_ENABLE_GENIEZONE) += geniezone/
obj-$(CONFIG_ISE_TRUSTY) += ise_trusty/
obj-$(CONFIG_MTK_ISE_LPM_SUPPORT) += ise_lpm/
obj-$(CONFIG_MTK_SECURITY_SW_SUPPORT) += masp/
obj-$(CONFIG_MTK_USB_TYPEC) += typec/
obj-$(CONFIG_MTK_CAMERA_ISP_SUPPORT) += cameraisp/
obj-$(CONFIG_MTK_CAMERA_MEM_SUPPORT) += camera_mem/
obj-$(CONFIG_MTK_CAM_TIMESYNC) += cam_timesync/
obj-$(CONFIG_MTK_CMDQ_MBOX_EXT) += cmdq/
obj-$(CONFIG_MTK_MDP) += mdp/
obj-$(CONFIG_MTK_JPEG) += jpeg/
obj-$(CONFIG_MTK_VDEC_FMT) += vdec_fmt/
#obj-$(CONFIG_MTK_VIDEOGO) += videogo/
# XAGA-PORT: dvfsrc helper —— OSS 注释掉。mtk-dvfsrc-helper.ko 导出
# dvfsrc_query_info/dvfsrc_get_opp_info 等，是 mminfra / gpufreq / mmqos /
# thermal 的符号提供者（CONFIG_MTK_DVFSRC_HELPER=m）。
obj-$(CONFIG_MTK_DVFSRC_HELPER) += dvfsrc/
obj-$(CONFIG_MTK_V4L2_LENS) += lens/
obj-$(CONFIG_MTK_LENS)      += lens/
obj-$(CONFIG_MTK_FLASHLIGHT) += flashlight/
#obj-$(CONFIG_MTK_V4L2_FLASHLIGHT) += flashlight/v4l2/
obj-$(CONFIG_MMSTAT_TRACER) += mmstat/
obj-$(CONFIG_MTK_SSC_MODULE) += ssc/
obj-$(CONFIG_MTK_SWPM_MODULE) += swpm/
obj-$(CONFIG_MTK_SWPM_MODULE_LEGACY) += swpm_legacy/
obj-$(CONFIG_MTK_IMGSENSOR_ISP3_Z) += imgsensor/src/
obj-$(CONFIG_MTK_IMGSENSOR_ISP3_M) += imgsensor/src/
obj-$(CONFIG_MTK_IMGSENSOR_ISP4_T) += imgsensor/src/
obj-$(CONFIG_MTK_IMGSENSOR_ISP4_C) += imgsensor/src/
obj-$(CONFIG_MTK_IMGSENSOR) += imgsensor/src/
obj-$(CONFIG_MTK_IMGSENSOR_ISP6S_MON) += imgsensor/src/
obj-$(CONFIG_MTK_IMGSENSOR_ISP6S_MOU) += imgsensor/src/
obj-$(CONFIG_MTK_IMGSENSOR_ISP6S_LAG) += imgsensor/src/
obj-$(CONFIG_MTK_CAM_CAL_ISP3_Z) += cam_cal/
obj-$(CONFIG_MTK_CAM_CAL_ISP3_M) += cam_cal/
obj-$(CONFIG_MTK_CAM_CAL_ISP4_T) += cam_cal/
obj-$(CONFIG_MTK_CAM_CAL_ISP4_C) += cam_cal/
obj-$(CONFIG_MTK_CAM_CAL) += cam_cal/
obj-$(CONFIG_MTK_CAM_CAL_ISP6S_MON) += cam_cal/
obj-$(CONFIG_MTK_CAM_CAL_ISP6S_MOU) += cam_cal/
obj-$(CONFIG_MTK_CAM_CAL_ISP6S_LAG) += cam_cal/
#obj-$(CONFIG_MTK_CONN_MD) += conn_md/
obj-$(CONFIG_MTK_AEE_FEATURE) += aee/
# XAGA-PORT: connadp（connectivity build-in adapter）——提供 conninfra/bt/wlan 需要的
# connectivity_export_*/conn_pwr_* / wmt_export_platform_bridge_* 符号。
# OSS drop 里这个目录没有 obj 规则，导致 conninfra 链接时全部 undefined。
obj-$(CONFIG_MTK_COMBO) += connectivity/
#obj-$(CONFIG_MTK_CLKBUF_CTRL) += clkbuf/
#obj-$(CONFIG_MTK_SRCLKEN_RC) += srclken_rc/
obj-$(CONFIG_MTK_HWCCF) += hwccf/
obj-$(CONFIG_MTK_POWER_THROTTLING_COMMON) += power_throttling/
obj-$(CONFIG_MTK_PMIC_PROTECT) += pmic_protect/
obj-$(CONFIG_MTK_PMIC_TIA) += pmic_tia/
obj-$(CONFIG_MTK_MDPM) += mdpm/
obj-$(CONFIG_MTK_MDPM_LEGACY) += mdpm_v1/
obj-$(CONFIG_MTK_PWM)	    += pwm/
obj-$(CONFIG_MTK_IRTX_PWM_SUPPORT) += irtx/
obj-$(CONFIG_MTK_PBM) += pbm/
# obj-$(CONFIG_MTK_CG_PEAK_POWER_THROTTLING) += cg_ppt/
obj-$(CONFIG_MTK_CCU) += ccu/src/
obj-$(CONFIG_MEDIATEK_CPU_DVFS) += cpufreq_v2/
obj-$(CONFIG_MTK_UNIFIED_POWER) += upower/
obj-$(CONFIG_MTK_PTPOD_GPU) += eemgpu/
obj-$(CONFIG_MTK_PTPOD_LEGACY) += eem_v2/
obj-$(CONFIG_MTK_MKP) += mkp/
obj-$(CONFIG_MTK_STATIC_POWER) += leakage_table/
obj-$(CONFIG_MTK_STATIC_POWER_LEGACY) += leakage_table_v2/
obj-$(CONFIG_MTK_VOW_SUPPORT) += vow/
obj-$(CONFIG_MTK_PERFORMANCE_MODULE) += performance/
# obj-$(CONFIG_MTK_PERF_COMMON) += perf_common/
# obj-$(CONFIG_MTK_AUDIODSP_SUPPORT) += adsp/
# obj-$(CONFIG_MTK_AUDIO_IPI) += audio_ipi/
obj-$(CONFIG_MTK_HANG_DETECT) += monitor_hang/
obj-$(CONFIG_MTK_SCHEDULER) += sched/
obj-$(CONFIG_MTK_CROSS_SCHEDULER) += cross_sched/
obj-$(CONFIG_MTK_AMMS) += memory-amms/
obj-$(CONFIG_MTK_SDA) += sda/
obj-$(CONFIG_MTK_MDDP_SUPPORT) += mddp/
obj-$(CONFIG_MTK_TINYSYS_SCP_SUPPORT) += scp/
obj-$(CONFIG_MTK_SENSOR_SUPPORT) += sensor/
obj-$(CONFIG_MTK_DRAM_LOG_STORE) += log_store/
obj-$(CONFIG_MTK_PRINTK) += mtprintk/
# obj-$(CONFIG_MTK_TASK_TURBO) += task_turbo/
obj-$(CONFIG_INTERCONNECT_MTK_EXTENSION) += mtk-interconnect/
obj-$(CONFIG_MTK_MMDVFS) += mmdvfs/
obj-$(CONFIG_MTK_MMDEBUG) += mmdebug/
obj-$(CONFIG_MTK_VMM_SPM) += vmm_spm/
obj-$(CONFIG_MTK_VMM_NOTIFIER) += vmm/
obj-$(CONFIG_MTK_MMINFRA) += mminfra/
obj-$(CONFIG_MTK_HW_SEMAPHORE) += hw_sem/
obj-$(CONFIG_DEVICE_MODULES_MTK_SMI) += smi/
# XAGA-PORT: mmqos / mm_monitor —— OSS 把这两行注释掉了。
# mmqos_wrapper 提供 mtk_icc_* 包装层；mtk-mm-monitor-controller 提供
# mtk_mmmc_*（mmqos-common 与 smi 的依赖方）。两者在 BUILD.bazel 里都是
# 独立 ko 目标，且本配置 CONFIG_INTERCONNECT_MTK_MMQOS_COMMON=m /
# CONFIG_MTK_MM_MONITOR=m 已开 → 恢复挂载（目录自身 Makefile 也已补建）。
obj-$(CONFIG_INTERCONNECT_MTK_MMQOS_COMMON) += mmqos/
obj-$(CONFIG_MTK_MM_MONITOR) += mm_monitor/
# XAGA-PORT: iommu —— OSS 漏挂（目录内 Makefile 也被删空，已补建）。
# mtk-iommu-util / iommu_debug 是 smi、mmqos、mediatek-drm 共用的符号提供者。
obj-$(CONFIG_MTK_IOMMU_MISC) += iommu/
# XAGA-PORT: extcon —— OSS 漏挂（目录内 Makefile 已被删空，已补建）。
# extcon-mtk-usb.ko 是 mtu3（USB2/OTG 角色切换）与 typec/tcpc 的依赖方。
obj-$(CONFIG_EXTCON_MTK_USB) += extcon/
obj-$(CONFIG_MTK_GATE_IC) += gate_ic/
obj-$(CONFIG_MTK_WIDEVINE_DRM) += widevine_drm/
obj-$(CONFIG_MTK_PGBOOST) += pgboost/
obj-$(CONFIG_MTK_ZRAM) += mtk_zram/
obj-$(CONFIG_MTK_MBRAINK)      += mbraink/
#obj-$(CONFIG_MTK_I3C_I2C_WRAP) += i3c_i2c_wrap/
#obj-$(CONFIG_MTK_IPS_HELPER) += ips/
obj-$(CONFIG_MEDIATEK_MCDI) += mcdi/
obj-$(CONFIG_MTK_CPUHOTPLUG) += cpuhotplug/
obj-$(CONFIG_MTK_HPS_V3) += hps_v3/
obj-$(CONFIG_MEDIATEK_CPUIDLE) += cpuidle/
obj-$(CONFIG_MTK_SPM) += spm/
obj-$(CONFIG_MTK_SPM_V0) += spm/
obj-$(CONFIG_MTK_POWER_GS_LEGACY) += power_gs_v1/
obj-$(CONFIG_MTK_VIDEOCODEC_DRIVER) += videocodec/
obj-$(CONFIG_MTK_LEGACY_THERMAL) += thermal/
obj-$(CONFIG_MTK_PPM_V3) += ppm_v3/
obj-$(CONFIG_MTK_MT6382_BDG) += spi_slave_drv/
obj-$(CONFIG_MTK_SPM_CAREVENT) += carevent/
obj-$(CONFIG_ARM) += arm_div/
obj-$(CONFIG_MTK_KCOMPRESSD) += kcompressd/
obj-$(CONFIG_ROOTFS_CHECK) += rootfs_check/
obj-$(CONFIG_MTK_SPM_VHOST_DMABUF_PHYS) += vhost_dmabuf_phys/
obj-$(CONFIG_MI_CAMLOG) += cam_log/

subdir-ccflags-y += -D__XIAOMI_CAMERA__
# XAGA-PORT: vcp 入口（OSS 漏挂，vcp_status.ko 提供 vcp_A_register_notify_ex）
obj-$(CONFIG_MTK_TINYSYS_VCP_SUPPORT) += vcp/

# XAGA-PORT: subpmic-extdev -- extdev_io_class 供 rt5133-regulator 使用
obj-$(CONFIG_MTK_SUBPMIC_MISC) += subpmic/

# XAGA-PORT: mtprof-bootprof -- bootprof_log_boot 供 isee/TEE 使用
obj-$(CONFIG_MTPROF) += mtprof/

# XAGA-PORT: MTK VMM regulator.
obj-y += vmm_regulator/
