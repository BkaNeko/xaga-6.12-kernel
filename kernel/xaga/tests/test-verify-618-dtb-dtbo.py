#!/usr/bin/env python3
"""Unit tests for verify-618-images.py's DTB/DTBO checks (rebuilt vs copy mode).

Exercises check_dtb_dtbo directly with a stubbed vendor_boot extractor so the
logic can be tested without a full four-image package. Covers the build-consistency
regressions the review flagged:
  - dtbo-rebuilt must not require byte-equality with BASE (structure+cert instead)
  - a rebuilt base DTB must match --expect-dtb; a stale BASE DTB must be rejected
  - copy mode must still enforce byte-equality
"""
import importlib.util
import struct
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
V = HERE.parent / 'scripts' / 'verify-618-images.py'
spec = importlib.util.spec_from_file_location('verify618', V)
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

failures = []


def expect_ok(fn, label):
    try:
        fn()
    except Exception as e:  # noqa: BLE001
        failures.append(f'{label}: unexpected failure: {e}')


def expect_fail(fn, label):
    try:
        fn()
    except ValueError:
        return
    except Exception as e:  # noqa: BLE001
        failures.append(f'{label}: wrong error type: {e}')
        return
    failures.append(f'{label}: expected ValueError, got success')


def make_dt_table(dtb_bytes):
    """Build a page_size-2048 DT table exactly like mkdtimg.py create."""
    import tempfile, subprocess
    with tempfile.NamedTemporaryFile(suffix='.dtb', delete=False) as f:
        f.write(dtb_bytes)
        p = Path(f.name)
    try:
        return m.build_dt_table(p)
    finally:
        p.unlink()


def fake_dtbo(signed):
    """A minimal DT table; if signed, append an aligned part_hdr (magic 0x58881688)."""
    total = 64
    body = bytearray(total)
    struct.pack_into('>I', body, 0, 0xd7b7ab1e)
    struct.pack_into('>I', body, 4, total)
    struct.pack_into('>I', body, 8, 32)
    struct.pack_into('>I', body, 12, 32)
    struct.pack_into('>I', body, 16, 1)
    struct.pack_into('>I', body, 24, 2048)
    if signed:
        chain = (total + 15) & ~15  # total_size rounds to 16 in the signer
        body.extend(b'\0' * (chain - total))
        struct.pack_into('>I', body, 4, chain)
        body.extend(struct.pack('<I', 0x58881688))  # cert chain magic
        body.extend(b'\0' * 64)
    return bytes(body)


def setup(base_dir, dest_dir, base_dtb, dest_dt_table, base_dtbo, dest_dtbo):
    for d in (base_dir, dest_dir):
        d.mkdir(parents=True, exist_ok=True)
    (base_dir / 'dtbo.img').write_bytes(base_dtbo)
    (dest_dir / 'dtbo.img').write_bytes(dest_dtbo)
    # vendor stubs: (dt_table, files, cmdline)
    vmap = {
        str(base_dir): (make_dt_table(base_dtb), {}, b'console=ttyMSM0'),
        str(dest_dir): (dest_dt_table, {}, b'console=ttyMSM0'),
    }
    def vendor_fn(path):
        return vmap[str(Path(path))]
    return vendor_fn


def main():
    import tempfile
    # Valid FDT magic so mkdtimg.py accepts the blob; the trailing bytes make each
    # variant distinct so table comparisons are meaningful.
    def fdt(tag):
        payload = tag * 48
        total = 8 + len(payload)  # magic(4)+totalsize(4)+payload; totalsize must equal file size
        return struct.pack('>II', 0xd00dfeed, total) + payload
    DTB_A = fdt(b'\xaa' * 2)
    DTB_B = fdt(b'\xbb' * 2)
    with tempfile.TemporaryDirectory() as td:
        td = Path(td)
        base = td / 'base'
        dest = td / 'dest'
        # Case 1: copy mode, byte-identical dtbo + identical DTB -> PASS.
        dbo = fake_dtbo(signed=False)
        vf = setup(base, dest, DTB_A, make_dt_table(DTB_A), dbo, dbo)
        expect_ok(lambda: m.check_dtb_dtbo(base, dest, vf), 'copy mode identical')

        # Case 2: copy mode, dtbo differs -> must FAIL.
        vf = setup(base, dest, DTB_A, make_dt_table(DTB_A), dbo, fake_dtbo(signed=True))
        expect_fail(lambda: m.check_dtb_dtbo(base, dest, vf), 'copy mode dtbo differs')

        # Case 3: rebuilt mode (dtbo-rebuilt), signed dtbo differs from base -> PASS.
        signed = fake_dtbo(signed=True)
        vf = setup(base, dest, DTB_A, make_dt_table(DTB_A), dbo, signed)
        expect_ok(lambda: m.check_dtb_dtbo(base, dest, vf, dtbo_rebuilt=True),
                  'rebuilt dtbo accepted structurally')

        # Case 4: rebuilt mode, dtbo missing cert chain -> must FAIL.
        vf = setup(base, dest, DTB_A, make_dt_table(DTB_A), dbo, fake_dtbo(signed=False))
        expect_fail(lambda: m.check_dtb_dtbo(base, dest, vf, dtbo_rebuilt=True),
                    'rebuilt dtbo w/o cert chain rejected')

        # Case 5: rebuilt base DTB matches --expect-dtb -> PASS.
        dtb_b = td / 'fresh_base.dtb'
        dtb_b.write_bytes(DTB_B)
        vf = setup(base, dest, DTB_A, make_dt_table(DTB_B), dbo, signed)
        expect_ok(lambda: m.check_dtb_dtbo(base, dest, vf, dtbo_rebuilt=True, expect_dtb=dtb_b),
                  'rebuilt base DTB matches expect-dtb')

        # Case 6: stale base DTB (dest carries old DTB_A) but expect fresh DTB_B -> FAIL.
        vf = setup(base, dest, DTB_A, make_dt_table(DTB_A), dbo, signed)
        expect_fail(lambda: m.check_dtb_dtbo(base, dest, vf, dtbo_rebuilt=True, expect_dtb=dtb_b),
                    'stale base DTB rejected against expect-dtb')

        # Case 7: cmdline changed -> FAIL in any mode.
        (dest / 'dtbo.img').write_bytes(signed)
        vf = setup(base, dest, DTB_A, make_dt_table(DTB_A), dbo, signed)
        orig = vf
        def vf_cmdline(path):
            dt, files, cmd = orig(path)
            return dt, files, (b'different' if str(Path(path)) == str(dest) else cmd)
        expect_fail(lambda: m.check_dtb_dtbo(base, dest, vf_cmdline, dtbo_rebuilt=True),
                    'cmdline change rejected')

    if failures:
        for f in failures:
            print('FAIL:', f)
        print(f'{len(failures)} check(s) failed')
        return 1
    print('verify-618 DTB/DTBO unit checks passed')
    return 0


if __name__ == '__main__':
    sys.exit(main())
