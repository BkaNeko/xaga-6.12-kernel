#!/bin/bash
# XAGA-PORT: build irq-dbg as a module.
# CONFIG_MTK_SDA is =y in the xaga bring-up config, so the original
# obj-$(CONFIG_MTK_SDA) += irq-dbg.o only fed built-in.a and never produced
# irq-dbg.ko.  mt_irq_dump_status is exported by irq-dbg and is required by
# spi-mt65xx, ufs-mediatek and other boot-critical modules.
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/drivers/misc/mediatek/sda/Makefile
grep -q 'XAGA-PORT: irq-dbg-module' "$F" && { echo "已打过补丁"; exit 0; }
python3 - "$F" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text()
old = 'obj-$(CONFIG_MTK_SDA)     += irq-dbg.o'
assert old in s, 'irq-dbg rule not found'
s = s.replace(old, '# XAGA-PORT: irq-dbg-module -- 导出 mt_irq_dump_status，必须生成独立 .ko\nobj-m += irq-dbg.o', 1)
p.write_text(s)
PY
echo "已将 irq-dbg 改为模块"
