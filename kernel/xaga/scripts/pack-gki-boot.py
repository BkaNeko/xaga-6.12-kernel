#!/usr/bin/env python3
"""Replace the kernel slot in an xaga stock boot v4 image."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import struct
import subprocess


def digest(data):
    return hashlib.sha256(data).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stock', type=Path, required=True)
    parser.add_argument('--kernel', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--resize-kernel-slot', action='store_true',
                        help='relocate ramdisk/AVB metadata when the stock slot is too small')
    parser.add_argument('--compressed-kernel', type=Path,
                        help='precompressed gzip stream (verified against Image)')
    args = parser.parse_args()
    if args.output.resolve() in (args.stock.resolve(), args.kernel.resolve()):
        parser.error('Output must not overwrite an input')
    stock, kernel = args.stock.read_bytes(), args.kernel.read_bytes()
    if stock[:8] != b'ANDROID!' or len(stock) < 4096:
        parser.error('Invalid Android boot image')
    version = struct.unpack_from('<I', stock, 40)[0]
    kernel_size, ramdisk_size = struct.unpack_from('<II', stock, 8)
    header_size = struct.unpack_from('<I', stock, 20)[0]
    if version != 4 or header_size != 1584:
        parser.error('Expected xaga stock boot header v4 (1584 bytes)')
    start, end = 4096, 4096 + kernel_size
    ramdisk_start = 4096 + ((kernel_size + 4095) // 4096) * 4096
    if not kernel_size or ramdisk_start + ramdisk_size > len(stock):
        parser.error('Invalid stock kernel/ramdisk bounds')
    if len(kernel) < 64 or kernel[56:60] != b'ARMd':
        parser.error('Expected an uncompressed ARM64 Image')
    compressed = (args.compressed_kernel.read_bytes() if args.compressed_kernel
                  else subprocess.check_output(['gzip', '-9', '-n', '-c', str(args.kernel)]))
    if gzip.decompress(compressed) != kernel:
        parser.error('Compressed kernel does not match the supplied Image')
    resized = len(compressed) > kernel_size
    ramdisk = stock[ramdisk_start:ramdisk_start + ramdisk_size]
    if resized:
        if not args.resize_kernel_slot:
            parser.error(f'Compressed kernel {len(compressed)} exceeds stock slot {kernel_size}')
        if stock[-64:-60] != b'AVBf':
            parser.error('Resizing requires a stock AVB footer')
        magic, major, minor, original_size, vbmeta_offset, vbmeta_size = struct.unpack(
            '>4sIIQQQ28x', stock[-64:])
        signature_size = struct.unpack_from('<I', stock, 1580)[0]
        align = lambda value: (value + 4095) // 4096 * 4096
        signature_start = ramdisk_start + align(ramdisk_size)
        if signature_start + signature_size != original_size:
            parser.error('Unexpected stock boot signature layout')
        if original_size > vbmeta_offset or vbmeta_offset + vbmeta_size > len(stock) - 64:
            parser.error('Invalid stock AVB metadata bounds')
        header = bytearray(stock[:4096])
        struct.pack_into('<I', header, 8, len(compressed))
        new_ramdisk_start = 4096 + align(len(compressed))
        body = (bytes(header) + compressed + bytes(align(len(compressed)) - len(compressed))
                + stock[ramdisk_start:original_size])
        new_vbmeta_offset = align(len(body))
        metadata = stock[vbmeta_offset:vbmeta_offset + vbmeta_size]
        result = body + bytes(new_vbmeta_offset - len(body)) + metadata
        if len(result) > len(stock) - 64:
            parser.error('Resized image exceeds the stock partition size')
        result += bytes(len(stock) - 64 - len(result))
        result += struct.pack('>4sIIQQQ28x', magic, major, minor, len(body),
                              new_vbmeta_offset, vbmeta_size)
        effective_end = 4096 + len(compressed)
        actual_ramdisk = result[new_ramdisk_start:new_ramdisk_start + ramdisk_size]
        if result[:8] != stock[:8] or result[12:4096] != stock[12:4096]:
            raise SystemExit('Unexpected changes to stock boot header parameters')
        if actual_ramdisk != ramdisk:
            raise SystemExit('Ramdisk changed while relocating')
    else:
        result = stock[:start] + compressed + bytes(kernel_size - len(compressed)) + stock[end:]
        effective_end = end
        new_ramdisk_start = ramdisk_start
        if result[:start] != stock[:start] or result[end:] != stock[end:]:
            raise SystemExit('Unexpected changes outside the kernel slot')
    if gzip.decompress(result[start:effective_end]) != kernel:
        raise SystemExit('Packed kernel failed decompression verification')
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(result)
    packed = args.output.read_bytes()
    if packed != result:
        raise SystemExit('Output readback mismatch')
    report = {
        'stock': str(args.stock.resolve()), 'stock_sha256': digest(stock),
        'kernel': str(args.kernel.resolve()), 'kernel_sha256': digest(kernel),
        'output': str(args.output.resolve()), 'output_sha256': digest(packed),
        'header_version': version, 'image_bytes': len(result),
        'kernel_slot_bytes': kernel_size, 'compressed_kernel_bytes': len(compressed),
        'ramdisk_bytes': ramdisk_size, 'outside_kernel_slot_unchanged': not resized,
        'kernel_slot_resized': resized, 'ramdisk_unchanged': True,
        'old_ramdisk_offset': ramdisk_start, 'new_ramdisk_offset': new_ramdisk_start,
        'decompressed_kernel_matches': True, 'boot_test_performed': False,
        'avb_resigned': False, 'gki_boot_signature_resigned': False,
        'matching_full_vendor_boot_available': False,
    }
    args.output.with_suffix('.manifest.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
