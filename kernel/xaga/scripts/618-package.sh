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
# DTBO 与基座 DTB 的来源：
#  默认（未设 STOCK_DTBO）：沿用 $BASE/dtbo.img 与 $BASE/vendor_boot.img 的基座 DTB，
#    两者都来自同一已实测镜像，逐字节一致，保持原有对照。
#  STOCK_DTBO 已设：覆盖层用当前源码重新打包+注入假 CERT2，基座 DTB 也一并由当前
#    源码重新构建（dtb.sh base），确保「新基座 DTB + 新覆盖层」来自同一棵树，避免
#    新覆盖层叠加到旧基座导致的节点/compatible 不匹配。下面用 fdtoverlay 验证叠加。
dtbo_rebuilt=0
if [[ -n ${STOCK_DTBO:-} ]]; then
  dtbo_rebuilt=1
  # 1) 当前源码重建基座 DTB，并验证新覆盖层能干净叠加其上。
  #    必须与覆盖层使用同一份内核头（KERNEL_SRC，6.18），避免基座用 6.12 头、
  #    覆盖层用 6.18 头的隐性不一致。
  OUT="$work/dtbbase" KBOUT=${KBOUT:-$OUT} DTS_KERNEL="$KERNEL_SRC" \
    bash "$s/dtb.sh" base
  fresh_base=$work/dtbbase/xiaomi_mt6895_common.dtb
  [[ -f $fresh_base ]] || { echo "缺少新构建的基座 DTB: $fresh_base" >&2; exit 1; }
  # 2) 重新打包并签名 DTBO（内部会重建 xaga.dtbo）。
  bash "$s/618-dtbo.sh" dtbo-sign "$STOCK_DTBO"
  overlay=$OUT/dtbo/xaga.dtbo
  cp "$OUT/dtbo/dtbo-signed.img" "$work/images/dtbo.img"
  bash "$s/618-dtbo.sh" dtbo-verify "$work/images/dtbo.img"
  # 3) 用新基座 DTB + 新覆盖层做一次叠加自检（不一致会在此报错）。
  dtc=$OUT/scripts/dtc/dtc; ovl=$OUT/scripts/dtc/fdtoverlay
  [[ -x $dtc ]] || dtc=dtc
  [[ -x $ovl ]] || ovl=fdtoverlay
  "$ovl" -i "$fresh_base" -o "$work/merged-selftest.dtb" "$overlay" 2>/dev/null \
    || { echo "新覆盖层无法叠加到新基座 DTB（build 不一致）" >&2; exit 1; }
  dtb_to_use=$fresh_base
else
  cp "$BASE/dtbo.img" "$work/images/"
  bash "$s/618-dtbo.sh" dtbo-verify "$work/images/dtbo.img"
  dtb_to_use=$work/xaga.dtb
fi
python3 "$s/pack-gki-boot.py" --stock "$STOCK_BOOT" --kernel "$OUT/arch/arm64/boot/Image" --output "$work/images/boot.img" --resize-kernel-slot
python3 "$s/pack-gki-vendor-boot.py" --stock "$BASE/vendor_boot.img" --modules "$work/pool618" --symvers "$OUT/Module.symvers" --dtb "$dtb_to_use" --output "$work/images/vendor_boot.img" --ramdisk-compression gzip --compact-gzip --allow-deferred-modules --allow-distinct-recovery-list
fsck.erofs --extract="$work/root" "$BASE/vendor_dlkm.img"
pt_args=(--tested-images "$work/images" --modules "$work/pool618" --symvers "$OUT/Module.symvers" --stock-dlkm-root "$work/root" --current-dlkm-size 41943040 --output "$DEST")
(( dtbo_rebuilt )) && pt_args+=(--dtbo-rebuilt --dtb-rebuilt)
python3 "$s/package-tested-images.py" "${pt_args[@]}"
cp "$work/audit618.json" "$OUT/core-crc-audit.json" "$work/images/"*.manifest.json "$DEST/"
verify_args=("$BASE" "$OUT" "$DEST")
if (( dtbo_rebuilt )); then
  verify_args+=(--dtbo-rebuilt --expect-dtb "$dtb_to_use")
fi
python3 "$s/verify-618-images.py" "${verify_args[@]}"
(cd "$DEST" && sha256sum -c SHA256SUMS)
