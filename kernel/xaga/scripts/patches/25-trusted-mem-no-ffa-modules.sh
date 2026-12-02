#!/bin/bash
# XAGA-PORT: build trusted_mem core without the Prague-only FFA helper modules.
# The 6.12 OSS Makefile adds tmem_ffa.ko and ffa_v11.ko when
# CONFIG_ARM_FFA_TRANSPORT=m; both define their own module_init in a composite
# and fail to link.  The xaga 5.10 baseline builds only trusted_mem.o, and
# mtk_sec_heap needs its exported trusted_mem_api_* symbols.
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/drivers/misc/mediatek/trusted_mem/Makefile
grep -q 'XAGA-PORT: trusted-mem-no-ffa-modules' "$F" && { echo "已打过补丁"; exit 0; }
python3 - "$F" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text()
start = s.index('ifneq ($(filter y m,$(CONFIG_ARM_FFA_TRANSPORT)),)\nobj-m += tmem_ffa.o')
end = s.index('endif # CONFIG_ARM_FFA_TRANSPORT', start) + len('endif # CONFIG_ARM_FFA_TRANSPORT')
block = s[start:end]
s = s[:start] + '# XAGA-PORT: trusted-mem-no-ffa-modules -- tmem_ffa/ffa_v11 在 6.12 OSS 中\n# 两个 module_init 冲突；xaga 5.10 只构建 trusted_mem.o，保留核心 API。\n' + s[end:]
p.write_text(s)
PY
echo "已移除 trusted_mem 的 FFA 辅助模块规则"
