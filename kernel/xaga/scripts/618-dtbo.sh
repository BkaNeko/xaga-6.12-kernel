#!/bin/bash
# Xaga 6.18 host-side DTBO container build. Never replace a tested image.
set -euo pipefail
: "${OUT:?use gki-6.18-build.sh}" "${KERNEL_SRC:?}" "${RUSTC:?}"
if [[ $# == 0 || $# -gt 2 || ( $1 == dtbo && $# != 1 ) || ( $1 == dtbo-verify && $# > 2 ) ]]; then
  echo "Usage: dtbo | dtbo-verify [IMAGE] | dtbo-sign [STOCK_TEMPLATE]" >&2
  echo "  dtbo-sign  打包未签名 DTBO 后注入假 CERT2，模板取自 STOCK_DTBO 或原厂已签 dtbo.img" >&2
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
  dtbo-sign)
    # 打包未签名容器，再注入假 CERT2（默认 legacy / CVE-2023-20696）。
    # 模板（证书链来源）优先取 $2，其次 $STOCK_DTBO，否则报错。
    template=${2:-${STOCK_DTBO:-}}
    [[ -n $template && -f $template ]] || {
      echo "dtbo-sign 需要原厂已签 DTBO 作为证书链模板：传参或设 STOCK_DTBO=<stock dtbo.img>" >&2
      exit 2
    }
    OUT=$work bash "$s/dtb.sh" all
    "$tool" pack "$work/xaga.dtbo" "$work/dtbo-unsigned.img"
    "$tool" verify "$work/dtbo-unsigned.img" "$work/xaga.dtbo"
    "$tool" sign "$work/dtbo-unsigned.img" "$work/dtbo-signed.img" --template "$template" --legacy
    "$tool" cert-verify "$work/dtbo-signed.img"
    (cd "$work" && sha256sum dtbo-unsigned.img dtbo-signed.img xaga.dtbo >SHA256SUMS)
    mv "$work"/{dtbo-unsigned.img,dtbo-signed.img,xaga.dtbo,SHA256SUMS} "$out/"
    echo "Signed DTBO: $out/dtbo-signed.img (template: $template)"
    ;;
  *) exit 2 ;;
esac
