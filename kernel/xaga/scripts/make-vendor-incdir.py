#!/usr/bin/env python3
"""把 scripts/vendor-includes.txt 里的 466 个目录扁平化成单一 include 目录。

原因：把每个目录都塞进 KCFLAGS 会让编译器命令行超出 ARG_MAX（参数列表过长）。
做法：为每个头文件在 OUT/vendor-inc/ 下建符号链接（basename），同名的按
      厂商目录优先，再按路径最短选取，冲突记入 .conflicts 供排查。
用法：make-vendor-incdir.py <out_dir>
"""
import os, sys, collections

WS = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
LIST = os.path.join(WS, 'kernel', 'xaga', 'scripts', 'vendor-includes.txt')
dst = os.path.join(sys.argv[1] if len(sys.argv) > 1 else os.path.join(WS, 'out'), 'vendor-inc')
os.makedirs(dst, exist_ok=True)

def local_dir(path):
    # Older include inventories contain the previous developer's checkout.
    # Resolve the vendor-tree suffix inside this checkout before creating links.
    if os.path.isabs(path):
        tree = next((t for t in ('kernel/kernel_device_modules-6.12', 'kernel', 'vendor')
                     if '/' + t + '/' in path), None)
        if tree is None:
            raise ValueError(f'无法定位厂商 include: {path}')
        path = tree + '/' + path.split('/' + tree + '/', 1)[1]
    resolved = os.path.normpath(os.path.join(WS, path))
    if os.path.commonpath((WS, resolved)) != WS:
        raise ValueError(f'include 路径超出仓库: {path}')
    return resolved

dirs = [local_dir(l.strip()) for l in open(LIST) if l.strip()]
dm_root = os.path.join(WS, 'kernel', 'kernel_device_modules-6.12') + os.sep
dirs.sort(key=lambda d: (not d.startswith(dm_root), len(d), d))

made, conflicts, chosen = 0, collections.Counter(), set()
for d in dirs:
    for f in sorted(os.listdir(d)):
        if not f.endswith('.h'):
            continue
        tgt = os.path.join(dst, f)
        if f in chosen:
            conflicts[f] += 1
            continue
        chosen.add(f)
        source = os.path.join(d, f)
        if os.path.islink(tgt):
            if os.readlink(tgt) == source:
                continue
            os.unlink(tgt)
        elif os.path.exists(tgt):
            raise FileExistsError(f'不覆盖非符号链接: {tgt}')
        os.symlink(source, tgt)
        made += 1

with open(os.path.join(dst, '.conflicts'), 'w') as fh:
    for k, v in sorted(conflicts.items()):
        fh.write(f"{k}\t{v}\n")
print(f"扁平化完成：{made} 个头文件链接，{len(conflicts)} 个同名冲突（详见 {dst}/.conflicts）")
