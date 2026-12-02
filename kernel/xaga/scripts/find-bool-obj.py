#!/usr/bin/env python3
"""找出「用 obj-$(CONFIG_X) 门控但 CONFIG_X 是 bool(=y)」的规则。

背景：外部模块构建（make M=）下，obj-y 只会进 built-in.a，**永远不产 .ko**。
而 MTK 的 bazel 规则(define_mgk_ddk_ko)不管 config 类型都会产出 .ko。
所以凡是配置为 =y 的符号，在厂商树里若写成 obj-$(CONFIG_X)，实际等于"编了白编"。
修复办法：这些位置改用 obj-m（或 `obj-m += ...`）。
"""
import os, re, sys, collections

WS = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
DM = os.path.join(WS, 'vendor', 'device_modules')
cfg = os.path.join(WS, 'out/.config')

is_y = set()
for line in open(cfg, encoding='utf-8', errors='replace'):
    m = re.match(r'CONFIG_(\w+)=y$', line.strip())
    if m:
        is_y.add(m.group(1))

hits = collections.Counter()
detail = []
for root, dirs, files in os.walk(DM):
    for fn in ('Makefile', 'Kbuild'):
        if fn not in files:
            continue
        p = os.path.join(root, fn)
        try:
            txt = open(p, encoding='utf-8', errors='replace').read()
        except OSError:
            continue
        for i, line in enumerate(txt.splitlines(), 1):
            s = line.strip()
            if s.startswith('#'):
                continue
            m = re.match(r'obj-\$\(CONFIG_(\w+)\)\s*[:+]?=\s*(.+)$', s)
            if not m:
                continue
            sym, target = m.group(1), m.group(2).strip()
            if sym in is_y and not target.endswith('/'):   # 只关心对象，不关心子目录
                rel = os.path.relpath(p, WS)
                hits[rel] += 1
                detail.append((rel, i, sym, target[:60]))

print(f"配置中 =y 的符号 {len(is_y)} 个；命中「obj-$(CONFIG_Y) += xxx.o」的规则 {len(detail)} 条，涉及 {len(hits)} 个文件\n")
for rel, n in hits.most_common(25):
    print(f"  {n:3d} 条  {rel}")
print("\n明细（前 40 条）:")
for rel, i, sym, target in detail[:40]:
    print(f"  {rel}:{i}  {sym} -> {target}")
