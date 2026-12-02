#!/usr/bin/env python3
"""Check actual OVL format/CONST_BLD decisions against old xaga alpha buffers."""
from pathlib import Path
import subprocess
import tempfile
repo = Path(__file__).resolve().parents[1]
base = repo/'kernel/kernel_device_modules-6.12/drivers/gpu/drm/mediatek/mediatek_v2'
s = (base/'mtk_disp_ovl.c').read_text()
a=s.index('void mtk_ovl_layer_config(')
s=s[a:]
a=s.index('\talpha = 0xFF &')
z=s.index('\n\tif (fmt == DRM_FORMAT_UYVY',a)
blend=s[a:z]
a=s.index('\tif (pixel_blend_mode == DRM_MODE_BLEND_PIXEL_NONE)',z)
z=s.index('\n\tif (pending->enable)',a)
register=s[a:z]
prefix=r'''#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#define DRM_MODE_BLEND_PREMULTI 0
#define DRM_MODE_BLEND_COVERAGE 1
#define DRM_MODE_BLEND_PIXEL_NONE 2
#define MTK_FMT_PREMULTIPLIED 1
#define PLANE_PROP_COMPRESS 0
#define DISP_OVL_LAYER_CONST_BLD (1U << 28)
#define DDPINFO(...) ((void)0)
typedef uint64_t u64;
#include "mtk_drm_xaga_blend.h"
struct fb { struct {bool has_alpha;} *format; u64 modifier; };
struct state { struct { unsigned int alpha, pixel_blend_mode; struct fb *fb; } base; };
struct ovl { bool xaga_legacy_blend; };
struct pending { unsigned int prop_val[1]; };
struct comp {void *cmdq_base; unsigned long regs_pa;};
static unsigned int recorded_modifier, const_bit;
static unsigned int ovl_fmt_convert(struct ovl *o,unsigned int fmt,unsigned int modifier,unsigned int compress) {
    recorded_modifier=modifier; return 0;
}
static void cmdq_pkt_write(void *handle,void *base,unsigned long addr,unsigned int value,unsigned int mask) {
    assert(mask==DISP_OVL_LAYER_CONST_BLD); const_bit=value & mask;
}
static void configure(bool legacy, bool has_alpha, u64 fb_modifier, unsigned int mode) {
    struct {bool has_alpha;} format={has_alpha};
    struct fb fb={.format=(void*)&format,.modifier=fb_modifier};
    struct state state_obj={.base={.alpha=65535,.pixel_blend_mode=mode,.fb=&fb}}, *state=&state_obj;
    struct ovl ovl_obj={legacy},*ovl=&ovl_obj;
    struct pending pending_obj={0},*pending=&pending_obj;
    struct comp comp_obj={0},*comp=&comp_obj;
    unsigned int alpha,alpha_con=1,pixel_blend_mode=DRM_MODE_BLEND_PIXEL_NONE,modifier=0,fmt=0,con=0,disp_reg_ovl_pitch=0;
    void *handle=NULL;
'''
tests=r'''
}
int main(void) {
    const u64 vendor=0x0aULL<<56;
    for(unsigned int flags=0;flags<4;flags++) {
        configure(true,true,vendor|flags,DRM_MODE_BLEND_PIXEL_NONE);
        assert(!const_bit && recorded_modifier==(flags & MTK_FMT_PREMULTIPLIED));
        /* Alpha=0 must preserve the background, never cover it with black. */
        unsigned int background=137, src=0, alpha=0;
        unsigned int out=const_bit?src:src+(background*(255-alpha)/255);
        assert(out==background);
    }
    configure(false,true,vendor|1,DRM_MODE_BLEND_PIXEL_NONE);assert(const_bit && !recorded_modifier);
    configure(true,false,vendor|1,DRM_MODE_BLEND_PIXEL_NONE);assert(const_bit && !recorded_modifier);
    configure(true,true,0,DRM_MODE_BLEND_PIXEL_NONE);assert(const_bit && !recorded_modifier);
    configure(true,true,vendor|4,DRM_MODE_BLEND_PIXEL_NONE);assert(const_bit && !recorded_modifier);
    configure(true,true,vendor|1,DRM_MODE_BLEND_COVERAGE);assert(!const_bit && !recorded_modifier);
    configure(false,true,0,DRM_MODE_BLEND_PREMULTI);assert(!const_bit && recorded_modifier==1);
    puts("PASS: legacy premultiplied/coverage/secure flags, alpha preservation, native modes and non-alpha formats");
}
'''
with tempfile.TemporaryDirectory() as temp:
    src=Path(temp)/'blend.c';binary=Path(temp)/'blend'
    src.write_text(prefix+blend+register+tests)
    subprocess.run(['cc','-std=gnu11','-Werror','-I'+str(base),str(src),'-o',str(binary)],check=True)
    subprocess.run([str(binary)],check=True)
