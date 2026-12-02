#!/bin/bash
# XAGA-PORT: tui-common-module
# tui_common/ 只有 BUILD.bazel，没有 classic make 规则；它导出 tpd_enter_tui /
# tpd_exit_tui / register_tpd_tui_request，TlcTui 的 t-base-tui.ko 和各触摸驱动
# （GTP1151/GT1151 的 gt1x_tpd.c）都依赖这些符号。补一个 Makefile。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
D=$WS/kernel/kernel_device_modules-6.12/drivers/input/touchscreen/tui_common
F=$D/Makefile
[ -f "$F" ] && grep -q 'XAGA-PORT: tui-common-module' "$F" && { echo "已打过补丁: tui-common-module"; exit 0; }
cat > "$F" <<'MK'
# SPDX-License-Identifier: GPL-2.0-only
# XAGA-PORT: tui-common-module -- classic make 规则（OSS 树只有 BUILD.bazel）
obj-m += tui-common.o
MK
echo "created tui_common/Makefile"
