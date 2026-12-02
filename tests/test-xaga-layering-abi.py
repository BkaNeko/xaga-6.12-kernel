#!/usr/bin/env python3
"""Run the real xaga layering thunk with host mocks for DRM and user copies."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
base = repo / 'kernel/kernel_device_modules-6.12/drivers/gpu/drm/mediatek/mediatek_v2'
mml = '\n'.join(line for line in (base.parent / 'mml/mtk-mml.h').read_text().splitlines()
                if not line.startswith('#include'))
source = (base / 'mtk_layering_rule_base.c').read_text()
start = source.index('/* Native kernel buffers passed to the layering engine')
handler = source[start:source.index('int mtk_layering_rule_ioctl(', start)]
driver = (base / 'mtk_drm_drv.c').read_text()
start = driver.index('static long mtk_drm_unlocked_ioctl(')
wrapper = driver[start:driver.index('\n}\n', start) + 2]
prefix = r'''
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#define IS_ENABLED(x) 0
#define static_assert _Static_assert
#define BIT(n) (1UL << (n))
#define __user
#define GFP_KERNEL 0
#define DRM_IOCTL_NR(n) _IOC_NR(n)
#define DRM_AUTH 1
#define DRM_RENDER_ALLOW 2
#define mutex_lock(x) ((void)(x))
#define mutex_unlock(x) ((void)(x))
#define array_size(n, s) ((size_t)(n) * (s))
#define u64_to_user_ptr(p) ((void *)(uintptr_t)(p))
#define IS_ERR(p) ((uintptr_t)(p) >= (uintptr_t)-4095)
#define PTR_ERR(p) ((intptr_t)(p))
#define pr_info_once(...) printf(__VA_ARGS__)
typedef uint32_t u32;
typedef uint64_t u64;
typedef uint16_t u16;
'''
setup = r'''
#include <drm/mediatek_drm.h>
#include "mtk_drm_xaga_legacy.h"
#include "mtk_drm_xaga_convert.h"
struct drm_device { int unused; };
struct drm_file { int unused; };
struct file { struct drm_file *private_data; };
static struct drm_mtk_layering_info layering_info;
static int layering_rule_lock, fail_kcalloc, fail_engine, engine_calls, allocated;
static bool board_match = true;
static void *vmem[32];
static void *alloc_mem(size_t size)
{
    void *p = calloc(1, size);
    assert(p);
    allocated++;
    return p;
}
static void *kzalloc(size_t size, int flags) { return alloc_mem(size); }
static void *kcalloc(size_t count, size_t size, int flags)
{
    if (fail_kcalloc) { fail_kcalloc = 0; return NULL; }
    return alloc_mem(count * size);
}
static void kfree(void *p) { if (p) { allocated--; free(p); } }
static void *memdup_user(const void *p, size_t size)
{
    if (!p) return (void *)(intptr_t)-EFAULT;
    void *q = alloc_mem(size);
    memcpy(q, p, size);
    return q;
}
static int copy_from_user(void *dst, const void *src, size_t size)
{ if (!src) return 1; memcpy(dst, src, size); return 0; }
static int copy_to_user(void *dst, const void *src, size_t size)
{ if (!dst) return 1; memcpy(dst, src, size); return 0; }
static void *new_vmem(size_t size)
{
    void *p = alloc_mem(size);
    for (int i = 0; i < 32; i++) if (!vmem[i]) { vmem[i] = p; return p; }
    abort();
}
static bool is_vmalloc_addr(const void *p)
{ for (int i = 0; i < 32; i++) if (p && vmem[i] == p) return true; return false; }
static void vfree(void *p)
{
    for (int i = 0; i < 32; i++) if (p && vmem[i] == p) {
        vmem[i] = NULL; kfree(p); return;
    }
    abort();
}
static int layering_rule_start(struct drm_mtk_layering_info *info, int mode, struct drm_device *dev)
{
    engine_calls++;
    assert(mode == 2 && info->layer_num[0] == 2);
    assert(info->layer_num[3] == 0 && info->gles_head[3] == -1 && info->gles_tail[3] == -1);
    assert(info->disp_list == 1);
    assert(info->input_config[0][0].ovl_id == 7 && info->input_config[0][1].ovl_id == 8);
    assert(info->input_config[0][0].compress == 1 && info->input_config[0][1].secure == 1);
    assert(info->input_config[0][1].buffer_alloc_id == 0);
    assert(info->mml_cfg[0][0].src.plane_offset[1] == 1234);
    assert(info->mml_cfg[0][1].src.width == 640);
    assert(!info->mml_cfg[0][1].seg_map.width);
    assert(info->mml_cfg[0][0].mode == MML_MODE_MDP_DECOUPLE);
    for (int i = 0; i < LYE_CRTC; i++)
        assert(!layering_info.input_config[i] && !layering_info.mml_cfg[i]);
    if (fail_engine) return -EFAULT;
    layering_info.input_config[0] = new_vmem(2 * sizeof(struct drm_mtk_layer_config));
    layering_info.mml_cfg[0] = new_vmem(2 * sizeof(struct mml_frame_info));
    info->input_config[0][0].ovl_id = 3;
    info->input_config[0][1].ovl_id = 4;
    info->mml_cfg[0][1].src.width = 800;
    info->hrt_idx = 5;
    info->hrt_weight = 400;
    return 0;
}
static long drm_ioctl_kernel(struct file *file,
    int (*fn)(struct drm_device *, void *, struct drm_file *), void *data, u32 flags)
{
    assert(flags == (DRM_AUTH | DRM_RENDER_ALLOW));
    return fn(NULL, data, file->private_data);
}
static long drm_ioctl(struct file *file, unsigned int cmd, unsigned long arg) { return 321; }
static void *of_root;
static bool of_machine_is_compatible(const char *s) { return board_match; }
static bool of_property_read_bool(void *node, const char *s) { return board_match; }
'''
suffix = r'''
int main(void)
{
    struct xaga_layer_config layers[2] = {
        {.ovl_id = 7, .compress = 1, .src_width = 1080},
        {.ovl_id = 8, .secure = 1, .src_width = 640},
    };
    struct xaga_mml_frame_info mml[2] = {};
    struct xaga_layering_info info = {};
    struct drm_file priv = {};
    struct file file = {.private_data = &priv};
    unsigned int cmd = DRM_IOWR(DRM_COMMAND_BASE + DRM_MTK_LAYERING_RULE, struct xaga_layering_info);
    unsigned int native_cmd = DRM_IOCTL_MTK_LAYERING_RULE;
    mml[0].src.plane_offset[1] = 1234;
    mml[0].mode = 4;
    mml[1].src.width = 640;
    mml[1].layer_id = 9;
    info.input_config[0] = (uintptr_t)layers;
    info.mml_cfg[0] = (uintptr_t)mml;
    info.layer_num[0] = 2;
    for (int i = 0; i < 3; i++) info.gles_head[i] = info.gles_tail[i] = -1;
    assert(_IOC_SIZE(cmd) == 128 && _IOC_SIZE(native_cmd) != 128);
    assert(!mtk_drm_unlocked_ioctl(&file, cmd, (uintptr_t)&info));
    assert(layers[0].ovl_id == 3 && layers[1].ovl_id == 4);
    assert(layers[0].compress == 1 && layers[1].secure == 1);
    assert(mml[1].src.width == 800 && mml[1].layer_id == 9);
    assert(mml[0].mode == 4);
    assert(xaga_mml_mode_from_native(MML_MODE_APUDC) == -1);
    assert(info.hrt_idx == 5 && info.hrt_weight == 400);
    assert(allocated == 0);
    assert(mtk_drm_unlocked_ioctl(&file, native_cmd, 0) == 321);
    board_match = false;
    assert(mtk_drm_unlocked_ioctl(&file, cmd, 0) == 321);
    board_match = true;
    assert(mtk_drm_unlocked_ioctl(&file, cmd, 0) == -EFAULT);
    info.layer_num[0] = -1;
    assert(mtk_drm_unlocked_ioctl(&file, cmd, (uintptr_t)&info) == -EINVAL && allocated == 0);
    info.layer_num[0] = 2;
    fail_kcalloc = 1;
    assert(mtk_drm_unlocked_ioctl(&file, cmd, (uintptr_t)&info) == -ENOMEM && allocated == 0);
    mml[0].dest_cnt = 3;
    assert(mtk_drm_unlocked_ioctl(&file, cmd, (uintptr_t)&info) == -EINVAL && allocated == 0);
    mml[0].dest_cnt = 0;
    layers[0].ovl_id = 7; layers[1].ovl_id = 8; mml[1].src.width = 640;
    layering_info.input_config[0] = (void *)0x1234;
    fail_engine = 1;
    assert(mtk_drm_unlocked_ioctl(&file, cmd, (uintptr_t)&info) == -EFAULT && allocated == 0);
    assert(engine_calls == 2);
    puts("PASS: 128/60-byte ABI, two-layer stride, MML conversion, copyback, dispatch and cleanup");
}
'''
with tempfile.TemporaryDirectory(prefix='xaga-layering-test-') as tmp:
    tmp = Path(tmp)
    shutil.copytree(repo / 'kernel/include/uapi/drm', tmp / 'drm')
    c = tmp / 'test.c'
    c.write_text(prefix + mml + setup + handler + wrapper + suffix)
    exe = tmp / 'test'
    subprocess.run([os.environ.get('CC', 'cc'), '-std=gnu11', '-Wall', '-Werror',
                    '-I' + str(repo / 'kernel/kernel_device_modules-6.12/include/uapi'),
                    '-I' + str(tmp), '-I' + str(base),
                    str(c), '-o', str(exe)], check=True)
    subprocess.run([str(exe)], check=True)
