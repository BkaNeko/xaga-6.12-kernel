#!/bin/bash
# XAGA-PORT: build the panel I2C helper.
# mtk_drm_gateic.ko exports mtk_drm_gateic_set_backlight but needs the
# mtk_panel_i2c_* helpers implemented in mtk_drm_panel_i2c.c; the OSS
# Makefile has no rule for that object, so gateic and leds-mtk-disp were
# left with unresolved symbols.
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/drivers/gpu/drm/panel/Makefile
grep -q 'XAGA-PORT: gateic-composite' "$F" && { echo "已打过补丁"; exit 0; }
grep -q 'XAGA-PORT: mtk_drm_panel_i2c' "$F" && { echo "已打过补丁"; exit 0; }
cat >> "$F" <<'EOF'

# XAGA-PORT: mtk_drm_panel_i2c -- mtk_drm_gateic 的 I2C 读/写辅助实现
obj-m += mtk_drm_panel_i2c.o
EOF
echo "已恢复 mtk_drm_panel_i2c 构建规则"
