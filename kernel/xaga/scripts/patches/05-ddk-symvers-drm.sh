#!/bin/bash
# Makefile.include.ddk 的 EXTRA_SYMBOLS 清单（271 条）里没有 DRM/显示模块，
# 导致触摸等模块引用 mtk_disp_notifier_* / mtk_panel_tch_handle_init 时 modpost 失败。
# 补上显示子系统的符号表路径。
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/Makefile.include.ddk
grep -q 'XAGA-PORT: drm' "$F" && { echo "已打过补丁"; exit 0; }
python3 - "$F" <<'PY'
import io,sys
p=sys.argv[1]; s=io.open(p).read()
anchor='EXTRA_SYMBOLS += $(wildcard $(DEVICE_MODULES_FOLDER)/drivers/gpu/drm/panel/*Module.symvers)\n'
assert anchor in s
add = anchor + ('# XAGA-PORT: drm -- 显示子系统符号表（触摸/LCM 依赖 mtk_disp_notifier_* 等）\n'
                'EXTRA_SYMBOLS += $(wildcard $(DEVICE_MODULES_FOLDER)/drivers/gpu/drm/mediatek/*Module.symvers)\n'
                'EXTRA_SYMBOLS += $(wildcard $(DEVICE_MODULES_FOLDER)/drivers/gpu/drm/mediatek/mediatek_v2/*Module.symvers)\n'
                'EXTRA_SYMBOLS += $(wildcard $(DEVICE_MODULES_FOLDER)/drivers/gpu/drm/mediatek/mml/*Module.symvers)\n'
                'EXTRA_SYMBOLS += $(wildcard $(DEVICE_MODULES_FOLDER)/drivers/gpu/drm/bridge/*Module.symvers)\n')
s=s.replace(anchor, add)
io.open(p,'w').write(s)
PY
echo "[patched] Makefile.include.ddk (+drm symvers)"
