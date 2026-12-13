#!/bin/bash
# xaga 设备树构建：基座 dtb + 覆盖层 dtbo
# 6.12 的 vendor dts 目录未接入 make dtbs，这里用 cpp+dtc 直接构建
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
CLANG=${CLANG:-/usr}          # XAGA-PORT: 宿主工具链优先
KERNEL=${DTS_KERNEL:-$WS/kernel/kernel-6.12}
DM=$WS/kernel/kernel_device_modules-6.12
DTS=$WS/kernel/xaga/dtbo/mediatek
OUT=${OUT:-$WS/../out/dtb}
CPP=$CLANG/bin/clang
KBOUT=${KBOUT:-$WS/out}
if [ -x "$KBOUT/scripts/dtc/dtc" ]; then DTC=$KBOUT/scripts/dtc/dtc; else DTC=$(command -v dtc); fi
mkdir -p "$OUT"

cpp_flags=(-E -nostdinc -undef -D__DTS__ -x assembler-with-cpp
  -I"$DM/include" -I"$KERNEL/include" -I"$KERNEL/include/dt-bindings/pinctrl"
  -I"$DTS" -I"$WS/kernel/xaga/dtbo")

# XAGA_EMU_DT=1 构建模拟器用设备树（去掉 UFS 供电/电源域等真机必需项）
if [ "${XAGA_EMU_DT:-0}" = "1" ]; then
  cpp_flags+=(-DXAGA_EMU_DT)
fi

build() { # $1=src.dts  $2=out
  local src=$DTS/$1 out=$2
  echo "  DTC     $out  <= $1"
  "$CPP" "${cpp_flags[@]}" -o "$OUT/$1.tmp" "$src"
  "$DTC" -@ -I dts -O dtb -o "$OUT/$out" "$OUT/$1.tmp"
  rm -f "$OUT/$1.tmp"
}

case "${1:-all}" in
  base)   build xiaomi_mt6895_common.dts xiaomi_mt6895_common.dtb ;;
  xaga)   build xaga.dts xaga.dtbo ;;
  all)    build xiaomi_mt6895_common.dts xiaomi_mt6895_common.dtb
          build xaga.dts xaga.dtbo
          ls -la "$OUT"/*.dtb "$OUT"/*.dtbo 2>/dev/null ;;
  *) echo "usage: $0 {base|xaga|all}"; exit 1 ;;
esac
