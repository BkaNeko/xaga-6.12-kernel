#!/bin/bash
# XAGA-PORT: build the MT6375 MFD core.
#
# kernel/kernel_device_modules-6.12/drivers/mfd has mt6375.c and Kconfig defines
# MFD_MT6375 (our .config sets =m), but the Makefile has no rule for it, so
# mt6375.ko was never produced.  Without the MFD parent the /i2c@11280000/
# mt6375@34/tcpc child never probes -> no Type-C port -> no role/mux -> mtu3
# stays "not attached" and nothing enumerates on USB.
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/drivers/mfd/Makefile
grep -q 'XAGA-PORT: mfd-mt6375' "$F" && { echo "已打过补丁"; exit 0; }
cp "$F" "$F.orig"
printf '%s\n' \
  '# XAGA-PORT: mfd-mt6375（mt6375.c 存在、Kconfig 有符号，但 Makefile 没有规则）' \
  'obj-$(CONFIG_MFD_MT6375)	+= mt6375.o' >> "$F"
echo "[patched] drivers/mfd/Makefile"
tail -2 "$F"
