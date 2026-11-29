# SPDX-License-Identifier: GPL-2.0
#
# Makefile for the touchscreen drivers.
#
TOUCH_LISTS := $(subst ",,$(CONFIG_TOUCHSCREEN_MTK_TOUCH))
obj-y += $(foreach TOUCH,$(TOUCH_LISTS),$(TOUCH)/)

ifneq ($(wildcard $(src)/k6985v1_64_alpha),)
obj-$(CONFIG_TOUCHSCREEN_MT6985_ALPHA_SUPPORT) += k6985v1_64_alpha/
endif

#obj-$(CONFIG_TOUCHSCREEN_ILITEK_TOUCH) += ILITEK/
obj-$(CONFIG_TOUCHSCREEN_SYNAPTICS_DSX_CORE_96789) += synaptics_dsx_96789/
obj-$(CONFIG_TOUCHSCREEN_SYNAPTICS_DSX_CORE_96851) += synaptics_dsx_96851/


# XAGA-PORT: Xiaomi touch extensions module.
obj-$(CONFIG_XIAOMI_TOUCH) += xiaomi_touch/

# XAGA-PORT: Goodix GT9886 (i2c) / GT9896S (spi) touch drivers, ported from
# the xaga 6.12 reference tree. xaga itself uses Novatek NT36672C/E, so both
# default to off; enable only for a unit that actually has a Goodix panel.
# Gate them through CONFIG_TOUCHSCREEN_MTK_TOUCH (the string list the parent
# Kconfig never defines but merge_config sets verbatim); add GT9886 or
# GT9896S to that list to build them.
ifneq ($(filter GT9886,$(TOUCH_LISTS)),)
obj-y += GT9886/
endif
ifneq ($(filter GT9896S,$(TOUCH_LISTS)),)
obj-y += GT9896S/
endif
