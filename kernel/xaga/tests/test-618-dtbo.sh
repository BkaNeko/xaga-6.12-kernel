#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
export OUT
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
build() { bash kernel/xaga/scripts/gki-6.18-build.sh "$@"; }
reject() {
  if build dtbo-verify "$@"; then
    echo "Accepted damaged DTBO" >&2
    exit 1
  fi
}
build dtbo
image=$OUT/dtbo/dtbo-unsigned.img
cp "$image" "$OUT/first.img"
build dtbo
cmp "$OUT/first.img" "$image"
build dtbo-verify
build dtbo-verify "$image"
head -c 64 "$image" >"$OUT/bad.img"
reject "$OUT/bad.img"
cp "$image" "$OUT/bad.img"
printf '\0' | dd of="$OUT/bad.img" bs=1 seek=64 conv=notrunc status=none
reject "$OUT/bad.img"
printf 'x' >>"$image"
reject
echo "DTBO regression checks passed"
