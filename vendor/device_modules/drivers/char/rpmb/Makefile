ifneq ($(findstring $(CONFIG_TRUSTONIC_TEE_SUPPORT), y m),)
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/char/rpmb/drrpmb_gp/public
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/tee/gud/$(CONFIG_TRUSTONIC_TEE_VERSION)/MobiCoreDriver/public/
endif
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/ufs
ccflags-y += -I$(srctree)/drivers/ufs
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/ufs/vendor

ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/mmc/host
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/mmc/core
ccflags-y += -I$(srctree)/drivers/mmc/host
ccflags-y += -I$(srctree)/drivers/mmc/core
# XAGA-PORT: rpmb-mtk.c 用 #include "core/mmc_ops.h" / "core/queue.h"，
# 按 BUILD.bazel copts 补 -I$(srctree)/drivers/mmc。
ccflags-y += -I$(srctree)/drivers/mmc

obj-$(CONFIG_RPMB_SIM) += rpmb_sim.o

ccflags-y += -D__CHECK_ENDIAN

# XAGA-PORT: rpmb -- 依据 BUILD.bazel：name="rpmb" srcs=[core.c]（导出 rpmb_mtk_dev_register）、
# name="rpmb-mtk" srcs=[rpmb-mtk.c]。厂商 UFS 驱动依赖前者。
obj-$(CONFIG_MTK_RPMB)    += rpmb.o
rpmb-y := core.o
# XAGA-PORT: rpmb-mtk。原 vendor 源码把 mtk_mmc_host[] 的声明放在
# CONFIG_DEVICE_MODULES_MMC_MTK_PRO 里，但 TEE DCI 监听线程无条件引用它；
# xaga 无 eMMC，MMC_MTK_PRO 是关的，因此改 .c：无 MMC 时该指针取 NULL，
# 调用点本身已有 (mmc && mmc->card) 判断，会跳过 eMMC DCI 路径。
obj-$(CONFIG_MTK_RPMB_TRUSTONIC) += rpmb-mtk.o
