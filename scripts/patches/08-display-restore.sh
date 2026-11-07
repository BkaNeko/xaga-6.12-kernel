#!/bin/bash
# 恢复显示模块的构建规则（OSS 里被整段注释掉），并按 xaga 硬件裁剪：
#   xaga 无 DisplayPort、无 USB3、无 HDMI/CEC → 剔除 DP/eDP/HDCP/DPI/CEC 对象
#   剔除以内部符号实现的 mtk_cmdq_dummy / mtk_drm_debugfs（OSS 未提供其依赖）
set -e
MV2=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../kernel_device_modules-6.12" && pwd)/drivers/gpu/drm/mediatek/mediatek_v2
F=$MV2/Makefile
[ -f "$F.orig" ] || cp "$F" "$F.orig"
python3 - "$F" "$F.orig" <<'PY'
import io,re,sys
dst,src=sys.argv[1],sys.argv[2]
EXCLUDE=('mtk_drm_dp/','mtk_dp_intf.o','mtk_dp.o','mtk_dvo.o','mtk_dp_hal.o','mtk_dp_debug.o',
         'tlcDpHdcp','mtk_dp_hdcp','mtk_drm_edp/','mtk_cmdq_dummy','mtk_drm_debugfs','mtk_cec.o')
out=[]
for ln in io.open(src).read().splitlines(True):
    s=ln.lstrip('#')
    if ln.startswith('#') and re.match(r'\s*(mediatek-drm-y|obj-\$\(CONFIG_DEVICE_MODULES_DRM_MEDIATEK\))\s*(:=|\+=)', s):
        if any(k in s for k in EXCLUDE):
            out.append(ln); continue          # 保持注释（硬件不需要/内部依赖缺失）
        out.append(s)                          # 恢复
    else:
        out.append(ln)
hdr=('# XAGA-PORT: display-module\n'
     '# 由 scripts/patches/08-display-restore.sh 生成：恢复被 OSS 注释的显示模块构建规则，\n'
     '# 并按 xaga 硬件（无 DP / 无 USB3 / 无 HDMI-CEC）裁剪相关对象。\n')
io.open(dst,'w').write(hdr+''.join(out))
PY
# mi_disp 子系统的规则写在子目录 Makefile 里，需要父 Makefile include
grep -q 'XAGA-PORT: include mi_disp' "$F" || printf '\n# XAGA-PORT: include mi_disp（mi_disp/Makefile 向 mediatek-drm-y 追加对象）\nifeq ($(CONFIG_MI_DISP),y)\ninclude $(src)/mi_disp/Makefile\nendif\n' >> "$F"
echo "[ok] $F"
grep -cE '^mediatek-drm-y\s*(:=|\+=)' "$F"
