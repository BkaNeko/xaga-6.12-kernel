#!/bin/bash
# XAGA-PORT: dummy-drm-gated
# dummy_drm/Makefile 底部有三行
#   obj-$(CONFIG_DEVICE_MODULES_DRM_MEDIATEK) += mtk_sync.o / mtk_panel_ext.o / mtk_disp_notify.o
# 这三个对象在真机路径上已经链进 mediatek_v2/mediatek-drm.ko（见 mediatek_v2/Makefile:181）。
# dummy_drm 本身只在 CONFIG_DRM_MEDIATEK_DUMMY 时启用；xaga 该项为 n，所以这三行
# 产出的独立 .ko 是多余的，并且会以同名覆盖模块池里 mediatek-drm 的真实依赖
# （mtk_sync_share_fence_create 等），导致整条显示链符号闭包失败。
# 修复：把这三行纳入 DRM_MEDIATEK_DUMMY 条件块。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
F=$WS/kernel/kernel_device_modules-6.12/drivers/gpu/drm/mediatek/dummy_drm/Makefile
grep -q 'XAGA-PORT: dummy-drm-gated' "$F" && { echo "已打过补丁: dummy-drm-gated"; exit 0; }
python3 - "$F" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
old = """obj-$(CONFIG_DEVICE_MODULES_DRM_MEDIATEK) += mtk_sync.o
obj-$(CONFIG_DEVICE_MODULES_DRM_MEDIATEK) += mtk_panel_ext.o
obj-$(CONFIG_DEVICE_MODULES_DRM_MEDIATEK) += mtk_disp_notify.o
"""
new = """# XAGA-PORT: dummy-drm-gated -- 这三个对象在真机上链在 mediatek-drm.ko 里，
# 只有 dummy DRM 启用时才需要独立产出，否则会以同名覆盖真实依赖。
ifeq (m, $(CONFIG_DRM_MEDIATEK_DUMMY))
obj-$(CONFIG_DEVICE_MODULES_DRM_MEDIATEK) += mtk_sync.o
obj-$(CONFIG_DEVICE_MODULES_DRM_MEDIATEK) += mtk_panel_ext.o
obj-$(CONFIG_DEVICE_MODULES_DRM_MEDIATEK) += mtk_disp_notify.o
endif
"""
assert old in s, 'anchor not found'
open(p, 'w', encoding='utf-8').write(s.replace(old, new, 1))
print('patched dummy_drm/Makefile')
PY
