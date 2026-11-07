# SPDX-License-Identifier: GPL-2.0
# UFSHCD makefile
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/blocktag/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/power_throttling/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/ufs/vendor
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/ufs/
ccflags-y += -I$(srctree)/drivers/ufs/core/

ccflags-y += -I$(srctree)/drivers/devfreq/
ccflags-y += -I$(srctree)/kernel/

# XAGA-PORT: 厂商 UFS 驱动（baseline 同一份实现：ufs-mediatek.c + btag/rpmb/mimic/sysfs）。
# OSS 把规则注释掉了，导致内核树 mainline 版被误用 —— mainline 版不处理"LK 已初始化 UFS"的
# 交接流程，probe 静默失败 → 没有 scsi host → init 等不到分区。
# 依据本目录 BUILD.bazel（name="ufs-mediatek-mod"）。
obj-$(CONFIG_DEVICE_MODULES_SCSI_UFS_MEDIATEK) += ufs-mediatek-mod.o
ufs-mediatek-mod-y := ufs-mediatek.o ufs-mediatek-sysfs.o ufs-mediatek-mimic.o ufs-mediatek-mbrain.o
ufs-mediatek-mod-$(CONFIG_MTK_BLOCK_IO_TRACER) += ufs-mediatek-btag.o
ufs-mediatek-mod-$(CONFIG_MTK_RPMB) += ufs-mediatek-rpmb.o ufs-mediatek-ise-dummy.o
# XAGA-PORT: ufs-mediatek-dbg 直接编进主模块（避免跨模块符号依赖）
ufs-mediatek-mod-y += ufs-mediatek-dbg.o
