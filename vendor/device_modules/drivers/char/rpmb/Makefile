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

obj-$(CONFIG_RPMB_SIM) += rpmb_sim.o

ccflags-y += -D__CHECK_ENDIAN

# XAGA-PORT: rpmb -- 依据 BUILD.bazel：name="rpmb" srcs=[core.c]（导出 rpmb_mtk_dev_register）、
# name="rpmb-mtk" srcs=[rpmb-mtk.c]。厂商 UFS 驱动依赖前者。
obj-$(CONFIG_MTK_RPMB)    += rpmb.o
rpmb-y := core.o
# XAGA-PORT: rpmb-mtk 依赖 mtk_mmc_host（xaga 无 SD/eMMC 主机驱动），不编
