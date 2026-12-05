# SPDX-License-Identifier: GPL-2.0

obj-$(CONFIG_TRUSTONIC_TEE_SUPPORT) += gud/
obj-$(CONFIG_MICROTRUST_TEE_SUPPORT) += teei/
# XAGA-PORT: teeperf.ko 在成品 vendor_dlkm 中存在（TEE 性能提升驱动），
# 但 OSS 的 drivers/tee/Makefile 完全没有引用 teeperf/。Kconfig 已 source。
obj-$(CONFIG_TEE_PERF_SUPPORT) += teeperf/
