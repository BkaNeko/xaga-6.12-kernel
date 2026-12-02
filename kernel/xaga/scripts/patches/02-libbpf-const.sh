#!/bin/bash
# tools/lib/bpf 在 clang 19 下 strstr/strchr 返回 const 指针赋值告警（上游 6.13 修）。
# 该文件只影响宿主工具 resolve_btfids，不影响内核镜像行为。
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../kernel/kernel-6.12" && pwd)/tools/lib/bpf/libbpf.c
grep -q 'res = strstr(sym_name, ".llvm.");' "$F" && sed -i 's|res = strstr(sym_name, ".llvm.");|res = (char *)strstr(sym_name, ".llvm.");|' "$F"
sed -i 's|^\t\t\tnext_path = strchr(s, .:.);|\t\t\tnext_path = (char *)strchr(s, '"'"':'"'"');|' "$F"
grep -n 'res = (char \*)strstr' "$F" | head -2
grep -n 'next_path = (char \*)strchr' "$F" | head -2
echo "patched"
