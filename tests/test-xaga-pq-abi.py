#!/usr/bin/env python3
"""Exercise the actual xaga PQ converters and ioctl dispatch with guarded old buffers."""
from pathlib import Path
import subprocess
import tempfile
repo = Path(__file__).resolve().parents[1]
base = repo / 'kernel/kernel_device_modules-6.12/drivers/gpu/drm/mediatek/mml'
mml = '\n'.join(l for l in (base / 'mtk-mml.h').read_text().splitlines() if not l.startswith('#include'))
pq = '\n'.join(l for l in (base / 'mtk-mml-pq.h').read_text().splitlines() if not l.startswith('#include'))
core = (base / 'mtk-mml-pq-core.c').read_text()
a = core.index('static long mml_pq_ioctl(')
dispatch = core[a:core.index('static long mml_pq_compat_ioctl(', a)]
prefix = r'''#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include <errno.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>
#define static_assert _Static_assert
#define __user
#define IS_ENABLED(x) 0
#define BIT(n) (1UL << (n))
typedef uint8_t u8;
typedef uint16_t u16;
typedef uint32_t u32;
typedef uint64_t u64;
static int copy_from_user(void *d, const void *s, size_t n) { if (!s) return n; memcpy(d,s,n); return 0; }
static int copy_to_user(void *d, const void *s, size_t n) { if (!d) return n; memcpy(d,s,n); return 0; }
'''
setup = r'''
#include "mtk-mml-pq-xaga.h"
struct file { int unused; };
static bool board = true;
static int of_root, called, old;
#define of_machine_is_compatible(s) board
#define of_property_read_bool(r,s) board
#define mml_pq_msg(...) ((void)0)
#define HANDLER(name, n) static int mml_pq_##name##_ioctl(unsigned long arg, bool legacy) { called=n; old=legacy; return n; }
HANDLER(tile_init,1)
HANDLER(comp_config,2)
HANDLER(aal_readback,3)
HANDLER(hdr_readback,4)
#define OTHER(name) static int mml_pq_##name##_ioctl(unsigned long arg) { return 5; }
OTHER(wrot_callback)
OTHER(clarity_readback)
OTHER(dc_readback)
static void *guarded(size_t n) {
    size_t page = sysconf(_SC_PAGESIZE);
    char *p = mmap(NULL,page*2,PROT_READ|PROT_WRITE,MAP_PRIVATE|MAP_ANONYMOUS,-1,0);
    assert(p != MAP_FAILED && n < page);
    assert(!mprotect(p+page,page,PROT_NONE));
    return p+page-n;
}
'''
tests = r'''
int main(void) {
    assert(XAGA_PQ_TILE_INIT == 0xc1d05700);
    assert(XAGA_PQ_COMP_CONFIG == 0xc1d05701);
    assert(XAGA_PQ_AAL_READBACK == 0xc1c05702);
    assert(XAGA_PQ_HDR_READBACK == 0xc1c05703);
    unsigned int cmds[] = {XAGA_PQ_TILE_INIT,XAGA_PQ_COMP_CONFIG,XAGA_PQ_AAL_READBACK,XAGA_PQ_HDR_READBACK};
    unsigned int native[] = {MML_PQ_IOC_TILE_INIT,MML_PQ_IOC_COMP_CONFIG,MML_PQ_IOC_AAL_READBACK,MML_PQ_IOC_HDR_READBACK};
    for (int i=0;i<4;i++) {
        assert(mml_pq_ioctl(NULL,cmds[i],0)==i+1 && called==i+1 && old);
        assert(mml_pq_ioctl(NULL,native[i],0)==i+1 && !old);
        board=false; assert(mml_pq_ioctl(NULL,cmds[i],0)==-ENOTTY); board=true;
        assert(mml_pq_ioctl(NULL,cmds[i]^(1U<<16),0)==-ENOTTY);
    }
    struct mml_frame_info info = {0};
    info.mode=MML_MODE_MDP_DECOUPLE; info.src.width=1920;
    info.dest_cnt=2; info.dest[1].data.width=1080; info.dest[1].pq_config.en_hdr=true;
    struct mml_frame_size frames[2]={{1920,1080},{1080,2400}};
    struct mml_pq_param param[2] = {0};
    for (int i=0;i<2;i++) {
        param[i].enable=0x123+i; param[i].layer_id=9+i;
        param[i].video_param.video_id=77+i; param[i].video_param.qpsum=-90-i;
        param[i].video_param.ishdr2sdr=true; param[i].user_info=2+i;
        param[i].app_hint=0xdeadbeef;
    }
    struct xaga_pq_tile_job *tile=guarded(sizeof(*tile));
    memset(tile,0x5a,sizeof(*tile)); tile->result_job_id=42; tile->result=(void*)0x87654321;
    assert(!xaga_pq_job_out(tile,true,51,&info,frames,param));
    assert(tile->result_job_id==42 && tile->result==(void*)0x87654321);
    assert(tile->new_job_id==51 && tile->info.mode==4 && tile->info.src.width==1920);
    assert(tile->info.layer_id==9 && tile->info.dest[1].pq_config.en_hdr);
    assert(tile->dst[1].height==2400);
    for (int i=0;i<2;i++) {
        assert(tile->param[i].enable==0x123+i && tile->param[i].user_info==2+i);
        assert(tile->param[i].video_param.video_id==77+i && tile->param[i].video_param.qpsum==-90-i);
    }
    struct xaga_pq_readback_job *rb=guarded(sizeof(*rb));
    memset(rb,0x5a,sizeof(*rb));
    assert(!xaga_pq_job_out(rb,false,52,&info,frames,param));
    assert(rb->new_job_id==52 && rb->info.src.width==1920 && rb->param[1].user_info==3);
    assert(rb->result_job_id==0x5a5a5a5a);
    struct mml_pq_comp_config_job in;
    assert(!xaga_pq_job_in(&in,sizeof(in),tile,true));
    assert(in.result_job_id==42 && in.result==(void*)0x87654321 && !in.is_fg_tuning);
    struct mml_pq_comp_config_job native_in={.is_fg_tuning=true,.new_job_id=99};
    assert(!xaga_pq_job_in(&in,sizeof(in),&native_in,false));
    assert(in.is_fg_tuning && in.new_job_id==99);
    assert(xaga_pq_job_in(&in,sizeof(in),NULL,true));
    struct xaga_mml_pq_comp_config_result *oldc=guarded(sizeof(*oldc));
    memset(oldc,0xff,sizeof(*oldc)); oldc->param_cnt=2; oldc->hdr_reg_cnt=17;
    oldc->color_regs=(void*)0x12345678;
    struct mml_pq_comp_config_result comp;
    assert(!xaga_pq_comp_result_in(&comp,oldc,true));
    assert(comp.param_cnt==2 && comp.hdr_reg_cnt==17 && comp.color_regs==(void*)0x12345678);
    assert(!comp.is_clarity_need_readback && !comp.is_dc_need_readback && !comp.c3d_regs && !comp.fg_regs);
    struct mml_pq_comp_config_result nc={.is_clarity_need_readback=true,.c3d_reg_cnt=3};
    assert(!xaga_pq_comp_result_in(&comp,&nc,false));
    assert(comp.is_clarity_need_readback && comp.c3d_reg_cnt==3);
    struct xaga_mml_pq_tile_init_result *oldt=guarded(sizeof(*oldt));
    memset(oldt,0,sizeof(*oldt)); oldt->rsz_param_cnt=2; oldt->rsz_regs[1]=(void*)0x12345678;
    struct mml_pq_tile_init_result tr;
    assert(!xaga_pq_tile_result_in(&tr,oldt,true));
    assert(tr.rsz_param_cnt==2 && tr.rsz_regs[1]==(void*)0x12345678 && !tr.is_set_test);
    assert(xaga_pq_comp_result_in(&comp,NULL,true));
    puts("PASS: four old ioctls, board gate, native dispatch, guarded 448/464-byte jobs and result prefixes");
}
'''
with tempfile.TemporaryDirectory() as temp:
    src = Path(temp) / 'pq.c'
    src.write_text(prefix + mml + pq + setup + dispatch + tests)
    binary=Path(temp)/'pq'
    subprocess.run(['cc','-std=gnu11','-Werror','-I'+str(base),str(src),'-o',str(binary)],check=True)
    subprocess.run([str(binary)],check=True)
