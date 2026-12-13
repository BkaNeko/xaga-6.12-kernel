#!/bin/bash
# Xaga 6.18 host-side DTBO container build. Never replace a tested image.
set -euo pipefail
: "${OUT:?use gki-6.18-build.sh}" "${KERNEL_SRC:?}" "${RUSTC:?}"
if [[ $# == 0 || $# -gt 2 || ( $1 == dtbo && $# != 1 ) ]]; then
  echo "Usage: dtbo | dtbo-verify [IMAGE]" >&2
  exit 2
fi
s=$(cd "$(dirname "$0")" && pwd)
out=$OUT/dtbo
mkdir -p "$out"
work=$(mktemp -d "$out/.build.XXXXXX")
trap 'rm -rf "$work"' EXIT
tool=$work/mtk-dtbo-toolkit
"$RUSTC" --edition=2021 "$s/../tools/mtk-dtbo-toolkit/main.rs" -o "$tool"
export KBOUT=${KBOUT:-$OUT} DTS_KERNEL=$KERNEL_SRC
dtc=$KBOUT/scripts/dtc/dtc
overlay=$KBOUT/scripts/dtc/fdtoverlay
[[ -x $dtc ]] || dtc=dtc
[[ -x $overlay ]] || overlay=fdtoverlay
case "$1" in
  dtbo)
    OUT=$work bash "$s/dtb.sh" all
    "$tool" pack "$work/xaga.dtbo" "$work/dtbo-unsigned.img"
    "$tool" verify "$work/dtbo-unsigned.img" "$work/xaga.dtbo"
    "$overlay" -i "$work/xiaomi_mt6895_common.dtb" -o "$work/merged.dtb" "$work/xaga.dtbo"
    (cd "$work" && sha256sum dtbo-unsigned.img xaga.dtbo >SHA256SUMS)
    mv "$work"/{dtbo-unsigned.img,xaga.dtbo,SHA256SUMS} "$out/"
    echo "Unsigned DTBO: $out/dtbo-unsigned.img"
    ;;
  dtbo-verify)
    image=${2:-$out/dtbo-unsigned.img}
    "$tool" extract "$image" "$work/overlay.dtbo"
    "$dtc" -q -I dtb -O null "$work/overlay.dtbo"
    if [[ $# == 1 ]]; then
      (cd "$out" && sha256sum -c SHA256SUMS)
      "$tool" verify "$image" "$out/xaga.dtbo"
    fi
    echo "DT table and FDT checked. Signatures not checked."
    ;;
  *) exit 2 ;;
esac
