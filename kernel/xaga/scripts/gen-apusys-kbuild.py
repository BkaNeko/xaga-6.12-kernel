#!/usr/bin/env python3
"""Render the two native APU Bazel source sets as deterministic Kbuild lists.

Only list/string/glob/format expressions are interpreted; BUILD files are not
executed. Generated Kbuild C files and comments never become input sources.
"""
import argparse
import ast
import glob
from pathlib import Path


class Build:
    def __init__(self, root):
        self.root = Path(root)
        self.tree = ast.parse((self.root / 'BUILD.bazel').read_text())
        self.assignments = {n.targets[0].id: n.value for n in self.tree.body
                            if isinstance(n, ast.Assign) and isinstance(n.targets[0], ast.Name)}
        self.values = {}

    def value(self, node):
        if isinstance(node, ast.Constant):
            return node.value
        if isinstance(node, (ast.List, ast.Tuple)):
            return [self.value(item) for item in node.elts]
        if isinstance(node, ast.Dict):
            return {self.value(k): self.value(v) for k, v in zip(node.keys, node.values)}
        if isinstance(node, ast.Name):
            if node.id not in self.values:
                self.values[node.id] = self.value(self.assignments[node.id])
            return self.values[node.id]
        if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Add):
            return self.value(node.left) + self.value(node.right)
        if isinstance(node, ast.IfExp):
            return self.value(node.body if self.value(node.test) else node.orelse)
        if isinstance(node, ast.Call):
            if isinstance(node.func, ast.Name) and node.func.id == 'glob':
                patterns = self.value(node.args[0])
                exclude = next((self.value(k.value) for k in node.keywords if k.arg == 'exclude'), [])
                paths = {p for pattern in patterns for p in glob.glob(pattern, root_dir=self.root, recursive=True)}
                omitted = {p for pattern in exclude for p in glob.glob(pattern, root_dir=self.root, recursive=True)}
                return sorted(p for p in paths - omitted if self.is_input(p))
            if isinstance(node.func, ast.Attribute) and node.func.attr == 'format':
                return self.value(node.func.value).format(*(self.value(a) for a in node.args))
        raise ValueError(f'Unsupported BUILD expression: {ast.dump(node)}')

    def is_input(self, name):
        path = self.root / name
        return (path.is_file() and not path.name.endswith('.mod.c') and
                not path.name.startswith('.') and path.resolve().is_relative_to(self.root.resolve()))

    def calls(self, function):
        return [n.value for n in self.tree.body if isinstance(n, ast.Expr) and
                isinstance(n.value, ast.Call) and isinstance(n.value.func, ast.Name) and
                n.value.func.id == function]

    def render(self, name):
        targets = [dict((k.arg, k.value) for k in call.keywords)
                   for call in self.calls('define_mgk_ddk_ko')]
        target = next(t for t in targets if self.value(t['name']) == name)
        source = list(dict.fromkeys(self.value(target['srcs'])))
        if not source or any(not p.endswith('.c') for p in source):
            raise ValueError('Expected a nonempty C source set')
        lines = ['# SPDX-License-Identifier: GPL-2.0',
                 '# Generated from BUILD.bazel by scripts/gen-apusys-kbuild.py.',
                 '# Do not add Kbuild-generated .mod.o files to these lists.',
                 f'obj-$(CONFIG_MTK_APUSYS_SUPPORT) += {name}.o',
                 f'{name}-y := \\']
        lines += ['\t' + p[:-2] + '.o' + (' \\' if i < len(source)-1 else '')
                  for i, p in enumerate(source)]
        if 'conditional_srcs' in target:
            for config, cases in self.value(target['conditional_srcs']).items():
                extra = [p[:-2]+'.o' for p in cases.get(True, []) if p not in source]
                if extra:
                    lines += ['', f'ifneq ($(filter y m,$({config})),)', f'{name}-y += ' + ' '.join(extra), 'endif']
        includes = []
        for call in self.calls('ddk_headers') + self.calls('define_mgk_ddk_ko'):
            field = next((k.value for k in call.keywords if k.arg == 'includes'), None)
            if field is not None:
                includes += self.value(field)
        for inc in dict.fromkeys(includes):
            lines.append(f'ccflags-y += -iquote$(src)/{inc} -I$(src)/{inc}')
        if 'local_defines' in target:
            lines += [f'ccflags-y += -D{define}' for define in self.value(target['local_defines'])]
        if 'copts' in target:
            lines += ['ccflags-y += ' + option for option in self.value(target['copts'])]
        return '\n'.join(lines) + '\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[3] / 'kernel/kernel_device_modules-6.12/drivers/misc/mediatek/apusys'
    for directory, name in [(root, 'apusys'), (root / 'power', 'apu_top')]:
        output = directory / 'xaga-objects.mk'
        result = Build(directory).render(name)
        if args.check:
            if not output.exists() or output.read_text() != result:
                raise SystemExit(f'Generated list is stale: {output}')
        else:
            output.write_text(result)
        print(f'{name}: verified' if args.check else f'{name}: generated')


if __name__ == '__main__':
    main()
