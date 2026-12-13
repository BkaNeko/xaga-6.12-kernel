"""Check first-stage load policy independently of the image verifier."""
import runpy
import unittest
from pathlib import Path

scripts = Path(__file__).resolve().parents[1] / 'scripts'
profile = runpy.run_path(str(scripts / 'prepare-618-profile.py'))
expected_order = profile['expected_order']


class LoadOrderTest(unittest.TestCase):
    def test_legacy_and_current_keypad(self):
        for normal in (True, False):
            canonical = 'modules-load-' + ('normal' if normal else 'recovery') + '.txt'
            manifest = (scripts / canonical).read_text().splitlines()
            pool = {f.removesuffix('.ko'): [] for f in manifest}
            pool.update({name: [] for name in profile['EARLY_INIT']})
            for legacy in (True, False):
                with self.subTest(normal=normal, legacy=legacy):
                    old = manifest.copy()
                    if legacy:
                        old.remove('mtk-kpd.ko')
                    order = expected_order(old, canonical, {'dependencies': pool}, normal)
                    self.assertEqual(order[9:11], ['mtk-pmic-keys-vendor.ko', 'mtk-kpd.ko'])
                    self.assertEqual(order.count('mtk-kpd.ko'), 1)
                    self.assertNotIn('gzvm_hooks.ko', order)

    def test_keypad_dependencies(self):
        pool = {'mtk-pmic-keys-vendor': [], 'mtk-kpd': ['supplier'], 'supplier': []}
        result = expected_order(['mtk-pmic-keys-vendor.ko'], 'modules-load-recovery.txt',
                                {'dependencies': pool}, False)
        self.assertEqual(result, ['mtk-pmic-keys-vendor.ko', 'supplier.ko', 'mtk-kpd.ko'])

    def test_forbidden_dependency_fails(self):
        with self.assertRaisesRegex(ValueError, 'gzvm_hooks'):
            expected_order(['consumer.ko'], 'modules-load-normal.txt',
                           {'dependencies': {'consumer': ['gzvm_hooks']}}, True)


if __name__ == '__main__':
    unittest.main()
