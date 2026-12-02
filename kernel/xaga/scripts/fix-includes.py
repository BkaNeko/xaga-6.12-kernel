#!/usr/bin/env python3
"""扫描厂商树里所有 #include，找出需要额外 -I 的目录。

逻辑：
  1. 收集 DM 树里所有 .h 的 (basename -> [dir...]) 映射；
  2. 遍历 DM 树里所有 .c/.h 的 #include（"x.h" 与 <x.h> 都算）；
  3. 若同名头文件在源码目录就能找到（同目录/带相对路径），跳过；
  4. 否则若全树唯一（或取路径最短者），把其目录加入 include 列表；
  5. 输出可直接追加到 KCFLAGS 的 -I 参数（去重、按目录字典序）。
"""
import os, re, sys, collections

WS = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
DM = os.path.join(WS, 'vendor', 'device_modules')
K = os.path.join(WS, 'kernel')

# 已由 build.sh 提供的 include 目录（脚本自身不需要再推荐）
KNOWN = [
    DM + '/include', DM + '/include/uapi', DM,
    DM + '/drivers/misc/mediatek/include',
    DM + '/drivers/gpu/drm/mediatek/mediatek_v2',
    DM + '/drivers/tee/teei/520/common/include',
    DM + '/drivers/interconnect/mediatek',
    DM + '/drivers/misc/mediatek/aee/aed',
    DM + '/drivers/misc/mediatek/hwccf/include',
    DM + '/drivers/misc/mediatek/typec/tcpc',
    DM + '/drivers/misc/mediatek/mtk-interconnect',
    DM + '/drivers/misc/mediatek/mm_monitor',
    DM + '/drivers/misc/mediatek/smi',
    DM + '/drivers/clk/mediatek',
    DM + '/drivers/memory',
]
KNOWN = [os.path.normpath(p) for p in KNOWN]

idx = collections.defaultdict(list)
for root, dirs, files in os.walk(DM):
    for f in files:
        if f.endswith('.h'):
            idx[f].append(os.path.normpath(root))

need = collections.Counter()
ambig = collections.Counter()
scanned = 0
for root, dirs, files in os.walk(DM):
    for f in files:
        if not (f.endswith('.c') or f.endswith('.h')):
            continue
        scanned += 1
        p = os.path.join(root, f)
        try:
            txt = open(p, encoding='utf-8', errors='replace').read()
        except OSError:
            continue
        for m in re.finditer(r'#\s*include\s*[<"]([^>"]+)[>"]', txt):
            inc = m.group(1).strip()
            if '/' in inc and not inc.startswith('..'):
                base = os.path.basename(inc)
                # 试试直接按相对路径在已知目录里找
                if any(os.path.exists(os.path.join(d, inc)) for d in KNOWN):
                    continue
            else:
                base = os.path.basename(inc)
                if os.path.exists(os.path.join(root, inc)):
                    continue
                if any(os.path.exists(os.path.join(d, inc)) for d in KNOWN):
                    continue
                if any(os.path.exists(os.path.join(d, base)) for d in KNOWN):
                    continue
            dirs_hit = idx.get(base, [])
            if not dirs_hit:
                continue                      # 厂商树里根本没有 → 内核头/缺失
            dirs_hit = [d for d in dirs_hit if d not in KNOWN]
            if not dirs_hit:
                continue                      # 已在已知路径里
            dirs_hit.sort(key=lambda d: (len(d), d))
            need[dirs_hit[0]] += 1
            if len(dirs_hit) > 1:
                ambig[dirs_hit[0]] += 1

print(f"扫描 {scanned} 个 .c/.h；需要新增 include 的目录 {len(need)} 个：\n")
for d, n in sorted(need.items(), key=lambda kv: -kv[1]):
    rel = os.path.relpath(d, WS)
    flag = ' (同名头多副本，选取最短路径)' if ambig.get(d) else ''
    print(f"  {n:5d} 处  {rel}{flag}")
print("\n可直接使用的 KCFLAGS 追加片段：")
print(' '.join(f'-I{d}' for d in sorted(need)))
