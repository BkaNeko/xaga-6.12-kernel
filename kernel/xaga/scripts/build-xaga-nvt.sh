#!/bin/bash
set -euo pipefail
WS=$(cd "$(dirname "$0")/../../.." && pwd)
export XAGA_KERNEL_SERIES=6.18 KERNEL_SRC=$WS/kernel-6.18
export OUT=${OUT:-$WS/out/gki-device-6.18}
export XAGA_NVT_HEADER=$OUT/xaga-nvt-fw02.h
python3 - "${1:?path to novatek_nt36672e_l16_fw02.bin}" "$XAGA_NVT_HEADER" <<'PY'
import hashlib,sys,pathlib
data=pathlib.Path(sys.argv[1]).read_bytes()
if hashlib.sha256(data).hexdigest() != 'd5023996f2e271c23512f2cd7becb9c3972e5be51f8fc23066cf0c4f0ce00be0':
    raise SystemExit('Expected Xaga L16 FW02 from OS4.0.5.0')
with open(sys.argv[2],'w') as out:
    print('#define XAGA_NVT_FW02 1\nstatic const unsigned char xaga_nvt_data[] = {',file=out)
    for i in range(0,len(data),16):
        print(','.join(map(str,data[i:i+16]))+',',file=out)
    print('};',file=out)
PY
bash "$WS/kernel/xaga/scripts/build-vendor-one.sh" drivers/input/touchscreen/NT36672C
