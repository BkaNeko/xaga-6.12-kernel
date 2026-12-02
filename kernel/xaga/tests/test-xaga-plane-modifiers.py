#!/usr/bin/env python3
"""Exercise the real DRM format check with xaga's advertised modifiers."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
base = repo / 'kernel/kernel_device_modules-6.12/drivers/gpu/drm/mediatek/mediatek_v2'
plane = (base / 'mtk_drm_plane.c').read_text()
header = (base / 'mtk_drm_plane.h').read_text()
core = (repo / 'kernel/drivers/gpu/drm/drm_plane.c').read_text()

def block(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin) + len(end)]

tables = block(plane, 'static const u32 formats[]', '\n};')
tables += '\n' + block(header, 'enum MTK_FMT_MODIFIER', '\n};')
tables += '\n' + block(plane, '#define XAGA_FMT_MOD_VENDOR', '\n};')
check = block(core, 'bool drm_plane_has_format(', '\n}')
gate = plane[plane.index('const u64 *modifiers = NULL;', plane.index('int mtk_plane_init(')):]
gate = gate[:gate.index('\n\terr = drm_universal_plane_init(')].replace('\n\tint err;', '')
assert 'ARRAY_SIZE(formats), modifiers,' in plane

prefix = r'''
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#define __user
#include <drm/drm_fourcc.h>
typedef uint32_t u32;
typedef uint64_t u64;
#define ARRAY_SIZE(a) (sizeof(a) / sizeof((a)[0]))
static bool mt6895, xaga;
static void *of_root;
static bool of_machine_is_compatible(const char *name)
{ assert(!strcmp(name, "mediatek,MT6895")); return mt6895; }
static bool of_property_read_bool(void *node, const char *name)
{ assert(node == of_root && !strcmp(name, "xaga,dt-ver")); return xaga; }
struct drm_plane;
struct drm_plane_funcs {
    bool (*format_mod_supported)(struct drm_plane *, u32, u64);
};
struct drm_plane {
    const u32 *format_types;
    unsigned int format_count;
    const u64 *modifiers;
    unsigned int modifier_count;
    const struct drm_plane_funcs *funcs;
};
'''
suffix = r'''
int main(void)
{
    const struct drm_plane_funcs funcs = {};
    const u64 linear[] = {DRM_FORMAT_MOD_LINEAR};
    struct drm_plane plane = {formats, ARRAY_SIZE(formats), linear, 1, &funcs};
    /* Reproduce the original failure with 6.12's default LINEAR list. */
    assert(!drm_plane_has_format(&plane, DRM_FORMAT_ABGR8888, 0x0a00000000000001ULL));
    for (int board = 0; board < 4; board++) {
        mt6895 = board & 1;
        xaga = board & 2;
        const u64 *mods = select_modifiers();
        assert((mods != NULL) == (mt6895 && xaga));
        plane.modifiers = mods ? mods : linear;
        plane.modifier_count = 1;
        if (mods) {
            plane.modifier_count = 0;
            while (mods[plane.modifier_count] != DRM_FORMAT_MOD_INVALID)
                plane.modifier_count++;
            assert(plane.modifier_count == 5);
        }
        assert(drm_plane_has_format(&plane, DRM_FORMAT_ABGR8888, DRM_FORMAT_MOD_LINEAR));
        for (u64 flags = 0; flags < 4; flags++)
            assert(drm_plane_has_format(&plane, DRM_FORMAT_ABGR8888,
                0x0a00000000000000ULL | flags) == (mt6895 && xaga));
        assert(!drm_plane_has_format(&plane, DRM_FORMAT_ABGR8888, 0x0a00000000000004ULL));
        assert(!drm_plane_has_format(&plane, DRM_FORMAT_ABGR8888, 0x0800000000000001ULL));
        assert(!drm_plane_has_format(&plane, 0xdeadbeef, DRM_FORMAT_MOD_LINEAR));
    }
    puts("PASS: reproduced atomic format rejection, xaga modifiers accepted, other boards/formats/modifiers unchanged");
}
'''
with tempfile.TemporaryDirectory(prefix='xaga-plane-modifiers-') as tmp:
    tmp = Path(tmp)
    shutil.copytree(repo / 'kernel/include/uapi/drm', tmp / 'drm')
    c = tmp / 'test.c'
    c.write_text(prefix + tables + '\n' + check +
                 '\nstatic const u64 *select_modifiers(void) {\n' + gate +
                 '\nreturn modifiers;\n}\n' + suffix)
    exe = tmp / 'test'
    subprocess.run([os.environ.get('CC', 'cc'), '-std=gnu11', '-Wall', '-Werror',
                    '-I' + str(tmp), str(c), '-o', str(exe)], check=True)
    subprocess.run([str(exe)], check=True)
