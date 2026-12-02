#!/bin/bash
# XAGA-PORT: dummy_drm 的 mtk_panel_ext.h 自带一份旧的 MTK_PANEL_SPR_MODE
# 枚举；6.12 树里该枚举已经上移到 uapi/drm/mediatek_drm.h（并且多了
# SPR_OFF/INVALID 两个值），dummy 头文件再定义一次就会报 redefinition。
# 删掉旧副本，统一使用 uapi 的定义（前 7 个枚举值完全相同，语义不变）。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
H=$WS/kernel/kernel_device_modules-6.12/drivers/gpu/drm/mediatek/dummy_drm/mtk_panel_ext.h
grep -q 'XAGA-PORT: dummy-panel-spr-enum' "$H" && { echo "已打过补丁: dummy-panel-spr-enum"; exit 0; }

python3 - "$H" <<'PY'
import sys
path = sys.argv[1]
src = open(path, encoding='utf-8').read()
old = """enum MTK_PANEL_SPR_MODE {
\tMTK_PANEL_RGBG_BGRG_TYPE = 0,
\tMTK_PANEL_BGRG_RGBG_TYPE,
\tMTK_PANEL_RGBRGB_BGRBGR_TYPE,
\tMTK_PANEL_BGRBGR_RGBRGB_TYPE,
\tMTK_PANEL_RGBRGB_BRGBRG_TYPE,
\tMTK_PANEL_BRGBRG_RGBRGB_TYPE,
\tMTK_PANEL_EXT_TYPE,
};
"""
new = """/*
 * XAGA-PORT: dummy-panel-spr-enum
 * MTK_PANEL_SPR_MODE 已由 <uapi/drm/mediatek_drm.h> 提供；本文件旧副本
 * 与 uapi 定义冲突，删除旧副本，枚举值保持不变。
 */
"""
if old not in src:
    sys.exit("未找到待删除的 MTK_PANEL_SPR_MODE 枚举块")
open(path, 'w', encoding='utf-8').write(src.replace(old, new, 1))
print("removed local MTK_PANEL_SPR_MODE from", path)
PY
