#!/bin/bash
# 单目录厂商模块构建（由 build-vendor.sh 并行调用）
d=$1; warn=$2; syms=$3
rel=${d#$DM/}
logf="$LOG/$(echo "$rel" | tr '/' '_').log"
make -C "$K" O="$OUT" M="$d" KCFLAGS="$KCFLAGS" \
     KBUILD_EXTRA_SYMBOLS="$syms" KBUILD_MODPOST_WARN="$warn" \
     -j"$JOBS" modules > "$logf" 2>&1
rc=$?
[ $rc -ne 0 ] && echo "  ✗ $rel"
exit $rc
