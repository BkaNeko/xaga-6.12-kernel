# SPDX-License-Identifier: GPL-2.0
#
# Makefile for the WatchDog device drivers.
#

# Keep classic Kbuild aligned with this directory's BUILD.bazel.
obj-$(CONFIG_DEVICE_MODULES_MEDIATEK_WATCHDOG) += mtk_wdt.o
obj-$(CONFIG_MEDIATEK_HYPER_WATCHDOG) += mtk_wdt_hyper.o
obj-$(CONFIG_MEDIATEK_HYPER_WATCHDOG_SOS_KICK) += sos_kick.o
obj-$(CONFIG_MEDIATEK_HYPER_WATCHDOG_UOS_KICK) += uos_kick.o
CFLAGS_mtk_wdt.o += -DMTK_WDT_TEST_ENABLED=0
