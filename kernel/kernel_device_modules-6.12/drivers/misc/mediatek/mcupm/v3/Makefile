# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 整段规则被 OSS 注释掉（只留注释）。按同目录 BUILD.bazel 的
# mcupm 目标恢复：mcupm_v3.ko 导出 get_mcupm_ipidev（mtk_peak_power_budget /
# mtk_lpm / cm_mgr 的依赖方），srcs = common/mcupm_{helper,timesync,sysfs}.o +
# mcupm_{driver,plt,ipi}.o。注意 OSS 注释里残留的 ../v2_1/*.o 属于 v2_1 变体，
# 与 v3 目录下的同名文件重复，不能用（会造成 duplicate symbol）。
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mcupm/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mcupm/include/v3

obj-$(CONFIG_MTK_TINYSYS_MCUPM_SUPPORT) += mcupm_v3.o
mcupm_v3-y := common/mcupm_helper.o common/mcupm_timesync.o \
	common/mcupm_sysfs.o mcupm_driver.o mcupm_plt.o mcupm_ipi.o
