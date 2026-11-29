#
# Copyright (C) 2019 MediaTek Inc.
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License version 2 as
# published by the Free Software Foundation.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details.
#
# XAGA-PORT: OSS 把 ccflags/obj 全注释掉了。依据本目录 BUILD.bazel 的
# define_mgk_ddk_ko(name="mtk_irtx_pwm", srcs=["xiaomi_irtx_pwm.c"],
#   includes=[.../include, .../pwm/pwm_v2/include], copts=["-Wall","-Werror", ...],
#   local_defines=["MTK_IRTX_PWM_TEST_ENABLED=0"])
# 恢复。注意模块名是 mtk_irtx_pwm，源文件名却是 xiaomi_irtx_pwm.c。
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/pwm/pwm_v2/include/
ccflags-y += -Wall
ccflags-y += -Werror
ccflags-y += -DMTK_IRTX_PWM_TEST_ENABLED=0

obj-$(CONFIG_MTK_IRTX_PWM_SUPPORT) += mtk_irtx_pwm.o
mtk_irtx_pwm-y := xiaomi_irtx_pwm.o

