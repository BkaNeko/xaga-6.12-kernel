#!/bin/bash
# XAGA-PORT: build gateic and its panel-I2C / RT4831A / RT4801H helpers as one
# module.  mtk_drm_gateic.c refers to mtk_panel_i2c_driver and the two
# platform_driver objects by direct symbol, not EXPORT_SYMBOL, so separate
# modules can never resolve them.  Composite module keeps the symbols local.
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/drivers/gpu/drm/panel/Makefile
grep -q 'XAGA-PORT: gateic-composite' "$F" && { echo "已打过补丁"; exit 0; }
python3 - "$F" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text()
for line in ('obj-m += mtk_drm_gateic.o\n', 'obj-m += mtk_drm_panel_i2c.o\n',
             '# XAGA-PORT: mtk_drm_panel_i2c -- mtk_drm_gateic 的 I2C 读/写辅助实现\n'):
    s = s.replace(line, '')
s = s.rstrip('\n') + '''

# XAGA-PORT: gateic-composite -- gateic 直接引用 panel-i2c/RT4831A/RT4801H 的非导出符号
obj-m += mtk-drm-gateic.o
mtk-drm-gateic-y := mtk_drm_gateic.o mtk_drm_panel_i2c.o \\
                    mtk_drm_gateic_rt4831a.o mtk_drm_gateic_rt4801h.o
'''
p.write_text(s)
PY
echo "已改为 mtk-drm-gateic 复合模块"
