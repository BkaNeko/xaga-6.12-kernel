#!/usr/bin/env python3
"""Validate actual module exports, CRCs and load order against an unchanged kernel.

Requires kmod, llvm-nm and pyelftools. Module.symvers entries for loadable
kernel modules are not built-ins: their actual .ko must be present too.
"""
import argparse
from collections import defaultdict
import json
from pathlib import Path
import shutil
import struct
import subprocess
import sys
from elftools.elf.elffile import ELFFile


def command(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.PIPE)


def versions(kmod, option, path):
    result = {}
    for line in command(kmod, option, str(path)).splitlines():
        crc, name = line.split()
        result[name] = int(crc, 16)
    return result


def read_module(path, kmod):
    imports = versions(kmod, '--show-modversions', path)
    has_exports = False
    with path.open('rb') as stream:
        elf = ELFFile(stream)
        if elf['e_machine'] != 'EM_AARCH64' or elf['e_type'] != 'ET_REL':
            raise ValueError(f'{path}: not an AArch64 relocatable module')
        # Older host kmod only reports __versions. Rust symbol names require
        # CONFIG_EXTENDED_MODVERSIONS; read its paired ELF sections directly.
        ext_names = elf.get_section_by_name('__version_ext_names')
        ext_crcs = elf.get_section_by_name('__version_ext_crcs')
        if ext_names is not None or ext_crcs is not None:
            if ext_names is None or ext_crcs is None:
                raise ValueError(f'{path}: incomplete extended modversions')
            raw_names = ext_names.data()
            if raw_names and not raw_names.endswith(b'\0'):
                raise ValueError(f'{path}: unterminated extended modversions')
            names = raw_names.rstrip(b'\0').split(b'\0') if raw_names.rstrip(b'\0') else []
            raw = ext_crcs.data()
            if len(raw) != len(names) * 4:
                raise ValueError(f'{path}: inconsistent extended modversions')
            for name, (crc,) in zip(names, struct.iter_unpack('<I', raw)):
                name = name.decode()
                if name in imports and imports[name] != crc:
                    raise ValueError(f'{path}: conflicting CRC for {name}')
                imports[name] = crc
        symtab = elf.get_section_by_name('.symtab')
        if symtab is None:
            raise ValueError(f'{path}: missing symbol table')
        strong, weak, namespaces, gpl, common = set(), set(), {}, set(), set()
        for sym in symtab.iter_symbols():
            name = sym.name
            index = sym['st_shndx']
            if index == 'SHN_COMMON' and name:
                common.add(name)
            if index == 'SHN_UNDEF' and name:
                (weak if sym['st_info']['bind'] == 'STB_WEAK' else strong).add(name)
            if not isinstance(index, int):
                continue
            section = elf.get_section(index)
            if name.startswith('__kstrtabns_'):
                offset = sym['st_value'] - section['sh_addr']
                namespaces[name.removeprefix('__kstrtabns_')] = section.data()[offset:].split(b'\0', 1)[0].decode()
            if name.startswith('__ksymtab_'):
                has_exports = True
            if name.startswith('__ksymtab_') and 'ksymtab_gpl' in section.name:
                gpl.add(name.removeprefix('__ksymtab_'))
        info = defaultdict(list)
        section = elf.get_section_by_name('.modinfo')
        if section:
            for entry in section.data().split(b'\0'):
                if b'=' in entry:
                    key, value = entry.decode().split('=', 1)
                    info[key].append(value)
    exports = versions(kmod, '--show-exports', path) if has_exports else {}
    return dict(path=str(path.resolve()), imports=imports, exports=exports,
                strong=strong, weak=weak, namespaces=namespaces, gpl=gpl, common=common, info=info)


def validate(paths, symvers, kmod):
    kernel = {}
    for line in symvers.read_text().splitlines():
        fields = line.split()
        if len(fields) >= 4 and fields[2] == 'vmlinux':
            kernel[fields[1]] = (int(fields[0], 16), fields[3], fields[4] if len(fields) > 4 else '')
    if not kernel:
        raise ValueError('No vmlinux exports in kernel symbol table')
    modules = {p.stem: read_module(p, kmod) for p in paths}
    providers = defaultdict(dict)
    identities = defaultdict(list)
    for name, module in modules.items():
        identities[(module['info'].get('name') or [name])[0].replace('-', '_')].append(name)
        for symbol, crc in module['exports'].items():
            providers[symbol][name] = crc
    errors, weak_missing = [], {}
    dependencies = {name: set() for name in modules}
    vermagic = set()
    for identity, names in identities.items():
        if len(names) > 1:
            errors.append(dict(issue='duplicate_module_name', identity=identity, modules=names))
    for symbol, owners in providers.items():
        if len(owners) > 1 or symbol in kernel:
            errors.append(dict(issue='duplicate_export', symbol=symbol, providers=sorted(owners)))
    for name, module in modules.items():
        for symbol in sorted(module.get('common', [])):
            errors.append(dict(issue='common_symbol', module=name, symbol=symbol))
        vermagic.update(module['info'].get('vermagic', []))
        if not module['info'].get('vermagic'):
            errors.append(dict(issue='missing_vermagic', module=name))
        for symbol in sorted(module['strong'] | module['imports'].keys()):
            owner = None
            if symbol in kernel:
                crc, kind, namespace = kernel[symbol]
            elif len(providers[symbol]) == 1:
                owner, crc = next(iter(providers[symbol].items()))
                other = modules[owner]
                kind = 'EXPORT_SYMBOL_GPL' if symbol in other['gpl'] else 'EXPORT_SYMBOL'
                namespace = other['namespaces'].get(symbol, '')
            else:
                errors.append(dict(issue='missing_provider', module=name, symbol=symbol))
                continue
            if module['imports'].get(symbol) != crc:
                errors.append(dict(issue='crc', module=name, symbol=symbol,
                                   actual=module['imports'].get(symbol), expected=crc))
            if namespace and namespace not in module['info'].get('import_ns', []):
                errors.append(dict(issue='namespace', module=name, symbol=symbol, namespace=namespace))
            licenses = module['info'].get('license', [])
            if 'GPL' in kind and not any(value in ('GPL', 'GPL v2', 'GPL and additional rights', 'Dual BSD/GPL', 'Dual MIT/GPL', 'Dual MPL/GPL') for value in licenses):
                errors.append(dict(issue='gpl_only', module=name, symbol=symbol))
            if owner and owner != name:
                dependencies[name].add(owner)
        # Unresolved weak symbols load as NULL; report them explicitly. The
        # caller decides whether an optional hook is appropriate for the device.
        missing = sorted(s for s in module['weak'] if s not in kernel and not providers[s])
        if missing:
            weak_missing[name] = missing
        for symbol in module['weak']:
            if len(providers[symbol]) == 1:
                owner = next(iter(providers[symbol]))
                if owner != name:
                    dependencies[name].add(owner)
    if len(vermagic) != 1:
        errors.append(dict(issue='vermagic', values=sorted(vermagic)))
    order, pending = [], {name: set(deps) for name, deps in dependencies.items()}
    while pending:
        ready = sorted(name for name, deps in pending.items() if not deps)
        if not ready:
            errors.append(dict(issue='dependency_cycle', modules=sorted(pending)))
            break
        order.extend(ready)
        for name in ready:
            del pending[name]
        for deps in pending.values():
            deps.difference_update(ready)
    return dict(modules=len(modules), builtin_exports=len(kernel), vermagic=sorted(vermagic),
                errors=errors, weak_missing=weak_missing, order=order,
                files={name: m['path'] for name, m in modules.items()},
                dependencies={n: sorted(d) for n, d in dependencies.items()})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    parser.add_argument('symvers', type=Path, nargs='?', default=Path('out/Module.symvers'))
    parser.add_argument('--manifest', type=Path, action='append', default=[],
                        help='Audit the union of absolute-path module manifests')
    parser.add_argument('--report', type=Path)
    parser.add_argument('--load-order', type=Path)
    args = parser.parse_args()
    kmod = shutil.which('modprobe') or '/usr/sbin/modprobe'
    paths = sorted(args.directory.glob('*.ko'))
    if args.manifest:
        unique = {}
        for manifest in args.manifest:
            for line in manifest.read_text().splitlines():
                if not line.strip() or line.lstrip().startswith('#'):
                    continue
                path = Path(line.strip()).resolve(strict=True)
                if path.name in unique and unique[path.name] != path:
                    raise ValueError(f'Duplicate module filename: {path.name}')
                unique[path.name] = path
        paths = sorted(unique.values())
    result = validate(paths, args.symvers, kmod)
    if args.report:
        args.report.write_text(json.dumps(result, indent=2, ensure_ascii=False) + '\n')
    if args.load_order:
        if result['errors']:
            args.load_order.unlink(missing_ok=True)
        else:
            args.load_order.write_text(''.join(n + '.ko\n' for n in result['order']))
    print(f"Modules: {result['modules']}; errors: {len(result['errors'])}; unresolved weak imports: {len(result['weak_missing'])}")
    for error in result['errors'][:30]:
        print(json.dumps(error, ensure_ascii=False))
    return bool(result['errors'])


if __name__ == '__main__':
    sys.exit(main())
