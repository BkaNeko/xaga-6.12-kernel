# SPDX-License-Identifier: GPL-2.0
# MT6895 firmware ABI from Xiaomi xaga-s-oss; Linux API adaptations stay here.
ccflags-y += -Werror -fdiagnostics-parseable-fixits -ferror-limit=0 -iquote$(src) -iquote$(src)/v2 -iquote$(src)/../../mtk-vcu -iquote$(src)/videobuf
ccflags-y += -I$(src) -I$(src)/v2 -I$(src)/../../mtk-vcu -I$(src)/videobuf
ccflags-y += -I$(DEVICE_MODULES_PATH)/include/linux/soc/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/include/soc/mediatek
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/slbc
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/rv
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/trusted_mem
ccflags-y += -I$(srctree)/arch/arm
obj-$(CONFIG_DEVICE_MODULES_VIDEO_MEDIATEK_VCODEC) += mtk-vcodec-common.o mtk-vcodec-dec-v2.o mtk-vcodec-enc-v2.o
mtk-vcodec-common-y := mtk_vcodec_intr.o mtk_vcodec_util.o
mtk-vcodec-dec-v2-y := mtk_vcodec_dec_drv.o vdec_drv_if.o mtk_vcodec_dec.o mtk_vcodec_dec_pm.o v2/mtk_vcodec_dec_pm_plat.o v2/vcodec_dvfs.o vdec/vdec_common_if.o vdec/vdec_vcu_if.o vdec/vdec_vcp_if.o
mtk-vcodec-enc-v2-y := mtk_vcodec_enc_drv.o venc_drv_if.o mtk_vcodec_enc.o mtk_vcodec_enc_pm.o v2/mtk_vcodec_enc_pm_plat.o v2/vcodec_dvfs.o venc/venc_common_if.o venc/venc_vcu_if.o venc/venc_vcp_if.o
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/cmdq/mailbox

# The DVFS helper reads the real provider's host-side feature array. Compile
# that one translation unit with its actual native layout, not a fabricated
# modern-sized table. IPC/status users keep the canonical modern headers.
ifeq ($(XAGA_VCP_HOST),native)
CFLAGS_v2/vcodec_dvfs.o += -iquote$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/native -iquote$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vcp/native/native-include
endif
