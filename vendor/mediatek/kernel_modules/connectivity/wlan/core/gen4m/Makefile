# SPDX-License-Identifier: BSD-2-Clause
KVERSION := $(shell uname -r)

# XAGA-PORT: Android.mk/BUILD.bazel 里由 build system 传 _MODULE_NAME/_CONNAC_VER；
# 用 build-extmodules.sh 直接 M= 编译时没有这些变量，给 xaga 的默认值。
_MODULE_NAME ?= wlan_drv_gen4m_6895
_CONNAC_VER ?= 2_0

CONN_ALPS_OUT_PATH := $(wildcard $(abspath $(O)/../vendor/mediatek/kernel_modules/connectivity/))
CONNECTIVITY_OUT_PATH := $(if $(CONN_ALPS_OUT_PATH), $(CONN_ALPS_OUT_PATH), $(CONN_EAP_OUT_PATH))

$(info Default out path=$(CONN_ALPS_OUT_PATH))
$(info Connectivity out path=$(CONNECTIVITY_OUT_PATH))

ifneq ($(CONNECTIVITY_OUT_PATH),)
	SEGMENT := SP
	KERNEL_DIR=$(KERNEL_SRC)
	MODULE_PWD=$(M)/../..
	include $(KERNEL_SRC)/$(DEVICE_MODULES_REL_DIR)/Makefile.include
ifneq ($(_CONNAC_VER), 1_0)
	EXTRA_SYMBOLS += $(wildcard $(abspath $(CONNECTIVITY_OUT_PATH)/conninfra/*Module.symvers))
	EXTRA_SYMBOLS += $(wildcard $(abspath $(CONNECTIVITY_OUT_PATH)/connfem/*Module.symvers))
	EXTRA_SYMBOLS += $(wildcard $(abspath $(CONNECTIVITY_OUT_PATH)/wlan/adaptor/wlan_page_pool/*Module.symvers))
ifeq ($(_EAP_IDC_CCCI_SUPPORT), y)
	EXTRA_SYMBOLS += $(OUT_DIR)/../vendor/mediatek/kernel_modules/wwan/tmi3/Module.symvers
endif
endif
ifeq ($(_CONNAC_VER), 1_0)
	EXTRA_SYMBOLS += $(wildcard $(abspath $(CONNECTIVITY_OUT_PATH)/common/*Module.symvers))
	EXTRA_SYMBOLS += $(wildcard $(abspath $(CONNECTIVITY_OUT_PATH)/wlan/adaptor/build/connac1x/*Module.symvers))
else
	EXTRA_SYMBOLS += $(wildcard $(abspath $(CONNECTIVITY_OUT_PATH)/wlan/adaptor/build/connac3x/*Module.symvers))
	EXTRA_SYMBOLS += $(wildcard $(abspath $(CONNECTIVITY_OUT_PATH)/wlan/adaptor/build/connac2x/*Module.symvers))
endif

else
	KERNEL_DIR=/lib/modules/$(shell uname -r)/build
	MODULE_PWD=$(PWD)
	EXTRA_SYMBOLS := $(wildcard $(MODULE_PWD)/../conninfra/*Module.symvers)
	EXTRA_SYMBOLS += $(wildcard $(MODULE_PWD)/../adaptor/wlan_page_pool/*Module.symvers)
	EXTRA_SYMBOLS += $(wildcard $(MODULE_PWD)/../connfem/*Module.symvers)
endif
MODULE_PWD=../vendor/mediatek/kernel_modules/connectivity/wlan/core/gen4m
$(info gen4m depends on following symbols:[${EXTRA_SYMBOLS}])
modules modules_install clean:
	$(MAKE) -C $(KERNEL_DIR) M=$(MODULE_PWD) $(KBUILD_OPTIONS) EXTRA_CFLAGS="$(EXTRA_CFLAGS)" KBUILD_EXTRA_SYMBOLS="$(EXTRA_SYMBOLS)" MODULE_NAME=$(_MODULE_NAME) SEGMENT=$(SEGMENT) $(@)
# XAGA-PORT: 外部模块直接以 M=<gen4m> 编译时 $(M) 与 $(MODULE_PWD) 是同一目录，
# 原厂无条件 cp 会报 "same file" 让整个 modules 目标失败（.ko 其实已经生成）。
	mkdir -p $(O)/$(M)
	if [ "$(abspath $(O)/$(MODULE_PWD))" != "$(abspath $(O)/$(M))" ]; then \
		cp -p -f $(O)/$(MODULE_PWD)/Module.symvers $(O)/$(M)/Module.symvers; \
		cp -p -f $(O)/$(MODULE_PWD)/*.ko $(O)/$(M); \
	fi
