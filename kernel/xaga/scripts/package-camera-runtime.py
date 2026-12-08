#!/usr/bin/env python3
"""Package the tested camera module closure as a reversible KernelSU module."""
import argparse
from pathlib import Path
import zipfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--modules', type=Path, required=True)
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
source = Path(__file__).resolve().parent / 'camera-runtime'
names = (source / 'modules.load.camera-test').read_text().splitlines()
if len(names) != len(set(names)):
    parser.error('duplicate camera module names')
for name in names:
    if Path(name).name != name or not name.endswith('.ko'):
        parser.error(f'invalid module name: {name}')
    if not (args.modules / name).is_file():
        parser.error(f'missing module: {name}')
args.output.parent.mkdir(parents=True, exist_ok=True)
with zipfile.ZipFile(args.output, 'w', zipfile.ZIP_DEFLATED) as archive:
    for name in ['module.prop', 'service.sh']:
        archive.write(source / name, name)
    archive.writestr('skip_mount', '')
    for name in ['load-camera-test.sh', 'modules.load.camera-test']:
        archive.write(source / name, 'camera-test/' + name)
    for name in names:
        archive.write(args.modules / name, 'camera-test/' + name)
print(f'{args.output}: {len(names)} camera modules')
