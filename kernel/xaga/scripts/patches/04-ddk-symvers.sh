#!/bin/bash
# Makefile.include.ddk 用 $(foreach ... $(shell cat $(x) >> $(sum))) 汇总厂商子模块符号，
# 但首次干净构建时所有 wildcard 都是空的 → sum 文件不会生成 → modpost 报 No such file。
# 补一行 $(shell touch ...) 保证文件存在（内容为空时等价于没有额外符号）。
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/Makefile.include.ddk
grep -q 'XAGA-PORT' "$F" && { echo "已打过补丁"; exit 0; }
python3 - "$F" <<'PY'
import io,sys
p=sys.argv[1]; s=io.open(p).read()
anchor='$(foreach x, $(extra_symbols_temp), $(shell cat $(x) >> $(sum_Module_symvers_tmp)))'
assert anchor in s, "anchor not found"
s=s.replace(anchor, anchor+'\n# XAGA-PORT: 保证 sum 文件存在（首次构建时 wildcard 为空）\n$(shell touch $(sum_Module_symvers_tmp))')
io.open(p,'w').write(s)
PY
echo "[patched] Makefile.include.ddk"
