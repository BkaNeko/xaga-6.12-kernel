# SPDX-License-Identifier: GPL-2.0

# scp vow include path
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/common
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/sound/soc/mediatek/vow

# XAGA-PORT: $OUT/vendor-inc 是 scripts/make-vendor-incdir.py 生成的扁平头文件目录，
# 它把 vow.h / vow_scp.h 指到了旧版 drivers/misc/mediatek/vow/ver01/，而且
# -I$(OUT)/vendor-inc 在 KCFLAGS 里排在 ccflags-y 之前，会盖掉 ver02。
# CONFIG_MTK_VOW_DSP_VERSION="ver02"（BUILD.bazel 的 ko_deps 也是 ver02:mtk-vow），
# 但 mtk-scp-vow.c 直接 #include "vow.h" 拿到的是 ver01 的，于是
# vow_ipi_send()/IPI_SCP_SEND_PASS 全部缺失。用 -iquote 抢先于 -I 解决：
# 引号包含的查找顺序是「源文件目录 → -iquote → -I」。
subdir-ccflags-y += -iquote $(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vow/ver02

ifneq ($(CONFIG_MTK_TINYSYS_SCP_SUPPORT),)
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/scp/include
endif
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/vow/ver02

# XAGA-PORT: OSS 把 obj 规则注释掉了。依据本目录 BUILD.bazel 的
# define_mgk_ddk_ko(name="mtk-scp-vow", srcs=["mtk-scp-vow.c", "mtk-scp-vow.h"])
# 恢复；单源文件即 mtk-scp-vow.ko。
obj-$(CONFIG_MTK_VOW_SUPPORT) += mtk-scp-vow.o
