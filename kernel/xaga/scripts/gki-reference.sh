#!/bin/bash
# Build the official ACK reference without MediaTek config overlays or headers.
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
source "$WS/kernel/xaga/scripts/toolchain.sh"
KERNEL=$WS/kernel-6.12
OUT=${OUT:-$WS/out/gki-reference}
TAG=android16-6.12-2025-12_r1
REVISION=67fe3c9df146f5752b3cd5c69c8e0460221a8018
if [ "$(git -C "$KERNEL" rev-parse HEAD)" != "$REVISION" ]; then
  echo "ACK source must be at $TAG" >&2
  exit 1
fi
while IFS= read -r changed; do
  case "$changed" in
    tools/lib/bpf/libbpf.c) ;;
    *) echo "Unexpected ACK source modification: $changed" >&2; exit 1 ;;
  esac
done < <(git -C "$KERNEL" diff HEAD --name-only)
for name in libbpf-host-const; do
  PATCH=$WS/kernel/xaga/scripts/patches/$name.patch
  if git -C "$KERNEL" apply --reverse --check "$PATCH" 2>/dev/null; then
    :
  elif git -C "$KERNEL" apply --check "$PATCH"; then
    git -C "$KERNEL" apply "$PATCH"
  else
    echo "Host-tool changes do not match $name" >&2
    exit 1
  fi
done
# A caller's vendor build environment must not contaminate this reference.
unset KCONFIG_EXT_PREFIX DEVICE_MODULES_REL_DIR DEVICE_MODULES_PATH
unset DEVICE_MODULES_INCLUDE DEVCIE_MODULES_INCLUDE KCFLAGS KCPPFLAGS
unset KBUILD_EXTRA_SYMBOLS KBUILD_EXTMOD KBUILD_MODPOST_WARN
mkdir -p "$OUT"
KM=(make -C "$KERNEL" O="$OUT" ARCH=arm64 "LLVM=$LLVM" LLVM_IAS=1 "RUSTC=$RUSTC" "BINDGEN=$BINDGEN")
case "${1:-build}" in
  verify-source) ;;
  config) "${KM[@]}" gki_defconfig ;;
  build)
    [ -f "$OUT/.config" ] || "${KM[@]}" gki_defconfig
    if [ -f "$OUT/vmlinux" ] && [ "$(cat "$OUT/.xaga-gki-tools" 2>/dev/null || true)" != "$XAGA_TOOLCHAIN_ID" ]; then
      "${KM[@]}" clean
    fi
    "${KM[@]}" -j"${JOBS:-16}" Image modules
    printf '%s\n' "$XAGA_TOOLCHAIN_ID" > "$OUT/.xaga-gki-tools"
    ;;
  *) echo "Usage: $0 [config|build]" >&2; exit 2 ;;
esac
