# Copyright (c) 2023-2025, MICROTRUST Incorporated
# All Rights Reserved.
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# version 2 as published by the Free Software Foundation.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details.

ifneq ($(CONFIG_MICROTRUST_TEE_SUPPORT),)
$(info "CONFIG_MICROTRUST_TEE_VERSION=$(CONFIG_MICROTRUST_TEE_VERSION)")
# XAGA-PORT: OSS drop 把版本子目录接线注释掉了，导致 CONFIG_MICROTRUST_TEE_SUPPORT=m
# 时 drivers/tee/teei/ 无任何 obj 规则、isee.ko 从未编出。成品 vendor_boot 里有
# isee.ko（TEEI 520 版），MICROTRUST_TEE_VERSION="520" 指向 520/，恢复该行。
obj-$(CONFIG_MICROTRUST_TEE_SUPPORT) += $(subst ",,$(CONFIG_MICROTRUST_TEE_VERSION))/
endif
