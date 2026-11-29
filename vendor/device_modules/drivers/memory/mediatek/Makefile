# SPDX-License-Identifier: GPL-2.0
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/memory/mediatek/
# XAGA-PORT: EMI 组要 <soc/mediatek/emi.h>（dm 树 include/soc/mediatek/）与本地 emi_mpu.h
ccflags-y += -I$(DEVICE_MODULES_PATH)/include/soc/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/memory/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include

# XAGA-PORT: OSS 把 obj 规则删空了 → mtk_dramc_get_ddr_type 等符号无人提供。
# 依据本目录 BUILD.bazel（name="mtk_dramc", srcs=["dramc.c","dramc_bin.c"]）+ 5.10 基线恢复。
# 注意：源文件名是 dramc.c，模块名是 mtk_dramc（早期写成 dramc-y := dramc.o 会自引用死循环）。
obj-$(CONFIG_MTK_DRAMC) += mtk_dramc.o
mtk_dramc-objs := dramc.o dramc_bin.o

# XAGA-PORT: 同目录 EMI/MPU/SLC 组的 obj 规则也被删空（OSS drop），
# 按本目录 BUILD.bazel 的 define_mgk_ddk_ko 源清单重建（CONFIG_MTK_EMI=m / MTK_EMI_MPU_TEST=m）。
# 这些模块导出 emi_* / mtk_emicen_* / slbc 等符号，是 mmqos-common / mtk-mml 的依赖方。
obj-$(CONFIG_MTK_EMI) += emi.o
emi-y := emi-cen.o emi-isu.o emi-dbg.o

obj-$(CONFIG_MTK_EMI) += emi-mpu.o
emi-mpu-y := mtk-emi-mpu.o

obj-$(CONFIG_MTK_EMI) += emi-fake-eng.o
emi-fake-eng-y := mtk-emi-fake-eng.o

obj-$(CONFIG_MTK_EMI) += emi-fake-eng-v2.o
emi-fake-eng-v2-y := mtk-emi-fake-eng-v2.o

obj-$(CONFIG_MTK_EMI) += emi-slb.o
emi-slb-y := mtk-emi-slb.o

obj-$(CONFIG_MTK_EMI) += slc-parity.o

obj-$(CONFIG_MTK_EMI_MPU_TEST) += emi-mpu-test.o
emi-mpu-test-y := mtk-emi-mpu-test.o

# BUILD.bazel smpu target supplies the CCCI MD violation callbacks.
obj-$(CONFIG_MTK_EMI) += smpu.o

# XAGA-PORT: BUILD.bazel define_mgk_ddk_ko(name="emi-mpu-hook-v1",
# srcs=["emi_legacy/emi_legacy_v2/emi-mpu-hook-v1.c"], ko_deps=[":emi-mpu-v2"])。
# stock vendor_dlkm 有 emi-mpu-hook-v1.ko，OSS 的 Makefile 里没有它。
# This hook needs emi-mpu-v2's ISR registration API. The native MT6895
# emi-mpu implementation has no such API; do not attach a legacy-v2 hook to it.
obj-$(CONFIG_MTK_EMI_LEGACY) += emi-mpu-hook-v1.o
emi-mpu-hook-v1-y := emi_legacy/emi_legacy_v2/emi-mpu-hook-v1.o
