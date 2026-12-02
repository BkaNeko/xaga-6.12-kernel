#!/bin/bash
# 恢复显示模块的构建规则（OSS 里被整段注释掉），并按 xaga 硬件裁剪：
#   xaga 无 DisplayPort、无 USB3、无 HDMI/CEC → 剔除 DP/eDP/HDCP/DPI/CEC 对象
#   剔除以内部符号实现的 mtk_cmdq_dummy / mtk_drm_debugfs（OSS 未提供其依赖）
# 说明：
#   - 幂等：始终从 Makefile.orig 重建 Makefile，可反复执行。
#   - OSS 里的 mediatek-drm-y 赋值是一个多行续行块（`:=` 之后还有 79 行 `\` 续行），
#     整块都被 `#` 注释。必须整块解析后重新生成，不能逐行 uncomment：否则
#     `mediatek-drm-y := mtk_drm_drv.o \` 后面的 `#` 会把整条逻辑行都吃掉，
#     结果只有 mtk_drm_drv.o 进模块（这就是"能编但模块里只剩 drv"的根因）。
set -e
MV2=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/drivers/gpu/drm/mediatek/mediatek_v2
F=$MV2/Makefile
grep -q '由 scripts/patches/08-display-restore.sh 生成' "$F" && { echo "已打过补丁"; exit 0; }
[ -f "$F.orig" ] || cp "$F" "$F.orig"
python3 - "$F" "$F.orig" <<'PY'
import io, re, sys

dst, src = sys.argv[1], sys.argv[2]

# xaga 硬件裁剪：无 DP/eDP/USB3/HDMI-CEC，也无 HDCP(TEE)、cmdq_dummy、debugfs
EXCLUDE = ('mtk_drm_dp/', 'mtk_dp_intf.o', 'mtk_dp.o', 'mtk_dvo.o', 'mtk_dp_hal.o',
           'mtk_dp_debug.o', 'tlcDpHdcp', 'mtk_dp_hdcp', 'mtk_drm_edp/',
           'mtk_cmdq_dummy', 'mtk_drm_debugfs', 'mtk_cec.o', 'mtk_dpi.o')

def excluded(tok):
    return any(k in tok for k in EXCLUDE)

lines = io.open(src).read().splitlines()
# 形如 `#mediatek-drm-y := a.o \` / `#obj-$(CONFIG_X) += b.o` 的（可能多行续行的）赋值
BLOCK = re.compile(r'^#\s*(mediatek-drm-y|obj-\$\(CONFIG_[A-Za-z0-9_]+\))\s*(:=|\+=)\s*(.*)$')

out = []
i = 0
while i < len(lines):
    ln = lines[i]
    m = BLOCK.match(ln)
    if not m:
        out.append(ln)
        i += 1
        continue

    lhs, op = m.group(1), m.group(2)
    toks, raw, j, cur = [], [], i, m.group(3)
    while True:
        body = cur.rstrip()
        cont = body.endswith('\\')
        if cont:
            body = body[:-1]
        toks += [t for t in body.split() if t]
        raw.append(body if cont else body)
        if not cont or j + 1 >= len(lines):
            break
        j += 1
        cur = lines[j].lstrip('#')              # 续行本身也被注释
    kept = [t for t in toks if not excluded(t)]
    dropped = [t for t in toks if excluded(t)]

    if not kept:
        out.extend(lines[i:j + 1])              # 全被裁掉 → 原样保留注释
    elif len(kept) == 1:
        out.append('%s %s %s' % (lhs, op, kept[0]))        # 单行规则不加续行符
    else:
        out.append('%s %s %s \\' % (lhs, op, kept[0]))     # 重新生成整块
        indent = '\t\t  ' if op == ':=' else '\t'
        for k, t in enumerate(kept[1:]):
            last = (k == len(kept) - 2)
            out.append('%s%s%s' % (indent, t, '' if last else ' \\'))
    if dropped:
        out.append('# XAGA-PORT: 已按硬件/依赖裁掉: ' + ' '.join(dropped))
    i = j + 1

hdr = ('# XAGA-PORT: display-module\n'
       '# 由 scripts/patches/08-display-restore.sh 生成：恢复被 OSS 注释的显示模块构建规则，\n'
       '# 并按 xaga 硬件（无 DP / 无 USB3 / 无 HDMI-CEC）裁剪相关对象。\n')

body = '\n'.join(out) + '\n'

# 5.10 里 mtk_panel_ext / mtk_disp_notify / mtk_sync 是独立模块
# （obj-$(CONFIG_DRM_MEDIATEK) += ...），6.12 OSS 树里没有任何规则引用它们，
# 但触摸（NT36672C 等）与 LCM 面板模块依赖其导出符号 → 并入 mediatek-drm.ko。
# mtk_disp_dbgtp.o：OSS Makefile 里完全没列，但 mtk_drm_drv.c/mtk_drm_crtc.c/
# mtk_dsi.c/mtk_debug.c 无条件调用 mtk_dbgtp_*() 与 mtk_disp_dbgtp_driver，
# 不编它 mediatek-drm.ko 必然有未定义符号 → 并入。
if 'mtk_panel_ext.o' not in body:
    extra = ('# XAGA-PORT: 5.10 中这三个是独立 ko（obj-$(CONFIG_DRM_MEDIATEK)）。6.12 OSS 树里\n'
             '# 没有任何规则引用它们；触摸/LCM 面板模块依赖其导出符号，故并入 mediatek-drm.ko。\n'
             'mediatek-drm-y += mtk_panel_ext.o mtk_disp_notify.o mtk_sync.o\n'
             '# XAGA-PORT: mtk_disp_dbgtp 是同一个驱动的组成部分（mmsys 调试通路），\n'
             '# OSS Makefile 漏列，但 drv/crtc/dsi/debug 里都是无条件调用。\n'
             'mediatek-drm-y += mtk_disp_dbgtp.o\n')
    marker = 'obj-$(CONFIG_DEVICE_MODULES_DRM_MEDIATEK) += mediatek-drm.o'
    if marker in body:
        body = body.replace(marker, extra + marker, 1)
    else:
        body += '\n' + extra

io.open(dst, 'w').write(hdr + body)
PY
# mi_disp 子系统的规则写在子目录 Makefile 里，需要父 Makefile include
grep -q 'XAGA-PORT: include mi_disp' "$F" || printf '\n# XAGA-PORT: include mi_disp（mi_disp/Makefile 向 mediatek-drm-y 追加对象）\nifeq ($(CONFIG_MI_DISP),y)\ninclude $(src)/mi_disp/Makefile\nendif\n' >> "$F"
echo "[ok] $F"
grep -cE '^mediatek-drm-y\s*(:=|\+=)' "$F"
