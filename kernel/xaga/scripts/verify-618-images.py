"""Verify release-specific invariants after packing Xaga's four images."""
import gzip
import hashlib
import json
from pathlib import Path
import runpy
import struct
import subprocess
import sys

base, out, dest = map(Path, sys.argv[1:])
entries = runpy.run_path(str(Path(__file__).with_name('pack-gki-vendor-boot.py')))['entries']


def check(ok, message):
    if not ok:
        raise ValueError(message)


def u32(data, off):
    return struct.unpack_from('<I', data, off)[0]


def align(n):
    return (n + 4095) & ~4095


def vendor(path):
    data = (path / 'vendor_boot.img').read_bytes()
    check(len(data) == 67108864 and u32(data, 12) == 4096, 'vendor_boot geometry')
    size = u32(data, 24)
    start = 4096 + align(size)
    dt = data[start:start + u32(data, 2100)]
    files = {n: d for n, _, d, _ in entries(gzip.decompress(data[4096:4096 + size]))}
    return dt, files, data[28:2076]


boot = (dest / 'boot.img').read_bytes()
check(len(boot) == 67108864, 'boot geometry')
size = u32(boot, 8)
check(gzip.decompress(boot[4096:4096 + size]) == (out / 'arch/arm64/boot/Image').read_bytes(), 'Image')
pos = 4096 + align(size)
ramdisk = subprocess.check_output(['lz4', '-dc'], input=boot[pos:pos + u32(boot, 12)])
init = {n: d for n, _, d, _ in entries(ramdisk)}
check(not any(b'ksu' in n or b'kernelsu' in n for n in init), 'unexpected KSU')
old_dt, old, old_cmd = vendor(base)
dt, files, cmd = vendor(dest)
check(dt == old_dt and cmd == old_cmd, 'DTB table or cmdline')
check((base / 'dtbo.img').read_bytes() == (dest / 'dtbo.img').read_bytes(), 'DTBO')
for key in (b'lib/modules/modules.load', b'lib/modules/modules.load.recovery'):
    expected = [n for n in old[key].splitlines() if n != b'gzvm_hooks.ko']
    if key == b'lib/modules/modules.load':
        for name in (b'zsmalloc', b'zram', b'mtk_battery_oc_throttling', b'mcupm_v3',
                     b'mtk_peak_power_budget', b'flashlight', b'ktd2687',
                     b'gf_spi_tee', b'fpc1022_tee', b'mdp_drv_mt6895', b'vdec-fmt',
                     b'soc_temp_lvts', b'pmic_temp', b'board_temp',
                     b'mi_thermal_interface', b'backlight_cooling', b'charger_cooling',
                     b'thermal_trace', b'md_cooling_all', b'dw9800v', b'camera_af_media'):
            if name + b'.ko' not in expected:
                expected.append(name + b'.ko')
    check(files[key].splitlines() == expected, key)
hashes = json.loads((dest / 'module-sha256.json').read_text())
inventory = Path(__file__).with_name('modules-6.18.txt').read_text().splitlines()
check(set(hashes) == set(inventory) and len(hashes) == 474, 'module inventory')
for name, digest in hashes.items():
    check(hashlib.sha256(files[b'lib/modules/' + name.encode()]).hexdigest() == digest, name)
check((dest / 'vendor_dlkm.img').stat().st_size <= 41943040, 'vendor_dlkm too large')
print('Verified kernel, ramdisk, DTB table, DTBO, command line, load order, module hashes and sizes')
