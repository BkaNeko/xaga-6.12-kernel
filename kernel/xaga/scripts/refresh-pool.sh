#!/bin/bash
# 重建模块池 out/vb-modules
# 规则：优先取 vendor/ 下的 .ko（含 kernel/kernel_device_modules-6.12）；out/ 只用来补齐
# 内核树内的 in-tree 模块。排除：打包产物目录(images/staging/depmod-test)、dummy 空桩、
# -test 验证模块。同名多份时取「优先级最高 + 最新」。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$WS"
python3 - <<'PY'
import os,subprocess,shutil
WS=os.getcwd()
STRIP=os.environ.get('STRIP') or shutil.which('llvm-strip') or 'llvm-strip'   # XAGA-PORT: 宿主工具链优先
out=os.path.join(WS,'out/vb-modules')
shutil.rmtree(out,ignore_errors=True); os.makedirs(out,exist_ok=True)

BAD=('/vb-modules/','/staging/','/dummy/','out/images/','out/depmod-test/','/.tmp_','/modules-bak/')

def priority(path):
    # 保持旧行为：device_modules 优先于外部 vendor 模块，out/ 只作兜底
    if path.startswith('kernel/kernel_device_modules-6.12'): return 0
    if path.startswith('vendor'): return 1
    return 2

best={}
for base in ('kernel','vendor','out'):
    for root,_,fs in os.walk(base):
        r=root.replace(os.sep,'/')+'/'
        if any(b in r for b in BAD): continue
        for f in fs:
            if not f.endswith('.ko') or f.endswith('-test.ko'): continue
            p=os.path.join(root,f); m=os.path.getmtime(p)
            key=(priority(root),-m)
            if f not in best or key<best[f][0]: best[f]=(key,p)

n=0
for f,(k,p) in best.items():
    dst=os.path.join(out,f)
    r=subprocess.run([STRIP,'--strip-debug',p,'-o',dst],capture_output=True)
    if r.returncode!=0: shutil.copy2(p,dst)
    n+=1
print(f"模块池已重建: {n} 个 .ko -> out/vb-modules")
PY
