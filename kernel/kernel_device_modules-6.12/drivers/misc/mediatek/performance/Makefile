MTK_PM_BUILD_FOLDER=$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance

subdir-ccflags-y += \
	-I$(MTK_PM_BUILD_FOLDER)/perf_ioctl/ \
	-I$(MTK_PM_BUILD_FOLDER)/include/\
	-I$(MTK_PM_BUILD_FOLDER)/powerhal_cpu_ctrl/\
	-I$(MTK_PM_BUILD_FOLDER)/pelt_hint/include/

# mtk_game
# obj-$(CONFIG_MTK_GAME) += game/

#Generic subdir build
# obj-$(CONFIG_MTK_FPSGO_V8) += fpsgo_v8/
# XAGA-PORT: fpsgo_v3 —— OSS 注释掉。fpsgo_v3 是 MTK 帧率/QoS 调度核心，
# 依赖 perf_ioctl / powerhal_cpu_ctrl / pelt_hint / sched / cache-auditor /
# ged / mediatek_v2（见同目录 BUILD.bazel 的 ko_deps）。
obj-$(CONFIG_MTK_FPSGO_V3) += fpsgo_v3/
obj-$(CONFIG_MTK_FRS) += frs/
obj-$(CONFIG_MTK_SBE) += sbe/

# XAGA-PORT: 以下四个子目录在 OSS 里连 Makefile 都没有（规则只存在于
# ../BUILD.bazel），已按 bazel 目标补建：perf_ioctl/(5 个 ko)、
# powerhal_cpu_ctrl/、touch_boost/、pelt_hint/。
obj-$(CONFIG_MTK_PERFORMANCE_MODULE) += perf_ioctl/
obj-$(CONFIG_MTK_PERFORMANCE_MODULE) += powerhal_cpu_ctrl/
obj-$(CONFIG_MTK_PERFORMANCE_MODULE) += touch_boost/
obj-$(CONFIG_MTK_PELT_HINT) += pelt_hint/
