#!/bin/bash
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$WS"
export XAGA_KERNEL_SERIES=6.18
export KERNEL_SRC=$WS/kernel-6.18
export REFERENCE=$WS/out/gki-reference-6.18
export OUT=${OUT:-$WS/out/gki-device-6.18}
source "$WS/kernel/xaga/scripts/toolchain.sh"
if [ "$(git -C "$KERNEL_SRC" rev-parse HEAD)" != 58e1a36bc54cdd07a88ad6196c92340ba2797a9f ]; then
  echo 'Expected pinned android17-6.18 revision 58e1a36bc54c' >&2
  exit 1
fi
audit_core() {
python3 - "$REFERENCE/Module.symvers" "$OUT/Module.symvers" "$KERNEL_SRC/gki/aarch64/abi.stg" <<'PY'
import json
from pathlib import Path
import sys

def core(path):
    return {f[1]: f[0] for line in path.read_text().splitlines()
            if len(f := line.split()) >= 3 and f[2] == 'vmlinux'}
a_path, b_path, stg = map(Path, sys.argv[1:])
a, b = core(a_path), core(b_path)
if not a or not b:
    raise SystemExit('Missing core symbol CRCs')
missing = sorted(a.keys() - b.keys())
changed = {s: {'reference': a[s], 'device': b[s]}
           for s in a.keys() & b.keys() if a[s] != b[s]}
import re
official = {}
for block in re.findall(r'^elf_symbol \{([^}]+)\}', stg.read_text(), re.M):
    crc = re.search(r'crc: (0x[0-9a-f]+)', block)
    if crc:
        official[re.search(r'name: "([^"]+)"', block)[1]] = int(crc[1], 16)
all_exports = {f[1]: int(f[0], 16) for line in b_path.read_text().splitlines() if len(f := line.split()) >= 3}
bad = sorted(n for n, crc in official.items() if all_exports.get(n) != crc)
print(f'ACK CRC check: {len(official)} symbols, {len(bad)} mismatches')
if len(official) != 10061 or bad:
    raise SystemExit(f'Unexpected pinned ACK CRC set: {bad[:10]}')
report = {'ack_crc_count': len(official),'reference_exports': len(a), 'device_exports': len(b),
          'missing': missing, 'changed': changed}
(b_path.parent / 'core-crc-audit.json').write_text(json.dumps(report, indent=2) + '\n')
print(f'Core CRC check: {len(a)} reference exports, {len(missing)} missing, {len(changed)} changed')
if missing or changed:
    raise SystemExit('Device configuration changed the core KMI')
PY
}
case "${1:-device}" in
  reference)
    make -C "$KERNEL_SRC" O="$REFERENCE" ARCH=arm64 "LLVM=$LLVM" "RUSTC=$RUSTC" "BINDGEN=$BINDGEN" gki_defconfig
    make -C "$KERNEL_SRC" O="$REFERENCE" ARCH=arm64 "LLVM=$LLVM" "RUSTC=$RUSTC" "BINDGEN=$BINDGEN" -j"${JOBS:-12}" Image modules
    ;;
  device)
    bash "$WS/kernel/xaga/scripts/gki-device-config.sh"
    KCONFIG_EXT_PREFIX="$WS/kernel/kernel_device_modules-6.12/" \
      make -C "$KERNEL_SRC" O="$OUT" ARCH=arm64 "LLVM=$LLVM" "RUSTC=$RUSTC" "BINDGEN=$BINDGEN" -j"${JOBS:-12}" Image modules
    printf '%s\n' "$XAGA_TOOLCHAIN_ID" > "$OUT/.xaga-gki-tools"
    ;;
  dtbo|dtbo-verify|dtbo-sign) bash "$WS/kernel/xaga/scripts/618-dtbo.sh" "$@" ;;
  audit) audit_core ;;
  external|package) audit_core; bash "$WS/kernel/xaga/scripts/618-$1.sh" ;;
  vendor)
    audit_core
    export LOG_DIR=${LOG_DIR:-$WS/logs/vendor-6.18}
    bash "$WS/kernel/xaga/scripts/build-vendor.sh"
    ;;
  *) echo "Usage: $0 [reference|device|audit|vendor|external|dtbo|dtbo-verify|dtbo-sign|package]" >&2; exit 2 ;;
esac
