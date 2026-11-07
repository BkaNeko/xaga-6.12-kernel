#!/usr/bin/env python3
"""把 scripts/vendor-includes.txt 里的 466 个目录扁平化成单一 include 目录。

原因：把每个目录都塞进 KCFLAGS 会让编译器命令行超出 ARG_MAX（参数列表过长）。
做法：为每个头文件在 OUT/vendor-inc/ 下建符号链接（basename），同名的按
      路径最短优先，冲突记入 .conflicts 供排查。
用法：make-vendor-incdir.py <out_dir>
"""
import os, sys, collections

WS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIST = os.path.join(WS, 'scripts', 'vendor-includes.txt')
dst = os.path.join(sys.argv[1] if len(sys.argv) > 1 else os.path.join(WS, 'out'), 'vendor-inc')
os.makedirs(dst, exist_ok=True)

dirs = [l.strip() for l in open(LIST) if l.strip()]
dirs.sort(key=lambda d: (len(d), d))          # 最短路径优先（更靠近通用 include）

made, conflicts = 0, collections.Counter()
for d in dirs:
    for f in sorted(os.listdir(d)):
        if not f.endswith('.h'):
            continue
        tgt = os.path.join(dst, f)
        if os.path.lexists(tgt):
            conflicts[f] += 1
            continue
        os.symlink(os.path.join(d, f), tgt)
        made += 1

with open(os.path.join(dst, '.conflicts'), 'w') as fh:
    for k, v in sorted(conflicts.items()):
        fh.write(f"{k}\t{v}\n")
print(f"扁平化完成：{made} 个头文件链接，{len(conflicts)} 个同名冲突（详见 {dst}/.conflicts）")
