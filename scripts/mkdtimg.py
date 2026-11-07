#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
# ---------------------------------------------------------------------------
# mkdtimg 的最小 python 兜底实现（dtbo/dtbo.img 打包与解析）
#
# 本机没有 AOSP 的 mkdtimg 时由 scripts/pack.sh 自动调用；有真正的 mkdtimg
# （MKDTIMG=<path> 或 PATH 里有）时优先用真的。
#
# 格式严格对齐 AOSP libufdt utils（lk-source/.../libufdt/utils/src/dt_table.h）：
#
#   struct dt_table_header {           // 32 字节，无 padding 紧跟 entries
#       uint32 magic;                  // 0xd7b7ab1e
#       uint32 total_size;             // header + 所有 entry + 所有 dtb/dtbo
#       uint32 header_size;            // 32
#       uint32 dt_entry_size;          // 32
#       uint32 dt_entry_count;
#       uint32 dt_entries_offset;      // == header_size（无 padding 时）
#       uint32 page_size;              // 默认 2048，仅信息性
#       uint32 version;                // 当前为 0
#   };
#   struct dt_table_entry {            // 32 字节
#       uint32 dt_size;
#       uint32 dt_offset;              // 相对 header 起始
#       uint32 id;                     // 未使用时为 0
#       uint32 rev;                    // 未使用时为 0
#       uint32 custom[4];              // 未使用时为 0
#   };
#
# 用法（与 AOSP mkdtimg 子集兼容）：
#   mkdtimg.py create -o dtbo.img [--page_size 2048] [--version 0]
#                     [--id N|/path:prop] [--rev N|/path:prop] file.dtbo ...
#   mkdtimg.py dump dtbo.img
# ---------------------------------------------------------------------------
import argparse
import os
import struct
import sys

DT_TABLE_MAGIC = 0xD7B7AB1E
FDT_MAGIC = 0xD00DFEED
DT_TABLE_HEADER_SIZE = 32
DT_TABLE_ENTRY_SIZE = 32
DT_TABLE_DEFAULT_PAGE_SIZE = 2048
DT_TABLE_DEFAULT_VERSION = 0

# dt_table 的字段是 fdt32_t（cpu_to_fdt32），即大端；与 AOSP mkdtboimg.py 的
# struct('>8I') 一致。整张 dtbo 镜像里除了 FDT 内容本身，头部字段也全是大端。
HFMT = '>8I'          # header: 8 个 uint32
EFMT = '>8I'          # entry:  dt_size, dt_offset, id, rev, custom[4]


def die(msg):
    sys.stderr.write('mkdtimg.py: error: %s\n' % msg)
    sys.exit(1)


def read_fdt(path):
    """读入 dtb/dtbo，并做最小校验（magic + totalsize 一致性）。"""
    with open(path, 'rb') as f:
        data = f.read()
    if len(data) < 40:
        die('%s: 文件过小，不是合法 FDT' % path)
    # FDT 与 dt_table 的整数字段都是大端（fdt32_t）
    magic, totalsize = struct.unpack('>II', data[:8])
    if magic != FDT_MAGIC:
        die('%s: FDT magic 0x%08x != 0x%08x（不是 dtb/dtbo）' %
            (path, magic, FDT_MAGIC))
    if totalsize != len(data):
        die('%s: FDT totalsize %d != 文件大小 %d（请用 dtc 重新生成）' %
            (path, totalsize, len(data)))
    return data


def parse_value(text):
    """AOSP 语义：'/path:prop' 从 FDT 取，其它按 C 数字解析。"""
    if text.startswith('/'):
        path, _, prop = text.partition(':')
        if not prop:
            die('属性语法应为 /path:prop，实际是 %r' % text)
        return ('prop', path, prop)
    try:
        return ('num', int(text, 0) & 0xFFFFFFFF)
    except ValueError:
        die('无法解析为数字或属性路径: %r' % text)


def fdt_get_u32(blob, node_path, prop):
    """在 FDT 里按路径找属性（简单实现，只为 --id/--rev 的路径形式服务）。"""
    (magic, totalsize, off_struct, off_strings) = struct.unpack('>4I', blob[:16])
    (size_strings, size_struct) = struct.unpack('>2I', blob[32:40])
    # 解析 structure block，深度遍历求路径
    pos = off_struct
    stack = []
    while pos < off_struct + size_struct:
        token, = struct.unpack('>I', blob[pos:pos + 4])
        pos += 4
        if token == 1:      # FDT_BEGIN_NODE
            end = blob.index(b'\0', pos)
            name = blob[pos:end].decode('utf-8', 'replace')
            pos = (end + 4) & ~3
            stack.append(name)
        elif token == 2:    # FDT_END_NODE
            stack.pop()
        elif token == 3:    # FDT_PROP
            length, nameoff = struct.unpack('>2I', blob[pos:pos + 8])
            pos += 8
            value = blob[pos:pos + length]
            pos = (pos + length + 3) & ~3
            nend = blob.index(b'\0', off_strings + nameoff)
            pname = blob[off_strings + nameoff:nend].decode('utf-8', 'replace')
            cur = '/' + '/'.join([n for n in stack if n])
            cur = cur.replace('//', '/')
            if cur == node_path and pname == prop:
                if length < 4:
                    die('/%s:%s 长度不足以取 u32' % (node_path, prop))
                return struct.unpack('>I', value[:4])[0]
        elif token == 4:    # FDT_NOP
            continue
        elif token == 9:    # FDT_END
            break
        else:
            die('FDT structure 解析失败（未知 token 0x%x）' % token)
    die('FDT 中找不到 %s:%s' % (node_path, prop))


def resolve(spec, blob):
    if spec is None:
        return 0
    if spec[0] == 'num':
        return spec[1]
    return fdt_get_u32(blob, spec[1], spec[2])


def cmd_create(args):
    blobs = []
    for path in args.files:
        blobs.append((path, read_fdt(path)))

    count = len(blobs)
    header_size = DT_TABLE_HEADER_SIZE
    entry_size = DT_TABLE_ENTRY_SIZE
    entries_offset = header_size
    offset = entries_offset + entry_size * count
    entries = []
    payload = b''
    for path, blob in blobs:
        entries.append((len(blob), offset,
                        resolve(args.id, blob),
                        resolve(args.rev, blob)))
        payload += blob
        offset += len(blob)
    total_size = offset

    out = bytearray()
    out += struct.pack(HFMT, DT_TABLE_MAGIC, total_size, header_size,
                       entry_size, count, entries_offset,
                       args.page_size, args.version)
    for dt_size, dt_offset, dt_id, dt_rev in entries:
        out += struct.pack(EFMT, dt_size, dt_offset, dt_id, dt_rev, 0, 0, 0, 0)
    out += payload
    assert len(out) == total_size, (len(out), total_size)

    with open(args.output, 'wb') as f:
        f.write(out)
    print('%s: %d entry, %d bytes' % (args.output, count, total_size))
    return 0


def cmd_dump(args):
    with open(args.image, 'rb') as f:
        blob = f.read()
    if len(blob) < DT_TABLE_HEADER_SIZE:
        die('%s: 文件过小' % args.image)
    (magic, total_size, header_size, entry_size, count,
     entries_offset, page_size, version) = struct.unpack(HFMT,
                                                         blob[:DT_TABLE_HEADER_SIZE])
    if magic != DT_TABLE_MAGIC:
        die('%s: magic 0x%08x != 0xd7b7ab1e' % (args.image, magic))
    print('dt table magic: 0x%08x' % magic)
    print('total size: %d' % total_size)
    print('header size: %d' % header_size)
    print('dt entry size: %d' % entry_size)
    print('dt entry count: %d' % count)
    print('dt entries offset: %d' % entries_offset)
    print('page size: %d' % page_size)
    print('version: %d' % version)
    print('dt entries: [')
    for i in range(count):
        pos = entries_offset + i * entry_size
        (dt_size, dt_offset, dt_id, dt_rev,
         c0, c1, c2, c3) = struct.unpack(EFMT, blob[pos:pos + DT_TABLE_ENTRY_SIZE])
        print('    entry %d: size %d, offset %d, id 0x%08x, rev 0x%08x, '
              'custom [0x%08x 0x%08x 0x%08x 0x%08x]'
              % (i, dt_size, dt_offset, dt_id, dt_rev, c0, c1, c2, c3))
        hdr = blob[dt_offset:dt_offset + 8]
        if len(hdr) == 8:
            fmagic, ftotal = struct.unpack('>II', hdr)
            state = 'OK' if (fmagic == FDT_MAGIC and ftotal == dt_size) else 'BAD'
            print('              fdt magic 0x%08x totalsize %d -> %s'
                  % (fmagic, ftotal, state))
    print(']')
    print('file size: %d' % len(blob))
    return 0


def main(argv):
    ap = argparse.ArgumentParser(prog='mkdtimg.py', description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)

    c = sub.add_parser('create', help='打包 dtbo.img')
    c.add_argument('-o', '--output', required=True)
    c.add_argument('--page_size', '--pagesize', dest='page_size', type=int,
                   default=DT_TABLE_DEFAULT_PAGE_SIZE)
    c.add_argument('--version', type=int, default=DT_TABLE_DEFAULT_VERSION)
    c.add_argument('--id', default=None)
    c.add_argument('--rev', default=None)
    c.add_argument('files', nargs='+')
    c.set_defaults(func=cmd_create)

    d = sub.add_parser('dump', help='解析 dtbo.img')
    d.add_argument('image')
    d.set_defaults(func=cmd_dump)

    args = ap.parse_args(argv)
    if args.cmd == 'create':
        args.id = parse_value(args.id) if args.id is not None else None
        args.rev = parse_value(args.rev) if args.rev is not None else None
    return args.func(args)


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
