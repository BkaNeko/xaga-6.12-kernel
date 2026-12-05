#!/usr/bin/env python3
"""两层模块分层器（vendor_boot 第一阶段 / vendor_dlkm 第二阶段）。

设计原则（来自 docs/11-bringup-log.md 两条硬规则）：
  1. **发布集里每个模块都必须能成功加载**：Android init 对任意一次 insmod 失败都是致命的
     （直接 `Kernel panic - Attempted to kill init`）。所以每个阶段的发布集都必须是
     「符号可加载闭包」：所有 undefined 符号都能被「内核导出 + 本阶段集合(∪ 第一阶段)」满足。
  2. **白名单与闭包必须按顺序算**：先按白名单/黑名单筛出候选，再在候选集内求闭包；
     否则会出现「依赖被滤掉、依赖方还在」→ Unknown symbol。

分层：
  第一阶段（seed = modules-stage1.txt 白名单）：ufs/phy/cqhci/clk/pinctrl/spmi/pmic-wrap/
      i2c/spi/regulator/dvfsrc/dramc/aee/ipi/mbox/rpmsg/smi/iommu/mtu3+phy/console …
      → 进 vendor_boot 的 vendor ramdisk
  第二阶段（seed = 模块池 - 第一阶段 - 黑名单 - 测试模块）：
      → 进 vendor_dlkm.img；闭包可用「内核 + 第一阶段导出符号 + 第二阶段自身」
        （第一阶段先加载，第二阶段允许依赖它）

用法：
  layer-modules.py --pool DIR[:DIR...] --symvers out/Module.symvers \
                   --stage1-list scripts/modules-stage1.txt \
                   --deny-list  scripts/modules-deny.txt \
                   --outdir out/images/layers [--strict-stage1]
  layer-modules.py --verify --symvers ... --outdir out/images/layers
      # 只校验已生成的两层清单：有任何 shipped 模块符号不闭合 → 退出码 1（打包前的护栏）

产物（--outdir 下）：
  stage1.files / stage2.files   绝对路径清单（供打包脚本按行拷贝）
  stage1.names / stage2.names   模块名清单
  excluded.txt                  未发布模块 + 原因（deny / test / 不闭合 缺哪些符号）
  report.txt                    人类可读报告（数量、大小、跨层依赖）
"""
import argparse
import fnmatch
import os
import subprocess
import sys
import importlib.util
from pathlib import Path

NM = os.environ.get('NM', 'llvm-nm')
spec = importlib.util.spec_from_file_location('module_audit', Path(__file__).with_name('audit-modules.py'))
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)
KMOD = os.environ.get('MODPROBE', '/usr/sbin/modprobe')
# 测试/验证模块：永远不发布
TEST_PATTERNS = ['*kunit*', '*-test.ko', '*_test.ko', '*.*test*.ko',
                 'exynos-hvm.ko', 'ptp_kvm.ko', 'trusty-test.ko', 'of_kunit_helpers.ko']


def die(msg):
    print('layer-modules: ERROR: %s' % msg, file=sys.stderr)
    sys.exit(2)


def read_globs(path):
    """读名单文件：一行一个 glob，# 注释，空白行忽略。"""
    pats = []
    if not path or not os.path.exists(path):
        return pats
    with open(path, encoding='utf-8') as fh:
        for line in fh:
            line = line.split('#', 1)[0].strip()
            if line:
                pats.append(line)
    return pats


def match_any(name, pats):
    return any(fnmatch.fnmatch(name, p) for p in pats)


def read_kernel_symbols(symvers):
    syms = set()
    if not os.path.exists(symvers):
        die('找不到内核符号表: %s' % symvers)
    with open(symvers, encoding='utf-8', errors='replace') as fh:
        for line in fh:
            p = line.split()
            if len(p) >= 3 and p[2] == 'vmlinux':
                syms.add(p[1])
    return syms


def scan(path):
    """Use actual EXPORT_SYMBOL entries and required imports, not all globals."""
    data = audit.read_module(Path(path), KMOD)
    return set(data['exports']), data['strong']


class Model(object):
    def __init__(self, pool_dirs, kernel_syms):
        self.path = {}                 # name -> abs path
        self.kernel = kernel_syms
        self.exports = {}
        self.undef = {}
        self.dup = []
        for d in pool_dirs:
            if not os.path.isdir(d):
                continue
            for f in sorted(os.listdir(d)):
                if not f.endswith('.ko'):
                    continue
                name = f[:-3]
                if name in self.path:
                    self.dup.append((name, d))
                    continue
                self.path[name] = os.path.abspath(os.path.join(d, f))
        for name in sorted(self.path):
            e, u = scan(self.path[name])
            self.exports[name] = e
            self.undef[name] = u

    def dependencies(self, seeds, allowed):
        """Pull real providers into stage 1 before computing loadable order."""
        selected = set(seeds)
        providers = {}
        for mod in allowed:
            for symbol in self.exports[mod]:
                providers.setdefault(symbol, set()).add(mod)
        pending = list(seeds)
        while pending:
            mod = pending.pop()
            for symbol in self.undef[mod] - self.kernel:
                owners = providers.get(symbol, set())
                if len(owners) > 1:
                    die('Ambiguous providers for %s: %s' % (symbol, ' '.join(sorted(owners))))
                for owner in owners - selected:
                    selected.add(owner)
                    pending.append(owner)
        return selected

    def closure(self, selected, avail):
        """不动点：把「未定义符号都能被 avail ∪ selected 导出满足」的候选尽量纳入。"""
        selected = set(selected)
        avail = set(avail)
        changed = True
        while changed:
            changed = False
            cur = set(avail)
            for m in selected:
                cur |= self.exports[m]
            for m in sorted(set(self.path) - selected):
                if self.undef[m] <= cur:
                    selected.add(m)
                    changed = True
        return selected

    def missing(self, mod, others):
        """mod 依赖但 others（含内核符号）提供不了的符号。"""
        avail = set(self.kernel)
        for o in others:
            avail |= self.exports[o]
        return sorted(self.undef[mod] - avail)

    def fuzzy_closure(self, seeds, avail):
        """带「依赖方已入选即可入选」的闭包（处理循环依赖，值等价于可加载性）。"""
        selected = set()
        changed = True
        while changed:
            changed = False
            cur = set(avail)
            for m in selected:
                cur |= self.exports[m]
            for m in sorted(seeds - selected):
                miss = self.undef[m] - cur
                if not miss:
                    selected.add(m)
                    changed = True
                    continue
                # 缺口只能由「同批候选」补：这些候选已在 selected 里就放行（环）
                prov = set()
                for mm in selected:
                    prov |= self.exports[mm]
                if miss <= prov:
                    selected.add(m)
                    changed = True
        return selected


def size_of(paths):
    return sum(os.path.getsize(p) for p in paths)


def write_list(path, lines):
    with open(path, 'w', encoding='utf-8') as fh:
        for l in lines:
            fh.write(l + '\n')


def do_layers(args):
    kernel_syms = read_kernel_symbols(args.symvers)
    pool = []
    for d in args.pool.split(':'):
        if d:
            pool.append(d)
    model = Model(pool, kernel_syms)
    if not model.path:
        die('模块池为空（--pool %s）' % args.pool)

    pool_names = set(model.path)
    stage1_pats = read_globs(args.stage1_list)
    deny_pats = read_globs(args.deny_list)
    if not stage1_pats:
        die('第一阶段白名单为空或不存在: %s' % args.stage1_list)

    # ---- 黑名单 / 测试模块（先算出来：deny 必须优先于白名单，
    #      否则白名单里的通配（如 ufs-mediatek*.ko）会把黑名单模块重新拉回
    #      第一阶段。上机过的真实事故：内核树 ufs-mediatek.ko 与厂商
    #      ufs-mediatek-mod.ko 重复注册 ufshcd-mtk → insmod 失败 → init panic）----
    denied = {m for m in pool_names if match_any(m + '.ko', deny_pats)}
    tests = {m for m in pool_names if match_any(m + '.ko', TEST_PATTERNS)}

    # ---- 白名单 → 第一阶段闭包（排除黑名单/测试）----
    seed1 = {m for m in pool_names if match_any(m + '.ko', stage1_pats)} - denied - tests
    stage1_candidates = model.dependencies(seed1, pool_names - denied - tests)
    stage1 = model.fuzzy_closure(stage1_candidates, kernel_syms)
    # 白名单里因符号不闭合被丢掉的（如未编全的上层框架），默认只报警
    seed1_dropped = sorted(seed1 - stage1)

    # ---- 第二阶段：候选 = 池 - 第一阶段 - 黑名单 - 测试 ----
    seed2 = pool_names - stage1 - denied - tests
    st1_exports = set()
    for m in stage1:
        st1_exports |= model.exports[m]
    # 第一阶段先加载，所以第二阶段允许依赖第一阶段的导出符号
    stage2 = model.fuzzy_closure(seed2, kernel_syms | st1_exports)
    stage2_dropped = sorted(seed2 - stage2)

    # ---- 未发布清单（带原因）----
    excluded = []
    for m in sorted(pool_names - stage1 - stage2):
        if m in denied:
            why = '黑名单'
        elif m in tests:
            why = '测试/验证模块'
        else:
            miss = model.missing(m, stage1 | stage2)
            why = '符号不闭合(缺 %d: %s)' % (len(miss), ' '.join(miss[:4]))
        excluded.append('%s\t%s' % (m, why))

    os.makedirs(args.outdir, exist_ok=True)
    write_list(os.path.join(args.outdir, 'stage1.names'), sorted(stage1))
    write_list(os.path.join(args.outdir, 'stage2.names'), sorted(stage2))
    write_list(os.path.join(args.outdir, 'stage1.files'),
               [model.path[m] for m in sorted(stage1)])
    write_list(os.path.join(args.outdir, 'stage2.files'),
               [model.path[m] for m in sorted(stage2)])
    write_list(os.path.join(args.outdir, 'excluded.txt'), excluded)

    s1 = size_of([model.path[m] for m in stage1])
    s2 = size_of([model.path[m] for m in stage2])
    rep = []
    rep.append('模块池: %d 个（%s）' % (len(pool_names), ', '.join(pool)))
    if model.dup:
        rep.append('重名忽略: %d 个: %s' % (len(model.dup),
                   ' '.join(sorted({n for n, _ in model.dup})[:8])))
    rep.append('第一阶段: %d 个, %.2f MiB（白名单命中 %d 个）'
               % (len(stage1), s1 / 1048576.0, len(seed1)))
    rep.append('第二阶段: %d 个, %.2f MiB' % (len(stage2), s2 / 1048576.0))
    rep.append('不发布: %d 个（黑名单 %d / 测试 %d / 不闭合 %d）'
               % (len(excluded), len(denied), len(tests), len(stage2_dropped)))
    if seed1_dropped:
        rep.append('⚠ 白名单里符号不闭合、已剔除 %d 个: %s'
                   % (len(seed1_dropped), ' '.join(seed1_dropped)))
    # 跨层依赖：第二阶段里依赖第一阶段模块符号的
    cross = []
    for m in sorted(stage2):
        d = [s for s in model.undef[m]
             if any(s in model.exports[x] for x in stage1)]
        if d:
            cross.append(m)
    rep.append('跨层依赖（第二阶段 → 第一阶段）: %d 个: %s'
               % (len(cross), ' '.join(cross[:10]) + (' ...' if len(cross) > 10 else '')))
    with open(os.path.join(args.outdir, 'report.txt'), 'w', encoding='utf-8') as fh:
        fh.write('\n'.join(rep) + '\n')
    print('\n'.join(rep))

    if seed1_dropped and args.strict_stage1:
        print('\nlayer-modules: ERROR: --strict-stage1 且白名单有模块不闭合: %s'
              % ' '.join(seed1_dropped), file=sys.stderr)
        return 1
    return 0


def do_verify(args):
    """护栏：校验已生成的两层清单是否各自符号闭合。任何 shipped 模块不闭合 → 退出码 1。"""
    kernel_syms = read_kernel_symbols(args.symvers)
    pool = [d for d in args.pool.split(':') if d]
    model = Model(pool, kernel_syms)

    def load_names(fn):
        p = os.path.join(args.outdir, fn)
        if not os.path.exists(p):
            die('缺少清单: %s（先跑不带 --verify 的分层）' % p)
        return [l.strip() for l in open(p, encoding='utf-8') if l.strip()]

    stage1 = load_names('stage1.names')
    stage2 = load_names('stage2.names')
    e1 = set().union(*[model.exports[m] for m in stage1]) if stage1 else set()
    e2 = set().union(*[model.exports[m] for m in stage2]) if stage2 else set()

    bad1, bad2 = [], []
    for m in stage1:
        miss = model.undef[m] - (kernel_syms | e1)
        if miss:
            bad1.append((m, sorted(miss)))
    for m in stage2:
        miss = model.undef[m] - (kernel_syms | e1 | e2)
        if miss:
            bad2.append((m, sorted(miss)))

    print('== 符号闭包自检 ==')
    print('  第一阶段 %d 个 / 第二阶段 %d 个' % (len(stage1), len(stage2)))
    for label, bad in (('第一阶段', bad1), ('第二阶段', bad2)):
        if bad:
            print('  ✗ %s 有 %d 个模块符号不闭合（insmod 会失败 → init panic）:' % (label, len(bad)))
            for m, miss in bad[:20]:
                print('     %-34s 缺 %d: %s' % (m, len(miss), ' '.join(miss[:5])))
        else:
            print('  ✓ %s 符号闭合' % label)
    if bad1 or bad2:
        print('layer-modules: ERROR: 符号闭包自检未通过，拒绝打包', file=sys.stderr)
        return 1
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--pool', required=True,
                    help='模块池目录，冒号分隔（如 out/vb-modules:vendor/...）')
    ap.add_argument('--symvers', default='out/Module.symvers')
    ap.add_argument('--stage1-list', default='scripts/modules-stage1.txt')
    ap.add_argument('--deny-list', default='scripts/modules-deny.txt')
    ap.add_argument('--outdir', default='out/images/layers')
    ap.add_argument('--strict-stage1', action='store_true',
                    help='白名单里有模块不闭合时直接失败（默认只警告）')
    ap.add_argument('--verify', action='store_true',
                    help='只校验已生成清单的符号闭合性（打包前护栏）')
    args = ap.parse_args(argv)
    return do_verify(args) if args.verify else do_layers(args)


if __name__ == '__main__':
    sys.exit(main())
