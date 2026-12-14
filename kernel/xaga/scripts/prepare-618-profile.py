"""Preserve xaga's working board data and load order, inserting new ELF dependencies."""
import gzip
import json
from pathlib import Path
import runpy
import struct
import sys

# Modules loaded before vendor init sets up swap and /dev/flashlight permissions.
EARLY_INIT = ('zsmalloc', 'zram', 'mtk_battery_oc_throttling', 'mcupm_v3',
              'mtk_peak_power_budget', 'flashlight', 'ktd2687',
              'gf_spi_tee', 'fpc1022_tee', 'mdp_drv_mt6895', 'vdec-fmt',
              'soc_temp_lvts', 'pmic_temp', 'board_temp',
              'mi_thermal_interface', 'backlight_cooling', 'charger_cooling',
              'thermal_trace', 'md_cooling_all', 'dw9800v', 'camera_af_media',
              # Vendor init inserts gps_scp directly, so preload its provider.
              'connscp')


def expected_order(old_list, canonical_name, audit, normal):
    """Dependency-ordered 6.18 stage1 load order for one manifest.

    Seed from the BASE image's list (minus gzvm_hooks), union in every module from
    the authoritative current-source list that exists in the audited pool, then
    append the early-init set for the normal manifest. Shared with
    verify-618-images.py so the expected set cannot drift from what is produced.
    """
    order = []

    def add(mod, chain=()):
        if mod == 'gzvm_hooks':
            if chain:
                raise ValueError(f'Excluded dependency: {chain} -> {mod}')
            return
        if mod in chain:
            raise ValueError(chain)
        if mod + '.ko' in order:
            return
        # Claim the Xaga SCP IPI before sensorhub installs its fallback.
        if mod == 'sensorhub' and normal and 'elliptic' in audit['dependencies']:
            add('elliptic', chain + (mod,))
        for dep in audit['dependencies'][mod]:
            add(dep, chain + (mod,))
        order.append(mod + '.ko')
        # Xiaomi batterysecret needs port0/data_role before PD authentication.
        if normal and mod == 'mtk_pd_adapter' and 'rt_pd_manager' in audit['dependencies']:
            add('rt_pd_manager')
        # Older Xaga manifests omitted the keypad. Keep the tested PMIC/keypad
        # pair together without reordering other BASE entries or ELF dependencies.
        if mod == 'mtk-pmic-keys-vendor' and 'mtk-kpd' in audit['dependencies']:
            add('mtk-kpd')

    for f in old_list:
        add(f.removesuffix('.ko'))
    canonical = Path(__file__).with_name(canonical_name)
    for line in canonical.read_text().splitlines():
        mod = line.strip().removesuffix('.ko')
        if mod and mod in audit['dependencies']:
            add(mod)
    if normal:
        for module in EARLY_INIT:
            add(module)
    return order


def main():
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
    files = {n.decode().removeprefix('./'): d for n, _, d, _ in entries(gzip.decompress(img[page:page + size]))}
    for name in ['modules.load', 'modules.load.recovery']:
        old = files['lib/modules/' + name].decode().splitlines()
        normal = name == 'modules.load'
        canonical_name = 'modules-load-normal.txt' if normal else 'modules-load-recovery.txt'
        order = expected_order(old, canonical_name, audit, normal)
        print(name, len(order), 'added', set(order) - set(old), 'removed', set(old) - set(order))
        (out / 'pool618' / name).write_text('\n'.join(order) + '\n')
    pool = out / 'pool618'
    write_metadata = runpy.run_path(str(Path(__file__).with_name('package-tested-images.py')))['write_metadata']
    write_metadata(pool, sorted(pool.glob('*.ko')), audit)
    # Keep early init on the tested explicit list. Runtime vendor_dlkm retains
    # modinfo softdeps, which can pull deferred modules into first-stage init.
    if files['lib/modules/modules.softdep']:
        raise ValueError('Unexpected early softdep policy in base image')
    (pool / 'modules.softdep').write_bytes(b'')


if __name__ == '__main__':
    main()
