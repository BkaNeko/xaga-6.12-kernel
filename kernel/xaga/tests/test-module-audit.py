#!/usr/bin/env python3
"""Regression cases that the previous 'global symbols' audit accepted."""
from copy import deepcopy
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

repo = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('audit', repo / 'scripts/audit-modules.py')
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


def module(name, imports=None, exports=None):
    imports = {'module_layout': 0x22, 'kernel_api': 0x11, **(imports or {})}
    return dict(path=name, imports=imports, exports=exports or {}, strong=set(imports)-{'module_layout'},
                weak=set(), namespaces={}, gpl=set(),
                info={'name': [name], 'vermagic': ['6.12.38-4k SMP modversions aarch64'], 'license': ['GPL']})


class ModuleAuditTests(unittest.TestCase):
    def validate(self, modules):
        modules = deepcopy(modules)
        with tempfile.TemporaryDirectory() as directory:
            symvers = Path(directory) / 'Module.symvers'
            symvers.write_text('0x11\tkernel_api\tvmlinux\tEXPORT_SYMBOL\n'
                               '0x22\tmodule_layout\tvmlinux\tEXPORT_SYMBOL\n'
                               '0x33\tmodular_api\tdrivers/optional.ko\tEXPORT_SYMBOL\n')
            with patch.object(audit, 'read_module', side_effect=lambda p, _: modules[p.stem]):
                return audit.validate([Path(n+'.ko') for n in modules], symvers, 'unused')

    def test_real_dependency_orders_provider_first(self):
        result = self.validate({'consumer': module('consumer', {'vendor_api': 7}),
                                'provider': module('provider', exports={'vendor_api': 7})})
        self.assertFalse(result['errors'])
        self.assertLess(result['order'].index('provider'), result['order'].index('consumer'))

    def test_unexported_global_cannot_provide_import(self):
        result = self.validate({'consumer': module('consumer', {'private_helper': 7}),
                                'other': module('other')})
        self.assertIn('missing_provider', {e['issue'] for e in result['errors']})

    def test_kernel_module_table_is_not_a_builtin(self):
        result = self.validate({'consumer': module('consumer', {'modular_api': 0x33})})
        self.assertEqual(result['errors'][0]['issue'], 'missing_provider')

    def test_crc_error_including_module_layout(self):
        for symbol in ('kernel_api', 'module_layout'):
            result = self.validate({'consumer': module('consumer', {symbol: 99})})
            self.assertEqual(result['errors'][0]['issue'], 'crc')
            self.assertEqual(result['errors'][0]['symbol'], symbol)

    def test_duplicate_exports_and_internal_names(self):
        a = module('same', exports={'vendor_api': 7})
        b = module('same', exports={'vendor_api': 7})
        result = self.validate({'a': a, 'b': b})
        self.assertEqual({e['issue'] for e in result['errors']}, {'duplicate_export', 'duplicate_module_name'})

    def test_cycle_cannot_be_force_ordered(self):
        result = self.validate({'a': module('a', {'b_api': 2}, {'a_api': 1}),
                                'b': module('b', {'a_api': 1}, {'b_api': 2})})
        self.assertIn('dependency_cycle', {e['issue'] for e in result['errors']})

    def test_namespace_and_gpl_requirements(self):
        consumer = module('consumer', {'vendor_api': 7})
        consumer['info']['license'] = ['Proprietary']
        provider = module('provider', exports={'vendor_api': 7})
        provider['namespaces'] = {'vendor_api': 'VENDOR'}
        provider['gpl'] = {'vendor_api'}
        result = self.validate({'consumer': consumer, 'provider': provider})
        self.assertEqual({e['issue'] for e in result['errors']}, {'namespace', 'gpl_only'})

    def test_common_symbols_are_rejected_by_the_module_loader(self):
        consumer = module('consumer')
        consumer['common'] = {'tentative_definition'}
        result = self.validate({'consumer': consumer})
        self.assertEqual(result['errors'][0]['issue'], 'common_symbol')

    def test_optional_weak_is_explicitly_reported(self):
        consumer = module('consumer')
        consumer['weak'] = {'optional_hook'}
        result = self.validate({'consumer': consumer})
        self.assertFalse(result['errors'])
        self.assertEqual(result['weak_missing'], {'consumer': ['optional_hook']})


if __name__ == '__main__':
    unittest.main()
