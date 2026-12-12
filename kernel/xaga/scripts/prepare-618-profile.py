"""Preserve xaga's working board data and load order, inserting new ELF dependencies."""
import gzip
import json
from pathlib import Path
import runpy
import struct
import sys

base, out = map(Path, sys.argv[1:])
audit = json.loads((out / 'audit618.json').read_text())
if audit['errors'] or len(audit['vermagic']) != 1:
    raise ValueError('Invalid module pool')
img = (base / 'vendor_boot.img').read_bytes()
page, _, _, size = struct.unpack_from('<4I', img, 12)
dt = img[page + (size + page - 1) // page * page:]
magic, _, _, _, count, off = struct.unpack_from('>6I', dt)
if magic != 0xd7b7ab1e or count != 1:
    raise ValueError('Expected one xaga DTB')
length, start = struct.unpack_from('>II', dt, off)
(out / 'xaga.dtb').write_bytes(dt[start:start + length])
entries = runpy.run_path(str(Path(__file__).with_name('pack-gki-vendor-boot.py')))['entries']
files = {n.decode().removeprefix('./'): d for n, _, d, _ in entries(gzip.decompress(img[page:page+size]))}
for name in ['modules.load', 'modules.load.recovery']:
    old = files['lib/modules/' + name].decode().splitlines()
    order = []
    def add(mod, chain=()):
        if mod in chain:
            raise ValueError(chain)
        if mod + '.ko' in order:
            return
        for dep in audit['dependencies'][mod]:
            add(dep, chain + (mod,))
        order.append(mod + '.ko')
    for f in old:
        if f != 'gzvm_hooks.ko':
            add(f.removesuffix('.ko'))
    if name == 'modules.load':
        # Load before vendor init sets up swap and /dev/flashlight permissions.
        for module in ('zsmalloc', 'zram', 'mtk_battery_oc_throttling', 'mcupm_v3',
                       'mtk_peak_power_budget', 'flashlight', 'ktd2687',
                       'gf_spi_tee', 'fpc1022_tee', 'mdp_drv_mt6895', 'vdec-fmt',
                       'soc_temp_lvts', 'pmic_temp', 'board_temp',
                       'mi_thermal_interface', 'backlight_cooling', 'charger_cooling',
                       'thermal_trace', 'md_cooling_all', 'dw9800v', 'camera_af_media'):
            add(module)
    print(name, len(order), 'added', set(order)-set(old), 'removed', set(old)-set(order))
    (out / 'pool618' / name).write_text('\n'.join(order) + '\n')
pool = out / 'pool618'
write_metadata = runpy.run_path(str(Path(__file__).with_name('package-tested-images.py')))['write_metadata']
write_metadata(pool, sorted(pool.glob('*.ko')), audit)
# Keep early init on the tested explicit list. Runtime vendor_dlkm retains
# modinfo softdeps, which can pull deferred modules into first-stage init.
if files['lib/modules/modules.softdep']:
    raise ValueError('Unexpected early softdep policy in base image')
(pool / 'modules.softdep').write_bytes(b'')
