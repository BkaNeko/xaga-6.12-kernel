#!/bin/bash
# clang 19 对厂商历史代码（format-security / unused-but-set 等）误报过多，
# 且 -Werror 散落在 KBUILD_CFLAGS、ccflags-y、驱动 Makefile 各处，
# 用 KCFLAGS 压不住（ccflags-y 在 KBUILD_CFLAGS 之后）。
# 做法：在 scripts/Makefile.lib 的 _c_flags 末尾追加 -Wno-error，成为最终生效的 flag。
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../kernel/kernel-6.12" && pwd)/scripts/Makefile.lib
grep -q 'XAGA-PORT: no-werror' "$F" && { echo "已打过补丁"; exit 0; }
python3 - "$F" <<'PY'
import io,sys
p=sys.argv[1]; s=io.open(p).read()
old='                     $(CFLAGS_$(target-stem).o))\n'
assert old in s, "anchor not found"
new=('                     $(CFLAGS_$(target-stem).o)) \\\n'
     '                     -Wno-error  # XAGA-PORT: no-werror（全局关闭 -Werror）\n')
s=s.replace(old,new,1)
io.open(p,'w').write(s)
PY
sed -n "$(grep -n '_c_flags ' "$F" | head -1 | cut -d: -f1),+6p" "$F"
