"""Verify release-specific invariants after packing Xaga's four images."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import runpy
import struct
import subprocess
import sys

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


def build_dt_table(dtb_path, mkdtimg=Path(__file__).with_name('mkdtimg.py')):
    """Build the same DT table that pack-gki-vendor-boot.py embeds (page_size 2048)."""
    import tempfile
    with tempfile.TemporaryDirectory(prefix='xaga-expect-dtb-') as td:
        table = Path(td) / 'dtb.table'
        subprocess.run([sys.executable, str(mkdtimg), 'create', '-o', str(table),
                        '--page_size', '2048', str(dtb_path)], check=True)
        return table.read_bytes()


def check_dtb_dtbo(base, dest, vendor_fn, dtbo_rebuilt=False, expect_dtb=None):
    """Validate vendor_boot base DTB and dtbo.img.

    ``vendor_fn(path) -> (dt_table, files, cmdline)`` extracts the vendor_boot DT
    table/members. Kept side-effect free so it can be unit-tested in isolation.
    """
    old_dt, _, old_cmd = vendor_fn(base)
    dt, _, cmd = vendor_fn(dest)
    check(cmd == old_cmd, 'vendor command line')
    if expect_dtb is not None:
        # Rebuilt base DTB: the embedded DT table must equal a fresh table built
        # from --expect-dtb, i.e. vendor_boot carries the current-source base DTB
        # (paired with the freshly rebuilt overlay), not the stale BASE DTB.
        check(Path(expect_dtb).is_file(), 'expected base DTB missing')
        check(dt == build_dt_table(expect_dtb), 'rebuilt base DTB does not match vendor_boot DT table')
    else:
        check(dt == old_dt, 'DTB table')
    if dtbo_rebuilt:
        # A rebuilt/signed DTBO intentionally differs from BASE byte-for-byte;
        # assert it is still a valid Android DT table with an appended cert chain
        # rather than the stale byte-equality check.
        dtbo = (dest / 'dtbo.img').read_bytes()
        check(len(dtbo) >= 32 and struct.unpack_from('>I', dtbo)[0] == 0xd7b7ab1e,
              'rebuilt DTBO is not an Android DT table')
        total = struct.unpack_from('>I', dtbo, 4)[0]
        check(32 <= total <= len(dtbo), 'rebuilt DTBO bad total_size')
        # The cert chain begins after total_size, 4-byte aligned, magic 0x58881688.
        off = (total + 3) & ~3
        end = min(total + 64, len(dtbo))
        while off + 4 <= end and struct.unpack_from('<I', dtbo, off)[0] != 0x58881688:
            off += 4
        check(off + 4 <= end, 'rebuilt DTBO has no appended cert chain (expected signed image)')
    else:
        check((base / 'dtbo.img').read_bytes() == (dest / 'dtbo.img').read_bytes(), 'DTBO')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('base', type=Path)
    p.add_argument('out', type=Path)
    p.add_argument('dest', type=Path)
    p.add_argument('--dtbo-rebuilt', action='store_true',
                   help='dtbo.img was repacked/signed from source; verify by structure+cert, not byte-equality')
    p.add_argument('--expect-dtb', type=Path,
                   help='freshly built base DTB that vendor_boot must contain (implies rebuilt DTB)')
    a = p.parse_args()
    base, out, dest = a.base, a.out, a.dest

    boot = (dest / 'boot.img').read_bytes()
    check(len(boot) == 67108864, 'boot geometry')
    with (dest / 'vendor_boot.img').open('rb') as f:
        vh = f.read(2128)
    combined = align(u32(boot, 12)) + align(u32(vh, 24)) + align(u32(vh, 2124) + 20)
    check(combined <= 64 << 20, f'combined ramdisk budget exceeded: {combined}')
    size = u32(boot, 8)
    check(gzip.decompress(boot[4096:4096 + size]) == (out / 'arch/arm64/boot/Image').read_bytes(), 'Image')
    pos = 4096 + align(size)
    ramdisk = subprocess.check_output(['lz4', '-dc'], input=boot[pos:pos + u32(boot, 12)])
    init = {n: d for n, _, d, _ in entries(ramdisk)}
    check(not any(b'ksu' in n or b'kernelsu' in n for n in init), 'unexpected KSU')
    check_dtb_dtbo(base, dest, vendor, dtbo_rebuilt=a.dtbo_rebuilt, expect_dtb=a.expect_dtb)
    old_dt, old, old_cmd = vendor(base)
    dt, files, cmd = vendor(dest)
    # Expected stage1 load order: reuse prepare-618-profile.expected_order so the
    # check cannot drift from what the packer actually produced (this is what keeps
    # additions such as mtk-kpd.ko, needed for volume-down, in sync).
    prep = runpy.run_path(str(Path(__file__).with_name('prepare-618-profile.py')))
    audit = json.loads((dest / 'audit618.json').read_text())
    for key, normal, canonical in (
            (b'lib/modules/modules.load', True, 'modules-load-normal.txt'),
            (b'lib/modules/modules.load.recovery', False, 'modules-load-recovery.txt')):
        old_list = [n.decode() for n in old[key].splitlines()]
        expected = [n.encode() for n in prep['expected_order'](old_list, canonical, audit, normal)]
        check(files[key].splitlines() == expected, key)
    hashes = json.loads((dest / 'module-sha256.json').read_text())
    inventory = Path(__file__).with_name('modules-6.18.txt').read_text().splitlines()
    check(set(hashes) == set(inventory) and len(hashes) == 480, 'module inventory')
    for name, digest in hashes.items():
        check(hashlib.sha256(files[b'lib/modules/' + name.encode()]).hexdigest() == digest, name)
    check((dest / 'vendor_dlkm.img').stat().st_size <= 41943040, 'vendor_dlkm too large')
    print('Verified kernel, ramdisk, DTB table, DTBO, command line, load order, module hashes and sizes')


if __name__ == '__main__':
    main()
