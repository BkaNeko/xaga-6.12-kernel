#!/bin/bash
# XAGA-PORT: build the MT6375 ADC children.
#
# drivers/iio/adc has mt6375-adc.c / mt6375-auxadc.c, Kconfig defines
# MEDIATEK_MT6375_ADC / MEDIATEK_MT6375_AUXADC (both =m in our .config), but
# the Makefile has no rules, so neither module was ever built.  Result:
#   devices_deferred: 11280000.i2c:mt6375@34:tcpc supplier ...:adc not ready
# i.e. the TCPC (and thus the Type-C port / role / mux) waits forever.
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/drivers/iio/adc/Makefile
grep -q 'XAGA-PORT: mt6375-adc' "$F" && { echo "已打过补丁"; exit 0; }
cp "$F" "$F.orig"
printf '%s\n' \
  '# XAGA-PORT: mt6375-adc（源码与 Kconfig 都在，Makefile 没有规则）' \
  'obj-$(CONFIG_MEDIATEK_MT6375_ADC)	+= mt6375-adc.o' \
  'obj-$(CONFIG_MEDIATEK_MT6375_AUXADC)	+= mt6375-auxadc.o' >> "$F"
echo "[patched] iio/adc/Makefile"
tail -3 "$F"
