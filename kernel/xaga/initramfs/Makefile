# Build the XAGA 6.12 bring-up initramfs:
#   - compile init.c to root/init
#   - copy every built .ko from the module pool into root/lib/modules
#   - pack root/ into ./initramfs.cpio.lz4 (LZ4 legacy frame, same as mainline)
#
# Usage:
#   make -C initramfs
#   make -C initramfs KO_DIR=/path/to/ko/dir
#   make -C initramfs XAGA_DEFAULT_ADB=0      # restore mainline key-gated adb
#   make -C initramfs clean

CROSS ?= aarch64-linux-gnu-
CC := $(CROSS)gcc
CPIO ?= cpio
LZ4 ?= lz4

BOOT_PARTITION ?= /dev/sdc86
# 1 = always enter the adb path (bring-up default), 0 = volume-up selects it.
XAGA_DEFAULT_ADB ?= 1
# 1 = park init before it does anything (panic vs. init-action triage).
XAGA_HANG_AT_INIT ?= 0
# 1 = do NOT load mtk_wdt: the LK-armed watchdog then resets the phone, which is
# the only way to make LK run its aee app and write a fresh expdb dump.
XAGA_NO_WDT ?= 0

# Module pool produced by scripts/refresh-pool.sh.  The modules are only
# *shipped* in the initramfs for now; init does not load them automatically
# (insmod them by hand from the adb shell while bringing up drivers).
KO_DIR ?= $(CURDIR)/../../../out/vb-modules
# Curated first-stage module list produced by scripts/pack-all.sh layers.
# init reads /etc/modules.load and insmods these names from /lib/modules.
STAGE1_NAMES ?= $(CURDIR)/../../../out/images/layers/stage1.names
# XAGA-PORT: MT6895 vendor firmware (TEE/GZ/SSPM/MCUPM/PI) staged into both
# /lib/firmware and /vendor/firmware; blobs are not GPL, see vendor_firmware/.
FW_SRC ?= $(CURDIR)/../vendor_firmware

ROOT := $(CURDIR)/root
INIT := $(ROOT)/init
MODDIR := $(ROOT)/lib/modules
OUT_LZ4 := $(CURDIR)/initramfs.cpio.lz4
TMP_CPIO := $(CURDIR)/initramfs.cpio
# XAGA-PORT: /dev/mem register dumper (needs CONFIG_DEVMEM).  Prints the mtu3
# and U2 PHY registers into /dev/kmsg so the vendor_boot_b trace captures them.
USBREGS := $(ROOT)/usbregs
USBREGS_CC ?= aarch64-linux-gnu-gcc

CFLAGS := -nostdlib -static -fno-stack-protector \
          -fno-builtin -ffreestanding -Os

.PHONY: all modules firmware clean
all: $(OUT_LZ4)

$(USBREGS): usbregs.c
	$(USBREGS_CC) -static -O2 -o $@ $<

$(INIT): init.c
	rm -f $(ROOT)/sys/init
	$(CC) $(CFLAGS) -DBOOT_PARTITION=\"$(BOOT_PARTITION)\" \
	      -DXAGA_DEFAULT_ADB=$(XAGA_DEFAULT_ADB) \
	      -DXAGA_HANG_AT_INIT=$(XAGA_HANG_AT_INIT) \
	      -DXAGA_NO_WDT=$(XAGA_NO_WDT) -o $@ init.c

# All modules, stripped pool copies; never auto-loaded by init.
modules:
	@mkdir -p $(MODDIR)
	@rm -f $(MODDIR)/*.ko
	@if [ -d "$(KO_DIR)" ]; then \
		cp -f $(KO_DIR)/*.ko $(MODDIR)/; \
		echo "initramfs: $(words $(wildcard $(KO_DIR)/*.ko)) modules -> /lib/modules"; \
	else \
		echo "initramfs: KO_DIR=$(KO_DIR) missing, packing without modules"; \
	fi
	@mkdir -p $(ROOT)/etc
	@if [ -f "$(STAGE1_NAMES)" ]; then \
		cp -f $(STAGE1_NAMES) $(ROOT)/etc/modules.load; \
		echo "initramfs: load list <- $(notdir $(STAGE1_NAMES)) ($$(wc -l < $(ROOT)/etc/modules.load) modules)"; \
	else \
		ls $(KO_DIR)/*.ko 2>/dev/null | xargs -r -n1 basename | sed 's/\.ko$$//' > $(ROOT)/etc/modules.load; \
		echo "initramfs: load list <- all modules ($$(wc -l < $(ROOT)/etc/modules.load))"; \
	fi

firmware:
	@if [ -d "$(FW_SRC)" ]; then \
		for d in "$(ROOT)/lib/firmware" "$(ROOT)/vendor/firmware"; do \
			mkdir -p "$$d"; \
			find "$(FW_SRC)" -type f ! -name '.gitkeep' ! -name 'README.md' -exec cp -f {} "$$d/" \;; \
		done; \
		echo "initramfs: vendor firmware -> /lib/firmware /vendor/firmware"; \
	else \
		echo "initramfs: FW_SRC=$(FW_SRC) missing, packing without vendor firmware"; \
	fi

$(TMP_CPIO): $(INIT) $(USBREGS) modules firmware
	cd $(ROOT) && find . -print | $(CPIO) -o -H newc > $@

$(OUT_LZ4): $(TMP_CPIO)
	$(LZ4) -l -9 -f $< $@ >/dev/null
	@ls -l $@

clean:
	rm -f $(INIT) $(USBREGS) $(ROOT)/sys/init $(TMP_CPIO) $(OUT_LZ4)
	rm -f $(MODDIR)/*.ko
