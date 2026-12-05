#!/bin/bash
# Build the ACK core with vendor Kconfig declarations, without vendor C flags.
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
source "$WS/kernel/xaga/scripts/toolchain.sh"
bash "$WS/kernel/xaga/scripts/gki-reference.sh" verify-source
export OUT=${OUT:-$WS/out/gki-device}
REFERENCE=${REFERENCE:-$WS/out/gki-reference}
unset KCFLAGS KCPPFLAGS KBUILD_EXTRA_SYMBOLS KBUILD_EXTMOD KBUILD_MODPOST_WARN
bash "$WS/kernel/xaga/scripts/gki-device-config.sh"
if [ -f "$OUT/vmlinux" ] && [ "$(cat "$OUT/.xaga-gki-tools" 2>/dev/null || true)" != "$XAGA_TOOLCHAIN_ID" ]; then
  make -C "$WS/kernel-6.12" O="$OUT" ARCH=arm64 "LLVM=$LLVM" clean
fi
KCONFIG_EXT_PREFIX="$WS/kernel/kernel_device_modules-6.12/" \
make -C "$WS/kernel-6.12" O="$OUT" ARCH=arm64 "LLVM=$LLVM" \
  "RUSTC=$RUSTC" "BINDGEN=$BINDGEN" -j"${JOBS:-16}" Image modules
printf '%s\n' "$XAGA_TOOLCHAIN_ID" > "$OUT/.xaga-gki-tools"
python3 - "$REFERENCE/Module.symvers" "$OUT/Module.symvers" <<'PY'
import json
from pathlib import Path
import sys

def core(path):
    return {f[1]: f[0] for line in path.read_text().splitlines()
            if len(f := line.split()) >= 3 and f[2] == 'vmlinux'}
a_path, b_path = map(Path, sys.argv[1:])
a, b = core(a_path), core(b_path)
if not a or not b:
    raise SystemExit('Missing core symbol CRCs')
missing = sorted(a.keys() - b.keys())
changed = {s: {'reference': a[s], 'device': b[s]}
           for s in a.keys() & b.keys() if a[s] != b[s]}
report = {'reference_exports': len(a), 'device_exports': len(b),
          'missing': missing, 'changed': changed}
(b_path.parent / 'core-crc-audit.json').write_text(json.dumps(report, indent=2) + '\n')
print(f'Core CRC check: {len(a)} reference exports, {len(missing)} missing, {len(changed)} changed')
if missing or changed:
    raise SystemExit('Device configuration changed the core KMI')
PY
