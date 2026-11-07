#!/usr/bin/env python3
"""把 5.10 的 xaga/mt6895 kconfig 片段映射到 6.12 的 Kconfig 宇宙。

用法: port-config.py <base-5.10-dir> <out-dir>
输出:
  out/mt6895_overlay.config  —— 6.12 中确实存在的符号
  out/xaga.config            —— 设备侧符号
  out/unmapped.txt           —— 6.12 不存在的符号（需人工决定：改名/驱动未移植/删除）
"""
import os, re, sys, glob

ws = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KERNEL = os.path.join(ws, 'kernel-6.12')
DM = os.path.join(ws, 'kernel_device_modules-6.12')

def collect_symbols(*roots):
    syms = set()
    for root in roots:
        for dirpath, _, files in os.walk(root):
            for f in files:
                if not (f == 'Kconfig' or f.startswith('Kconfig.')):
                    continue
                try:
                    for line in open(os.path.join(dirpath, f), encoding='utf-8', errors='replace'):
                        m = re.match(r'\s*(?:menu)?config\s+([A-Za-z0-9_]+)\s*$', line)
                        if m:
                            syms.add(m.group(1))
                except OSError:
                    pass
    return syms

def parse_fragment(path):
    ents = []
    for line in open(path, encoding='utf-8', errors='replace'):
        s = line.rstrip('\n')
        m = re.match(r'^(CONFIG_[A-Za-z0-9_]+)=(.*)$', s)
        if m:
            ents.append((m.group(1)[len('CONFIG_'):], s, None))
        elif s.startswith('# CONFIG_') and s.endswith(' is not set'):
            name = s[len('# CONFIG_'):-len(' is not set')]
            ents.append((name, s, 'notset'))
        # 注释/空行丢弃
    return ents

def load_map(path):
    m = {}
    if not os.path.exists(path):
        return m
    for line in open(path, encoding='utf-8'):
        line = line.split('#')[0].strip()
        if not line:
            continue
        parts = line.split()
        if len(parts) == 2:
            m[parts[0]] = parts[1]
    return m

def main():
    if len(sys.argv) != 3:
        print(__doc__); return 1
    base, outdir = sys.argv[1], sys.argv[2]
    os.makedirs(outdir, exist_ok=True)
    known = collect_symbols(KERNEL, DM)
    cmap = load_map(os.path.join(ws, 'scripts', 'config-map.txt'))
    print(f"6.12 Kconfig 符号总数: {len(known)}")
    report = []
    for src, dst in (('xiaomi_mt6895.config', 'mt6895_overlay.config'),
                     ('xaga.config', 'xaga.config')):
        p = os.path.join(base, src)
        if not os.path.exists(p):
            print(f"[skip] 缺 {p}"); continue
        kept, dropped, mapped = [], [], []
        for name, raw, kind in parse_fragment(p):
            # 6.12 对厂商导出符号统一加 DEVICE_MODULES_ 前缀
            target = None
            cands = [name]
            if name in cmap:
                cands.insert(0, cmap[name])
            cands += ['DEVICE_MODULES_' + c for c in list(cands)]
            for cand in cands:
                if cand in known:
                    target = cand
                    break
            if target:
                newraw = raw
                if target != name:
                    newraw = raw.replace('CONFIG_' + name, 'CONFIG_' + target, 1)
                    mapped.append((name, target))
                kept.append(newraw)
            else:
                dropped.append((src, name, raw))
        hdr = [f"# 由 scripts/port-config.py 从 5.10 vendor/{src} 自动映射生成\n",
               f"# 保留 {len(kept)} 项 / 丢弃 {len(dropped)} 项（见 unmapped.txt）\n"]
        open(os.path.join(outdir, dst), 'w').write(''.join(hdr) + '\n'.join(kept) + '\n')
        report += dropped
        if mapped:
            print(f"  前缀迁移 {len(mapped)} 项，例: " + ", ".join(f"{a}->{b}" for a, b in mapped[:3]))
        print(f"{src}: 保留 {len(kept)}, 丢弃 {len(dropped)} -> {dst}")
    with open(os.path.join(outdir, 'unmapped.txt'), 'w') as f:
        f.write("# 5.10 有、6.12 Kconfig 中不存在（需人工判断：改名/驱动未移植/已废弃）\n")
        for src, name, raw in report:
            f.write(f"{name}\t{src}\t{raw}\n")
    print(f"未映射清单: {len(report)} 项 -> unmapped.txt")
    return 0

sys.exit(main())
