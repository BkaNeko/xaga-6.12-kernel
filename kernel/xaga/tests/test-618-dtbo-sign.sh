#!/bin/bash
# DTBO 签名回归：打包未签名容器 + 注入假 CERT2 + 校验 + 幂等性。
# 需要一个原厂已签 DTBO 作为证书链模板，通过 STOCK_DTBO 指定；未设置则跳过
# （签名依赖设备专属证书链，不随仓库分发）。
set -euo pipefail
cd "$(dirname "$0")/../../.."
WS=$PWD
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
export OUT
RUSTC=${RUSTC:-$HOME/.rustup/toolchains/1.91.1-x86_64-unknown-linux-gnu/bin/rustc}

# 构建 in-tree 工具（单文件 rustc，无外部 crate）。
tool=$OUT/mtk-dtbo-toolkit
"$RUSTC" --edition=2021 kernel/xaga/tools/mtk-dtbo-toolkit/main.rs -o "$tool"

# 先产出未签名镜像（复用 dtbo 构建路径，不依赖外部模板）。
build() { bash kernel/xaga/scripts/gki-6.18-build.sh "$@"; }
build dtbo
unsigned=$OUT/dtbo/dtbo-unsigned.img

# 无模板时应明确失败，而不是静默产出无证书镜像。
if "$tool" sign "$unsigned" "$OUT/nope.img" --legacy 2>/dev/null; then
  echo "sign without template unexpectedly succeeded" >&2
  exit 1
fi

if [[ -z ${STOCK_DTBO:-} || ! -f ${STOCK_DTBO:-} ]]; then
  echo "SKIP signing checks: set STOCK_DTBO=<stock signed dtbo.img> to enable"
  echo "DTBO signing (unsigned-only) checks passed"
  exit 0
fi

# 1) 签名并对结果做假证书校验（legacy）。
"$tool" sign "$unsigned" "$OUT/signed.img" --template "$STOCK_DTBO" --legacy
"$tool" cert-verify "$OUT/signed.img"

# 2) 幂等：对已签镜像再签一次，应逐字节一致。
"$tool" sign "$OUT/signed.img" "$OUT/resigned.img" --legacy >/dev/null
cmp "$OUT/signed.img" "$OUT/resigned.img"

# 3) 篡改内容后 cert-verify 必须失败（内容与注入哈希不符）。
cp "$OUT/signed.img" "$OUT/tampered.img"
printf '\x01' | dd of="$OUT/tampered.img" bs=1 seek=40 conv=notrunc status=none
if "$tool" cert-verify "$OUT/tampered.img" 2>/dev/null; then
  echo "tampered signed DTBO accepted" >&2
  exit 1
fi

# 4) modern 模式也能签并自洽。
"$tool" sign "$unsigned" "$OUT/modern.img" --template "$STOCK_DTBO" --modern >/dev/null
"$tool" cert-verify "$OUT/modern.img"

# 5) 证书绕过的结构性断言：legacy CERT2 首 TLV 是 BIT STRING(0x03) 包裹，modern 首
#    TLV 是 0xA0 覆盖块；两者都有一条附加证书链。用 cert-verify -v 的判定做交叉核对。
check_bypass() { # $1=image $2=expected-mode
  local mode
  mode=$("$tool" cert-verify "$1" 2>/dev/null | sed -n 's/.*fake cert valid (\([a-z]*\).*/\1/p')
  [[ $mode == "$2" ]] || { echo "bypass mode mismatch on $1: got '$mode' want '$2'" >&2; exit 1; }
}
check_bypass "$OUT/signed.img" legacy
check_bypass "$OUT/modern.img" modern
python3 - "$OUT/signed.img" "$OUT/modern.img" <<'PY'
import struct, sys
def cert2_first_tlv(img):
    img = open(img, 'rb').read()
    total = struct.unpack_from('>I', img, 4)[0]
    off = (total + 3) & ~3
    end = min(total + 64, len(img))
    while off + 4 <= end and struct.unpack_from('<I', img, off)[0] != 0x58881688:
        off += 4
    # walk part headers to the CERT2 entry
    while off + 512 <= len(img):
        data_size = struct.unpack_from('<I', img, off + 4)[0]
        image_type = struct.unpack_from('<I', img, off + 60)[0]
        is_end = struct.unpack_from('<I', img, off + 64)[0]
        align = struct.unpack_from('<I', img, off + 68)[0] or 1
        data_off = off + 512
        if image_type == 0x02000002:  # IMAGE_TYPE_CERT2
            return img[data_off]  # first byte of CERT2 blob = first TLV tag
        off = data_off + ((data_size + align - 1) // align) * align
        if is_end:
            break
    raise SystemExit('CERT2 not found')
legacy_tag = cert2_first_tlv(sys.argv[1])
modern_tag = cert2_first_tlv(sys.argv[2])
assert legacy_tag == 0x03, f'legacy CERT2 first tag {legacy_tag:#x} != BIT STRING 0x03'
assert modern_tag == 0xA0, f'modern CERT2 first tag {modern_tag:#x} != 0xA0 override'
print('bypass layout OK: legacy=BIT STRING(0x03), modern=0xA0 override')
PY

echo "DTBO signing checks passed"
