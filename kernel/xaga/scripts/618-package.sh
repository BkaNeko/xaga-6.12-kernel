#!/bin/bash
set -euo pipefail
: "${OUT:?run gki-6.18-build.sh package}" "${BASE:?6.12 four-image directory}" "${STOCK_BOOT:?unpatched xaga boot}" "${DEST:?new output directory}"
s=kernel/xaga/scripts
echo "77c6ac236965f72e7ee4a3f265331edb7adee987e35d4cc7811fe6f8f3aa8dbf  $STOCK_BOOT" | sha256sum -c -
test ! -e "$DEST"
work=$(mktemp -d "$OUT/package.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/images"
python3 "$s/collect-gki-modules.py" --out "$OUT" --prefer-external-camera --module-list "$s/modules-6.18.txt" --pool "$work/pool618"
python3 "$s/audit-modules.py" "$work/pool618" "$OUT/Module.symvers" --report "$work/audit618.json"
python3 "$s/prepare-618-profile.py" "$BASE" "$work"
# DTBO：默认沿用 $BASE/dtbo.img（已实测）。设 STOCK_DTBO=<原厂已签 dtbo.img>
# 时改为「重新打包 + 注入假 CERT2」的自主签名产物，保证与本次设备树一致。
if [[ -n ${STOCK_DTBO:-} ]]; then
  bash "$s/618-dtbo.sh" dtbo-sign "$STOCK_DTBO"
  cp "$OUT/dtbo/dtbo-signed.img" "$work/images/dtbo.img"
  bash "$s/618-dtbo.sh" dtbo-verify "$work/images/dtbo.img"
else
  cp "$BASE/dtbo.img" "$work/images/"
  bash "$s/618-dtbo.sh" dtbo-verify "$work/images/dtbo.img"
fi
python3 "$s/pack-gki-boot.py" --stock "$STOCK_BOOT" --kernel "$OUT/arch/arm64/boot/Image" --output "$work/images/boot.img" --resize-kernel-slot
python3 "$s/pack-gki-vendor-boot.py" --stock "$BASE/vendor_boot.img" --modules "$work/pool618" --symvers "$OUT/Module.symvers" --dtb "$work/xaga.dtb" --output "$work/images/vendor_boot.img" --ramdisk-compression gzip --allow-deferred-modules --allow-distinct-recovery-list
fsck.erofs --extract="$work/root" "$BASE/vendor_dlkm.img"
python3 "$s/package-tested-images.py" --tested-images "$work/images" --modules "$work/pool618" --symvers "$OUT/Module.symvers" --stock-dlkm-root "$work/root" --current-dlkm-size 41943040 --output "$DEST"
cp "$work/audit618.json" "$OUT/core-crc-audit.json" "$work/images/"*.manifest.json "$DEST/"
python3 "$s/verify-618-images.py" "$BASE" "$OUT" "$DEST"
(cd "$DEST" && sha256sum -c SHA256SUMS)
