ifneq (, $(filter $(strip $(CONFIG_MTK_PLAT_POWER_6893)),m y))
    obj-y += v1/
endif

# XAGA-PORT: MT6895 的 MCUPM 在 v3（OSS 只挂了 MT6893 的 v1 分支，
# 且用 CONFIG_MTK_PLAT_POWER_6893 门控）。mt6895 走 mtk-mcupm-v3.ko，
# 它提供 mcupm_* 与 SCMI 通道，是 mtk_lpm/cm_mgr/thermal 的依赖方。
obj-$(CONFIG_MTK_TINYSYS_MCUPM_SUPPORT) += v3/
