#!/bin/bash
# XAGA-PORT: build the vendor MTK i2c driver.
#
# kernel/kernel_device_modules-6.12/drivers/i2c/busses/Makefile has its only rule
# commented out:
#   #obj-$(CONFIG_DEVICE_MODULES_I2C_MT65XX) += i2c-mt65xx.o
# so the vendor driver (the one with the MTK "multi_host" support and the
# mt6983/mt6895 compatibles) is never rebuilt here.  Restore it so the driver
# that actually binds /soc/i2c@11280000 carries our diagnostics.
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/drivers/i2c/busses/Makefile
grep -q 'XAGA-PORT: i2c-mt65xx' "$F" && { echo "已打过补丁"; exit 0; }
cp "$F" "$F.orig"
python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
s=s.replace('#obj-$(CONFIG_DEVICE_MODULES_I2C_MT65XX)\t+= i2c-mt65xx.o',
            '# XAGA-PORT: i2c-mt65xx（OSS 把唯一的构建规则注释掉了）\nobj-$(CONFIG_DEVICE_MODULES_I2C_MT65XX)\t+= i2c-mt65xx.o')
open(p,'w').write(s)
PY
echo "[patched] drivers/i2c/busses/Makefile"
tail -2 "$F"
