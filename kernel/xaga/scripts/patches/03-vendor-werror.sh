#!/bin/bash
# 厂商树（dm）多处硬编码 -Werror：Kbuild/Makefile.ext 全局 + 36 个驱动 Makefile。
# clang 19 对这些历史代码产生大量 format-security / unused-* 误报，阻塞 bring-up。
# 统一改为 $(XAGA_WERROR)：默认为空（bring-up），需要严格模式时把 XAGA_WERROR=-Werror。
set -e
DM=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)
n=0
for f in "$DM/Kbuild" "$DM/Makefile.ext"; do
  [ -f "$f" ] || continue
  sed -i '/^[[:space:]]*#/!{s|-Wall -Werror|-Wall $(XAGA_WERROR)|; s|-Werror\([^=]\)|$(XAGA_WERROR)\1|g}' "$f"
  n=$((n+1))
done
# 驱动自有 Makefile
while IFS= read -r f; do
  case "$f" in *.cmd|*.d|*.o) continue ;; esac
  sed -i '/^[[:space:]]*#/!s|-Werror\([^=]\)|$(XAGA_WERROR)\1|g' "$f"
  n=$((n+1))
done < <(grep -rl --include='Makefile' --include='Makefile.*' --include='Kbuild' -- '-Werror' "$DM" 2>/dev/null || true)
echo "已处理 $n 个 Makefile/Kbuild（-Werror -> \$(XAGA_WERROR)）"
