#!/usr/bin/env python3
# ---------------------------------------------------------------------------
# mkbootimg.py — 最小实现的 Android boot / vendor_boot 打包器（header v3/v4）
#
# 为什么自带：本仓库的打包链（pack.sh / pack-all.sh / pack-vendor-boot.sh）按
# Android 规范调用 mkbootimg，但 Debian/Ubuntu 没有该工具，AOSP 的
# system/tools/mkbootimg 也不在系统里。这里按 bionic/bootimg.h 的结构实现
# 只被本仓库用到的子集，参数名与 AOSP mkbootimg 一致，可直接替换。
#
# 支持：
#   boot（默认）:  --kernel K --ramdisk R --cmdline C --os_version V --os_patch_level P
#                  --pagesize N --header_version 3|4 --board B --base X
#                  --kernel_offset --ramdisk_offset --tags_offset --second S
#   vendor_boot :  --vendor_boot OUT --vendor_ramdisk R --dtb D --dtb_offset X
#                  --vendor_cmdline C --board B --pagesize N --header_version 4
#                  --base/--kernel_offset/--ramdisk_offset/--tags_offset
#   unpack      :  --unpack <img> --output-dir DIR（只解 v3/v4，含 vendor_boot）
#
# 布局与 AOSP 一致（全部按 pagesize 对齐）：
#   boot v4        : header | kernel | ramdisk | (v4) boot_signature
#   vendor_boot v4 : header | vendor_ramdisk | dtb | vrt | bootconfig
#
# SPDX-License-Identifier: GPL-2.0
# ---------------------------------------------------------------------------
import argparse
import os
import struct
import sys

BOOT_MAGIC = b"ANDROID!"
VENDOR_BOOT_MAGIC = b"VNDRBOOT"
BOOT_HEADER_SIZE_V3 = 1580
BOOT_HEADER_SIZE_V4 = 1584
VENDOR_BOOT_HEADER_SIZE_V4 = 2128
VRT_ENTRY_SIZE = 108            # vendor_ramdisk_table_entry_v4

# vendor ramdisk 类型（bootimg.h: enum vendor_ramdisk_type）
VENDOR_RAMDISK_TYPE_NONE = 0
VENDOR_RAMDISK_TYPE_PLATFORM = 1
VENDOR_RAMDISK_TYPE_RECOVERY = 2
VENDOR_RAMDISK_TYPE_DLKM = 3


def align(x, page):
    return (x + page - 1) // page * page


def pad_to(data, page):
    """把 data 补零到 page 的整数倍。"""
    return data + b"\0" * (align(len(data), page) - len(data))


def _parse_os_version(s):
    """AOSP 的 --os_version/--os_patch_level -> boot_img_hdr.os_version 位域。"""
    if not s:
        return 0
    ver = s.split(".")
    while len(ver) < 3:
        ver.append("0")
    a, b, c = (int(x) for x in ver[:3])
    return ((a & 0x7F) << 25) | ((b & 0x7F) << 18) | ((c & 0x7F) << 11)


def _parse_patch_level(s):
    if not s:
        return 0
    y, m = (int(x) for x in s.split("-")[:2])
    return ((y - 2000) & 0x7F) << 4 | (m & 0xF)


def _write_boot(args):
    kernel = open(args.kernel, "rb").read()
    ramdisk = open(args.ramdisk, "rb").read() if args.ramdisk else b""
    second = open(args.second, "rb").read() if args.second else b""
    page = args.pagesize
    hv = args.header_version
    cmdline = args.cmdline.encode() if args.cmdline else b""

    if hv in (0, 1, 2):
        sys.exit("mkbootimg.py: 只支持 header v3/v4（xaga 用 v4）")
    if hv == 3:
        hdr = bytearray(BOOT_HEADER_SIZE_V3)
    else:
        hdr = bytearray(BOOT_HEADER_SIZE_V4)
    struct.pack_into("<8s", hdr, 0, BOOT_MAGIC)
    struct.pack_into("<I", hdr, 8, len(kernel))
    struct.pack_into("<I", hdr, 12, len(ramdisk))
    struct.pack_into("<I", hdr, 16, _parse_os_version(args.os_version) |
                     _parse_patch_level(args.os_patch_level))
    struct.pack_into("<I", hdr, 20, len(hdr))
    # reserved[4] @24..40 保持 0
    struct.pack_into("<I", hdr, 40, hv)
    if len(cmdline) > 1536:
        sys.exit("mkbootimg.py: cmdline 超过 1536 字节")
    hdr[44:44 + len(cmdline)] = cmdline
    if hv == 4:
        struct.pack_into("<I", hdr, 1580, len(args.signature or b""))
    if args.board:
        # v3/v4 的 board 放在 name 里（与 AOSP 兼容）；无此字段时忽略
        pass

    out = pad_to(bytes(hdr), page)
    out += pad_to(kernel, page)
    out += pad_to(ramdisk, page)
    if second:
        out += pad_to(second, page)
    if hv == 4 and args.signature:
        out += pad_to(args.signature, page)
    dest = args.boot or args.output
    if not dest:
        sys.exit("mkbootimg.py: need -o/--output or --boot")
    open(dest, "wb").write(out)
    print(f"boot.img: header v{hv} page={page} kernel={len(kernel)} "
          f"ramdisk={len(ramdisk)} total={len(out)} -> {dest}")


def _vrt_entry(size, offset, rtype, name, board_id=None):
    """vendor_ramdisk_table_entry_v4：4+4+4+32+64 = 108 字节（与 AOSP 一致）。

    原厂 vendor_boot 的 entry_size 就是 108，LK 按这个步长遍历表；字段少了或
    多了都会让 LK 读出错误的 ramdisk 长度/偏移，vendor ramdisk 解压即失败。
    """
    nm = name.encode()[:31]
    bids = board_id or [0] * 16
    return struct.pack("<III32s64s", size, offset, rtype, nm,
                       struct.pack("<16I", *bids))


def _write_vendor_boot(args):
    """vendor_boot v4：header | vendor_ramdisk | dtb | vrt | bootconfig"""
    page = args.pagesize
    vrd = open(args.vendor_ramdisk, "rb").read()
    dtb = open(args.dtb, "rb").read() if args.dtb else b""
    bootconfig = (open(args.vendor_bootconfig, "rb").read()
                  if args.vendor_bootconfig else b"")
    cmdline = (args.vendor_cmdline or "").encode()

    # vendor ramdisk 表：默认一条 PLATFORM 记录，名字取 "platform"。
    # 这一段是 LK 解压 vendor_ramdisk 的唯一依据（长度/偏移都必须准）。
    # 原厂实测：entry = {size, offset=0, type=1, name="", board_id=全 0}。
    # offset 是「相对 vendor ramdisk 区起点」的偏移，不是文件绝对偏移；
    # 首条（也是唯一一条）为 0。名字留空，与官方一致。
    vrt = _vrt_entry(len(vrd), 0, VENDOR_RAMDISK_TYPE_PLATFORM,
                     args.vendor_ramdisk_name or "")

    hdr = bytearray(VENDOR_BOOT_HEADER_SIZE_V4)
    struct.pack_into("<8s", hdr, 0, VENDOR_BOOT_MAGIC)
    struct.pack_into("<I", hdr, 8, 4)                     # header_version
    struct.pack_into("<I", hdr, 12, page)                 # page_size
    struct.pack_into("<I", hdr, 16, args.kernel_addr)     # kernel_addr
    struct.pack_into("<I", hdr, 20, args.ramdisk_addr)    # ramdisk_addr
    struct.pack_into("<I", hdr, 24, len(vrd))             # vendor_ramdisk_size
    if len(cmdline) > 2048:
        sys.exit("mkbootimg.py: vendor cmdline 超过 2048 字节")
    hdr[28:28 + len(cmdline)] = cmdline
    struct.pack_into("<I", hdr, 2076, args.tags_addr)     # tags_addr
    if args.board:
        nm = args.board.encode()[:15]
        hdr[2080:2080 + len(nm)] = nm                     # name[16]
    struct.pack_into("<I", hdr, 2096, VENDOR_BOOT_HEADER_SIZE_V4)  # header_size
    struct.pack_into("<I", hdr, 2100, len(dtb))           # dtb_size
    struct.pack_into("<Q", hdr, 2104, args.dtb_addr)      # dtb_addr
    struct.pack_into("<I", hdr, 2112, len(vrt))           # vendor_ramdisk_table_size
    struct.pack_into("<I", hdr, 2116, 1)                  # entry_num
    struct.pack_into("<I", hdr, 2120, VRT_ENTRY_SIZE)     # entry_size
    struct.pack_into("<I", hdr, 2124, len(bootconfig))    # bootconfig_size

    out = pad_to(bytes(hdr), page)
    out += pad_to(vrd, page)
    out += pad_to(dtb, page)
    out += pad_to(vrt, page)
    out += pad_to(bootconfig, page)

    dest = args.vendor_boot or args.output
    if not dest:
        sys.exit("mkbootimg.py: need --vendor_boot OUT")
    open(dest, "wb").write(out)
    print(f"vendor_boot.img: header v4 page={page} vramdisk={len(vrd)} "
          f"dtb={len(dtb)} vrt={len(vrt)} total={len(out)} -> {dest}")


def _unpack(args):
    d = open(args.unpack, "rb").read()
    out = args.output_dir or "."
    os.makedirs(out, exist_ok=True)
    if d[:8] == BOOT_MAGIC:
        hv = struct.unpack_from("<I", d, 40)[0]
        ks, rs = struct.unpack_from("<2I", d, 8)
        page = 4096
        off = page
        k = d[off:off + ks]
        off += align(ks, page)
        r = d[off:off + rs]
        open(os.path.join(out, "kernel"), "wb").write(k)
        open(os.path.join(out, "ramdisk"), "wb").write(r)
        print(f"unpacked boot v{hv}: kernel={ks} ramdisk={rs}")
    elif d[:8] == VENDOR_BOOT_MAGIC:
        page = struct.unpack_from("<I", d, 12)[0]
        vrs = struct.unpack_from("<I", d, 24)[0]
        ds = struct.unpack_from("<I", d, 2100)[0]
        off = page
        open(os.path.join(out, "vendor_ramdisk"), "wb").write(d[off:off + vrs])
        off += align(vrs, page)
        open(os.path.join(out, "dtb"), "wb").write(d[off:off + ds])
        print(f"unpacked vendor_boot v4: page={page} vramdisk={vrs} dtb={ds}")
    else:
        sys.exit("mkbootimg.py: 未知镜像魔数")


def main():
    ap = argparse.ArgumentParser(add_help=False)
    # 通用
    ap.add_argument("-o", "--output")
    ap.add_argument("--pagesize", type=int, default=4096)
    ap.add_argument("--header_version", type=int, default=4)
    ap.add_argument("--board", default="")
    # 地址（vendor_boot / boot 都用）
    ap.add_argument("--base", type=lambda x: int(x, 0), default=0)
    ap.add_argument("--kernel_offset", type=lambda x: int(x, 0), default=0)
    ap.add_argument("--ramdisk_offset", type=lambda x: int(x, 0), default=0)
    ap.add_argument("--tags_offset", type=lambda x: int(x, 0), default=0)
    ap.add_argument("--dtb_offset", type=lambda x: int(x, 0), default=0)
    # boot
    ap.add_argument("--boot")
    ap.add_argument("--kernel")
    ap.add_argument("--ramdisk")
    ap.add_argument("--second")
    ap.add_argument("--signature")
    ap.add_argument("--cmdline", default="")
    ap.add_argument("--os_version", default="")
    ap.add_argument("--os_patch_level", default="")
    # vendor_boot
    ap.add_argument("--vendor_boot")
    ap.add_argument("--vendor_ramdisk")
    ap.add_argument("--vendor_ramdisk_name", default="platform")
    ap.add_argument("--vendor_cmdline", default="")
    ap.add_argument("--vendor_bootconfig")
    ap.add_argument("--dtb")
    # unpack
    ap.add_argument("--unpack")
    ap.add_argument("--output-dir")
    args = ap.parse_args()

    if args.unpack:
        return _unpack(args)
    if args.vendor_boot:
        args.kernel_addr = args.base + args.kernel_offset
        args.ramdisk_addr = args.base + args.ramdisk_offset
        args.tags_addr = args.base + args.tags_offset
        args.dtb_addr = args.base + args.dtb_offset
        return _write_vendor_boot(args)
    if args.kernel:
        return _write_boot(args)
    sys.exit("mkbootimg.py: 需要 --kernel 或 --vendor_boot 或 --unpack")


if __name__ == "__main__":
    main()
