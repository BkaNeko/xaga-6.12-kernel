#
# Copyright (C) 2015 MediaTek Inc.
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
#PWM_BUILD_FOLDER=$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/pwm

#ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
#ifneq ($(filter y m,$(CONFIG_MTK_PWM)),)
#ccflags-y += -I$(PWM_BUILD_FOLDER)/pwm_v2/include/
#mtk pwm_v2 source files
#include $(PWM_BUILD_FOLDER)/pwm_v2/Makefile
#endif # !CONFIG_MTK_PWM

#MTK_PWM_V2 = $(mtk_pwm_v2_objs:%.o=pwm_v2/%.o)

#mtk pwm common source files
#PWM_MODULE += mtk_pwm.o

#Generic build
#ifneq ($(filter y m,$(CONFIG_MTK_PWM)),)
#PWM_SRC = $(PWM_MODULE) $(MTK_PWM_V2)
#obj-$(CONFIG_MTK_PWM)	= mtk-pwm.o
#endif #!CONFIG_MTK_PWM

#mtk-pwm-objs += $(PWM_SRC)

# XAGA-PORT: restore the PWM controller module (OSS commented every line out).
# Module name "mtk-pwm" matches the stock vendor_dlkm; the source is the
# non-v2 controller plus its HAL.
obj-$(CONFIG_MTK_PWM) += mtk-pwm.o
mtk-pwm-y := mtk_pwm.o pwm_v2/mtk_pwm_hal.o
ccflags-y += -I$(src) -I$(src)/pwm_v2
