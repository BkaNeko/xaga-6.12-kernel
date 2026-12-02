#!/bin/bash
# XAGA-PORT: gpufreq/v1 没有 mt6895 的平台端口（目录 mt6895/ 为空），而本平台
# .config 打开的是 CONFIG_MTK_GPUFREQ_V2=y，真正的 mt6895 GPU DVFS 由
# gpufreq/v2 的 mtk_gpufreq_mt6895.ko 提供。mt6895 上 v1 只需保留公共
# helper（gpu_assert/check_pending_info），不再引用不存在的
# mt6895/mtk_gpufreq_plat.o；其它平台仍按原来的 plat 源构建。公共 helper
# 单独成模块时需要自己声明 MODULE_LICENSE（原来由 plat 源提供）。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
D=$WS/kernel/kernel_device_modules-6.12/drivers/gpu/mediatek/gpufreq/v1
F=$D/Makefile
C=$D/mtk_gpufreq_common.c
changed=0

if ! grep -q 'XAGA-PORT: gpufreq-v1-mt6895' "$F"; then
python3 - "$F" <<'PY'
import sys
p = sys.argv[1]
src = open(p, encoding='utf-8').read()
old = """mtk_gpufreq-y += \\
\tmtk_gpufreq_common.o \\
\t$(MTK_PLATFORM)/mtk_gpufreq_plat.o
"""
new = """# XAGA-PORT: gpufreq-v1-mt6895 -- mt6895 没有 v1 plat 源；本平台 GPU DVFS 走
# CONFIG_MTK_GPUFREQ_V2=y 的 gpufreq/v2，v1 仅保留公共 helper。
ifeq ($(MTK_PLATFORM),mt6895)
mtk_gpufreq-y += mtk_gpufreq_common.o
else
mtk_gpufreq-y += \\
\tmtk_gpufreq_common.o \\
\t$(MTK_PLATFORM)/mtk_gpufreq_plat.o
endif
"""
if old not in src:
    sys.exit("gpufreq/v1/Makefile: mtk_gpufreq-y block not found")
open(p, 'w', encoding='utf-8').write(src.replace(old, new, 1))
print("patched gpufreq/v1/Makefile")
PY
changed=1
fi

if ! grep -q 'XAGA-PORT: gpufreq-v1-mt6895' "$C"; then
python3 - "$C" <<'PY'
import sys
p = sys.argv[1]
src = open(p, encoding='utf-8').read()
if not src.endswith('\n'):
    src += '\n'
src += """
/* XAGA-PORT: gpufreq-v1-mt6895 -- v1 的 MODULE_LICENSE 原本在 plat 源里；
 * mt6895 只编公共 helper，这里补上，避免 modpost missing MODULE_LICENSE。
 */
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("MediaTek GPU-DVFS v1 common helpers");
"""
open(p, 'w', encoding='utf-8').write(src)
print("added MODULE_LICENSE to gpufreq/v1/mtk_gpufreq_common.c")
PY
changed=1
fi

[ "$changed" = 0 ] && echo "已打过补丁: gpufreq-v1-mt6895"
exit 0
