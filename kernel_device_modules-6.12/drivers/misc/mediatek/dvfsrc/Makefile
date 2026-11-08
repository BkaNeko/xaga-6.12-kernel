ifeq ($(CONFIG_MTK_GCOV_KERNEL),y)
GCOV_PROFILE := y
endif

# XAGA-PORT: 补 mmdvfs 头路径 —— dvfsrc-helper.c 用 <mtk-mmdvfs-debug.h>
# （mtk_mmdvfs_debug_create / mmdvfs_debug_level 声明），OSS 的 -I 列表里漏了。
ccflags-y += \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm/ \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mmdvfs/ \
	-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat/ \

ifneq ($(strip $(CONFIG_MTK_TINYSYS_SSPM_V0)),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm/v0/
else ifneq ($(strip $(CONFIG_MTK_TINYSYS_SSPM_V1)),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm/v1/
else ifneq ($(strip $(CONFIG_MTK_TINYSYS_SSPM_V2)),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm/v2/
else
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm/v3/
endif

# XAGA-PORT: dvfsrc-helper —— OSS 把整段规则注释掉了（连 OBJS 列表一起）。
# 按同目录 BUILD.bazel 的 mtk-dvfsrc-helper 目标恢复：
#   srcs 固定 = dvfsrc-helper.c + dvfsrc-debug-v3.c + dvfsrc-sysfs.c + dvfsrc-debug-v2.c
#   conditional_srcs: MTK_DVFSRC_MET → dvfsrc-met.c
#                     MTK_DVFSRC_MET_MT6873 → dvfsrc-met-v6873.c + dvfsrc-met-v6983.c
# 注意 Kbuild 只认 -objs（-y 亦可），OS 原文用 -objs；MT6895 走 MT6873 MET 这一支。
obj-$(CONFIG_MTK_DVFSRC_HELPER) += mtk-dvfsrc-helper.o
mtk-dvfsrc-helper-objs += dvfsrc-helper.o dvfsrc-debug-v3.o dvfsrc-sysfs.o dvfsrc-debug-v2.o
# XAGA-PORT: dvfsrc-helper.c 调 mtk_dvfsrc_vsmr_init/exit（VSMEM 相关），
# 实现就在同目录 dvfsrc-vsmr.c；BUILD.bazel 的 srcs 里没有它，必须补上，
# 否则 .ko 带 2 个未定义符号 → insmod 失败 → init kill。
mtk-dvfsrc-helper-objs += dvfsrc-vsmr.o
mtk-dvfsrc-helper-$(CONFIG_MTK_DVFSRC_MET) += dvfsrc-met.o
mtk-dvfsrc-helper-$(CONFIG_MTK_DVFSRC_MET_MT6873) += dvfsrc-met-v6873.o dvfsrc-met-v6983.o
mtk-dvfsrc-helper-$(CONFIG_MTK_DVFSRC_MB) += dvfsrc-mb.o
mtk-dvfsrc-helper-$(CONFIG_MTK_DVFSRC_DEBUGFS) += dvfsrc-debugfs.o

#obj-$(CONFIG_MTK_DVFSRC_MET_MT6768) += dvfsrc-opp-mt6768.o
#obj-$(CONFIG_MTK_DVFSRC_MET_MT6765) += dvfsrc-opp-mt6765.o
#obj-$(CONFIG_MTK_DVFSRC_MET_MT6761) += dvfsrc-opp-mt6761.o
#obj-$(CONFIG_MTK_PLAT_POWER_6781) += dvfsrc-opp-mt6781.o
