#!/bin/bash
# 厂商 include 目录必须排在 $(srctree)/include 之前：
#   kernel 侧的 <soc/mediatek/smi.h> 只有 mainline 的少量声明、
#   而 <dt-bindings/memory/mtk-memory-port.h> 在 kernel 侧没有 MTK_M4U_* 宏，
#   厂商代码（显示栈等）会因命中 kernel 副本而丢失 mtk_smi_* / MTK_M4U_DOM_NR_MAX。
# 只在外部模块构建（KBUILD_EXTMOD 非空）时前置，避免影响内核本体编译。
set -e
K=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../kernel/kernel-6.12" && pwd)
F=$K/Makefile
grep -q 'XAGA-PORT: vendor-include' "$F" && { echo "已打过补丁"; exit 0; }
python3 - "$F" <<'PY'
import io,sys
p=sys.argv[1]; s=io.open(p).read()
anchor='''LINUXINCLUDE    := \\
		-I$(srctree)/arch/$(SRCARCH)/include \\
'''
assert anchor in s, "anchor not found"
add = '''# XAGA-PORT: vendor-include -- 外部模块构建时厂商 include 优先于内核 include
ifneq ($(KBUILD_EXTMOD),)
ifneq ($(DEVICE_MODULES_PATH),)
LINUXINCLUDE    := -I$(DEVICE_MODULES_PATH)/include $(LINUXINCLUDE)
endif
endif

'''
s=s.replace(anchor, add+anchor, 1)
io.open(p,'w').write(s)
PY
grep -n -B2 -A4 "XAGA-PORT: vendor-include" "$F" | head -10
