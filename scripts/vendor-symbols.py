#!/usr/bin/env python3
"""Merge aggregate/child vendor export files without importing self exports."""
from pathlib import Path
import sys

dm, out = map(Path, sys.argv[1:3])
rel, unused_mmp = sys.argv[3:5]
current = str((dm / rel).resolve()) + '/'
paths = list(dm.parent.rglob('Module.symvers')) + list(out.rglob('Module.symvers'))
paths = [p for p in paths if p != out / 'Module.symvers']
exports = {}
ambiguous = set()
for path in sorted(set(paths), key=lambda p: p.stat().st_mtime_ns, reverse=True):
    for line in path.read_text().splitlines():
        fields = line.split()
        if len(fields) < 4:
            continue
        crc, name, provider = fields[:3]
        provider = provider.removesuffix('.ko')
        if provider.startswith('/'):
            provider = str(Path(provider).resolve())
        if (provider.startswith(current) or '/scp/cm4/' in provider or
                '/mcupm/v1/' in provider or
                '/gpu_bm/mtk_gpu_qos_bringup' in provider or
                '/mdp/mdp_drv_dummy' in provider or
                '/mmp/' + unused_mmp + '/' in provider):
            continue
        if name in ambiguous:
            continue
        previous = exports.get(name)
        if previous:
            if previous[0] != provider:
                # Unrelated mutually exclusive modules may coexist in the build tree.
                # Omit their exports; a real consumer must supply a scoped provider.
                ambiguous.add(name)
                del exports[name]
            continue  # newest file wins for a rebuilt provider
        exports[name] = (provider, line)
for name in sorted(exports):
    print(exports[name][1])

if ambiguous:
    print(f"Omitted {len(ambiguous)} ambiguous exports from mutually exclusive providers", file=sys.stderr)
