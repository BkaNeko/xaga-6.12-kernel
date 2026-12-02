#!/bin/bash
# 6.12 OSS 把显示模块的构建规则整段注释掉了（mediatek_v2/Makefile 里 mediatek-drm-y
# 和 obj-$(CONFIG_DEVICE_MODULES_DRM_MEDIATEK) += mediatek-drm.o）。
# 按注释内容恢复，使其可作为 .ko 进 vendor_boot/vendor_dlkm（符合 GKI）。
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/drivers/gpu/drm/mediatek/mediatek_v2/Makefile
grep -q 'XAGA-PORT: display-module' "$F" && { echo "已打过补丁"; exit 0; }
cp "$F" "$F.orig"
python3 - "$F" <<'PY'
import io,sys,re
p=sys.argv[1]; lines=io.open(p).read().splitlines(True)
out=[]
for ln in lines:
    s=ln.lstrip('#')
    if ln.startswith('#') and re.match(r'\s*(mediatek-drm-y \+=|obj-\$\(CONFIG_DEVICE_MODULES_DRM_MEDIATEK\) \+=)', s):
        out.append(s)
    elif ln.startswith('#') and re.match(r'\s*#\s*(ca/|mtk_)', ln) and ('mediatek-drm-y' in ''.join(out[-3:]) or ln.lstrip('# ').strip().endswith('.o')):
        out.append(s)
    else:
        out.append(ln)
txt=''.join(out)
txt = '# XAGA-PORT: display-module（恢复被注释的显示模块构建规则）\n' + txt
io.open(p,'w').write(txt)
PY
echo "[patched] mediatek_v2/Makefile"
grep -cE "^mediatek-drm-y \+=" "$F"
