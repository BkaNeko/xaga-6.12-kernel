#!/usr/bin/env python3
"""Collect matching xaga modules without importing other kernel output trees."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess

ws = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--out', type=Path, default=ws / 'out/gki-device')
p.add_argument('--pool', type=Path)
a = p.parse_args()
a.out = a.out.resolve()
pool = (a.pool or a.out / 'vb-modules').resolve()
release = (a.out / 'include/config/kernel.release').read_text().strip()
config = (a.out / '.config').read_text()
dm = ws / 'kernel/kernel_device_modules-6.12'
mali = ws / 'vendor/mediatek/kernel_modules/gpu/mali-r54'
excluded = ['/scp/cm4/', '/mcupm/v1/', '/gpu_bm/mtk_gpu_qos_bringup',
            '/mdp/mdp_drv_dummy']
if 'CONFIG_MTK_CM_MGR_LEGACY_V1=m\n' in config:
    excluded += ['/mediatek/cm_mgr/', '/mediatek/cm_mgr_legacy/']
if 'CONFIG_MTK_TINYSYS_SSPM_V3=y\n' in config:
    excluded += ['/sspm/v1/', '/sspm/v2/']
excluded += ['/mmp/dummy/'] if 'CONFIG_MTK_MMPROFILE_SUPPORT=y\n' in config else ['/mmp/src/']
if 'CONFIG_MTK_COMBO_CHIP_CONSYS_6895=y\n' in config:
    excluded += ['/connectivity/common/wmt_drv', '/connectivity/gps/gps_stp/']
rejected, selected = [], {}
connectivity = ws / 'vendor/mediatek/kernel_modules/connectivity'
core_modules = {a.out / (line.removesuffix('.o') + '.ko')
                for line in (a.out / 'modules.order').read_text().splitlines()}
for priority, root in enumerate([dm, mali, connectivity, a.out]):
    for f in root.rglob('*.ko'):
        if root == a.out and f not in core_modules and a.out / 'gpu-support' not in f.parents:
            continue
        if pool in f.parents or any(x in f.parts for x in ['images', 'staging', 'stock-vboot', 'depmod-test']):
            continue
        if any(x in str(f) for x in excluded):
            rejected.append(dict(path=str(f), reason='unselected platform variant'))
            continue
        result = subprocess.run(['/usr/sbin/modinfo', '-F', 'vermagic', str(f)],
                                capture_output=True, text=True, check=True)
        if not result.stdout.split() or result.stdout.split()[0] != release:
            rejected.append(dict(path=str(f), reason='different kernel release'))
            continue
        key = (priority, -f.stat().st_mtime_ns)
        if f.name not in selected or key < selected[f.name][0]:
            selected[f.name] = (key, f)
if not selected:
    raise SystemExit('No matching modules')
if ('CONFIG_DEVICE_MODULES_MEDIATEK_WATCHDOG=m\n' in config
        and 'mtk_wdt.ko' not in selected):
    raise SystemExit('Configured MTK watchdog has not been built; refusing an incomplete boot pool')
if pool.exists():
    shutil.rmtree(pool)
pool.mkdir(parents=True)
report = {}
for name, (_, source) in sorted(selected.items()):
    target = pool / name
    subprocess.run(['/usr/lib/llvm-22/bin/llvm-strip', '--strip-debug', str(source),
                    '-o', str(target)], check=True)
    report[name] = str(source)
(pool.parent / 'module-pool-manifest.json').write_text(json.dumps(dict(
    kernel_release=release, modules=report, rejected=rejected), indent=2) + '\n')
print(f'{len(selected)} matching modules -> {pool}; {len(rejected)} unselected/foreign modules rejected')
