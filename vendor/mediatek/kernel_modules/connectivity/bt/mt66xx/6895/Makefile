# XAGA-PORT: OSS drop 只有 Kbuild，没有 Makefile；build-extmodules 直接 M= 编译时
# 拿不到 conninfra/connfem 的符号表（Kbuild 自己也不会加）。补一个转发层。
include $(wildcard $(KERNEL_SRC)/$(DEVICE_MODULES_REL_DIR)/Makefile.include)

EXTRA_SYMBOLS += $(wildcard $(OUT_DIR)/../vendor/mediatek/kernel_modules/connectivity/conninfra/*Module.symvers)
EXTRA_SYMBOLS += $(wildcard $(OUT_DIR)/../vendor/mediatek/kernel_modules/connectivity/connfem/*Module.symvers)

modules modules_install clean:
	$(MAKE) -C $(KERNEL_SRC) M=$(M) $(KBUILD_OPTIONS) KBUILD_EXTRA_SYMBOLS="$(EXTRA_SYMBOLS)" $(@)
