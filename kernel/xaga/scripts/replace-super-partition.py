#!/usr/bin/env python3
"""Replace one contiguous partition in a raw super image without relocating others."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess


def sha(data):
    return hashlib.sha256(data).digest()


def metadata(path):
    with path.open('rb') as f:
        f.seek(4096)
        geometry = f.read(4096)
        magic, size = struct.unpack_from('<II', geometry)
        assert magic == 0x616c4467 and size == 52, 'expected raw LP super geometry'
        checked = bytearray(geometry[:size])
        checked[8:40] = bytes(32)
        assert sha(checked) == geometry[8:40], 'geometry checksum mismatch'
        maximum, slots, blocksize = struct.unpack_from('<III', geometry, 40)
        f.seek(8192)
        assert f.read(4096) == geometry, 'primary/backup geometry differ'
        copies = []
        for index in range(slots * 2):
            offset = 12288 + index * maximum
            f.seek(offset)
            first = f.read(256)
            magic, major, minor, header_size = struct.unpack_from('<IHHI', first)
            assert magic == 0x414c5030 and major == 10, 'unsupported LP metadata'
            assert 128 <= header_size <= maximum
            f.seek(offset)
            header = bytearray(f.read(header_size))
            checked = bytearray(header)
            checked[12:44] = bytes(32)
            assert sha(checked) == header[12:44], 'metadata header checksum mismatch'
            table_size = struct.unpack_from('<I', header, 44)[0]
            assert header_size + table_size <= maximum
            tables = bytearray(f.read(table_size))
            assert sha(tables) == header[48:80], 'metadata tables checksum mismatch'
            desc = [struct.unpack_from('<III', header, 80 + i * 12) for i in range(4)]
            assert [d[2] for d in desc] == [52, 24, 48, 64]
            for start, count, width in desc:
                assert start + count * width <= len(tables)
            parts, extents, groups, devices = [], [], [], []
            for i in range(desc[1][1]):
                extents.append(struct.unpack_from('<QIQI', tables, desc[1][0] + i * 24))
            for i in range(desc[0][1]):
                name, attrs, first_extent, count, group = struct.unpack_from(
                    '<36sIIII', tables, desc[0][0] + i * 52)
                assert first_extent + count <= len(extents)
                parts.append(dict(name=name.rstrip(b'\0').decode(), attrs=attrs,
                                  first_extent=first_extent, extent_count=count, group=group,
                                  size=sum(e[0] for e in extents[first_extent:first_extent + count]) * 512))
            for i in range(desc[2][1]):
                name, flags, limit = struct.unpack_from('<36sIQ', tables, desc[2][0] + i * 48)
                groups.append(dict(name=name.rstrip(b'\0').decode(), flags=flags, limit=limit))
            for i in range(desc[3][1]):
                first_sector, alignment, alignment_offset, device_size, name, flags = struct.unpack_from(
                    '<QIIQ36sI', tables, desc[3][0] + i * 64)
                devices.append(dict(first_sector=first_sector, alignment=alignment,
                                    alignment_offset=alignment_offset, size=device_size,
                                    name=name.rstrip(b'\0').decode(), flags=flags))
            copies.append(dict(index=index, offset=offset, header=header, tables=tables,
                               desc=desc, partitions=parts, extents=extents, groups=groups,
                               devices=devices))
        assert copies and all(c['tables'] == copies[0]['tables'] and
                              c['header'] == copies[0]['header'] for c in copies), \
            'metadata slots differ; snapshot/slot reconciliation is required'
        return copies, blocksize


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--super', dest='source', type=Path, required=True)
    p.add_argument('--partition', required=True)
    p.add_argument('--image', type=Path, required=True)
    p.add_argument('--partition-size', type=int, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--report', type=Path, required=True)
    a = p.parse_args()
    if a.output.exists() or a.output.resolve() == a.source.resolve():
        p.error('output must be a new file distinct from the source')
    before_stat = a.source.stat()
    copies, blocksize = metadata(a.source)
    first = copies[0]
    assert len(first['devices']) == 1, 'multiple super devices are unsupported'
    target = next(part for part in first['partitions'] if part['name'] == a.partition)
    assert target['extent_count'] == 1, 'target must have exactly one existing extent'
    extent_index = target['first_extent']
    old_sectors, kind, sector, device = first['extents'][extent_index]
    assert kind == 0 and device == 0, 'target must be a linear extent on the primary device'
    size = a.partition_size
    assert size >= target['size'] and size >= a.image.stat().st_size and size % blocksize == 0
    start, end = sector * 512, sector * 512 + size
    assert sector >= first['devices'][0]['first_sector']
    assert end <= first['devices'][0]['size'] <= before_stat.st_size
    for i, (length, target_type, target_sector, target_device) in enumerate(first['extents']):
        if i == extent_index:
            continue
        assert target_type == 0 and target_device == 0, 'unsupported non-linear extent'
        assert end <= target_sector * 512 or start >= (target_sector + length) * 512, \
            'expanded target would overlap another logical partition'
    group = first['groups'][target['group']]
    usage = sum(part['size'] for part in first['partitions'] if part['group'] == target['group'])
    assert not group['limit'] or usage - target['size'] + size <= group['limit'], 'group size exceeded'
    print('Validated free space; copying original super to a separate candidate.', flush=True)
    subprocess.run(['cp', '--reflink=auto', '--sparse=always', '--', str(a.source), str(a.output)], check=True)
    assert a.output.stat().st_ino != before_stat.st_ino, 'candidate must not share the source inode'
    changed_ranges = [(start, end)]
    payload_hash = hashlib.sha256()
    with a.output.open('r+b') as out, a.image.open('rb') as payload:
        out.seek(start)
        remaining = size
        while data := payload.read(4 * 1024 * 1024):
            out.write(data)
            payload_hash.update(data)
            remaining -= len(data)
        while remaining:
            count = min(remaining, 4 * 1024 * 1024)
            out.write(bytes(count))
            remaining -= count
        for copy in copies:
            tables, header = copy['tables'], copy['header']
            struct.pack_into('<Q', tables, copy['desc'][1][0] + extent_index * 24, size // 512)
            header[48:80] = sha(tables)
            header[12:44] = bytes(32)
            header[12:44] = sha(header)
            out.seek(copy['offset'])
            out.write(header)
            out.write(tables)
            changed_ranges.append((copy['offset'], copy['offset'] + len(header) + len(tables)))
        out.flush()
        import os
        os.fsync(out.fileno())
    after, _ = metadata(a.output)
    for copy in after:
        actual = next(part for part in copy['partitions'] if part['name'] == a.partition)
        assert actual['size'] == size
        assert [part for part in copy['partitions'] if part['name'] != a.partition] == \
            [part for part in first['partitions'] if part['name'] != a.partition]
    print('Checking all bytes outside the target and metadata against the original.', flush=True)
    original_hash, output_hash = hashlib.sha256(), hashlib.sha256()
    offset = 0
    with a.source.open('rb') as original, a.output.open('rb') as output:
        while old := original.read(4 * 1024 * 1024):
            new = output.read(len(old))
            assert len(new) == len(old)
            original_hash.update(old)
            output_hash.update(new)
            exclusions = sorted((max(lo, offset) - offset, min(hi, offset + len(old)) - offset)
                                for lo, hi in changed_ranges if lo < offset + len(old) and hi > offset)
            cursor = 0
            for lo, hi in exclusions:
                assert old[cursor:lo] == new[cursor:lo], f'unexpected change at {offset + cursor}'
                cursor = hi
            assert old[cursor:] == new[cursor:], f'unexpected change at {offset + cursor}'
            offset += len(old)
        assert not output.read(1) and offset == before_stat.st_size
    current_stat = a.source.stat()
    assert (current_stat.st_ino, current_stat.st_size, current_stat.st_mtime_ns) == \
        (before_stat.st_ino, before_stat.st_size, before_stat.st_mtime_ns), 'source changed during replacement'
    report = dict(source=str(a.source.resolve()), output=str(a.output.resolve()), partition=a.partition,
                  source_sha256=original_hash.hexdigest(), output_sha256=output_hash.hexdigest(),
                  replacement_image_sha256=payload_hash.hexdigest(),
                  super_file_bytes=offset, declared_super_device_bytes=first['devices'][0]['size'],
                  original_partition_bytes=target['size'], replacement_partition_bytes=size,
                  target_offset_bytes=start, metadata_copies_updated=len(copies),
                  all_metadata_checksums_valid=True, unchanged_bytes_outside_target_and_metadata=True,
                  all_other_partition_entries_unchanged=True, flash_test_performed=False)
    a.report.write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
