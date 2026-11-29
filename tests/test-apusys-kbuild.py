#!/usr/bin/env python3
"""Ensure repeated APU builds cannot ingest their generated module metadata."""
import importlib.util
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location('generator', Path(__file__).resolve().parents[1] / 'scripts/gen-apusys-kbuild.py')
generator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(generator)


class ApusysBuildTests(unittest.TestCase):
    def test_generated_c_and_commented_globs_never_become_sources(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root/'common').mkdir()
            (root/'common/real.c').touch()
            (root/'common/extra.c').touch()
            (root/'entry.c').touch()
            (root/'BUILD.bazel').write_text('''
common_srcs_list = glob([
    # "common/*.c", # This glob must not be parsed as code.
    "common/real.c",
    "*.c",
])
define_mgk_ddk_ko(name="apu_top", srcs=common_srcs_list)
''')
            clean = generator.Build(root).render('apu_top')
            (root/'apu_top.mod.c').touch()
            (root/'.module-common.c').touch()
            repeated = generator.Build(root).render('apu_top')
            self.assertEqual(clean, repeated)
            self.assertNotIn('extra.o', repeated)
            self.assertNotIn('apu_top.mod.o', repeated)
            self.assertIn('entry.o', repeated)

    def test_platform_defines_follow_available_sources(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            (root/'entry.c').touch()
            (root/'BUILD.bazel').write_text('''
platform_defines = (["MT6895_APUSYS_RV_PLAT_DATA"] if glob(["mt6895.c"]) else [])
define_mgk_ddk_ko(name="apusys", srcs=["entry.c"], local_defines=platform_defines)
''')
            self.assertNotIn('-DMT6895', generator.Build(root).render('apusys'))
            (root/'mt6895.c').touch()
            self.assertIn('-DMT6895_APUSYS_RV_PLAT_DATA', generator.Build(root).render('apusys'))

    def test_module_configuration_includes_conditional_sources(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            (root/'entry.c').touch()
            (root/'qos.c').touch()
            (root/'BUILD.bazel').write_text('''
define_mgk_ddk_ko(name="apusys", srcs=["entry.c"], conditional_srcs={"CONFIG_QOS": {True: ["qos.c"]}})
''')
            text=generator.Build(root).render('apusys')
            self.assertIn('ifneq ($(filter y m,$(CONFIG_QOS)),)', text)
            self.assertIn('apusys-y += qos.o', text)


if __name__ == '__main__':
    unittest.main()
