#!/usr/bin/env python3
"""Check reference transfer and rollback using the actual driver helper."""
from pathlib import Path
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[3]
code = (repo/'vendor/mediatek/kernel_modules/mtkcam/camsys/mt6895-camera/mtk_cam-compat.c').read_text()
code = code[code.index('int mtk_cam_switch_pipeline('):]
prefix = r'''
#include <assert.h>
#include <stdbool.h>
#include <stdio.h>
#include <errno.h>
struct media_device {int graph_mutex;};
struct media_pipeline {bool allocated; unsigned int start_count;};
struct media_pad {struct media_pipeline *pipe;};
struct media_entity {struct {struct media_device *mdev;} graph_obj; unsigned int num_pads; struct media_pad pads[2];};
#define mutex_lock(p) ((void)(p))
#define mutex_unlock(p) ((void)(p))
static struct media_entity *old_entity, *next_entity;
static int starts, stops, fail_next;
static struct media_pipeline *media_pad_pipeline(struct media_pad *pad) {return pad->pipe;}
static void __media_pipeline_stop(struct media_pad *pad) {
 struct media_pipeline *p=pad->pipe;
 assert(p && p->start_count && !p->allocated); stops++;
 if (--p->start_count) return;
 for (unsigned i=0;i<2;i++) {
  if (old_entity->pads[i].pipe==p) old_entity->pads[i].pipe=NULL;
  if (next_entity->pads[i].pipe==p) next_entity->pads[i].pipe=NULL;
 }
}
static int __media_pipeline_start(struct media_pad *pad, struct media_pipeline *p) {
 starts++;
 if (fail_next && pad==&next_entity->pads[0]) {fail_next--; return -EIO;}
 struct media_entity *entity=(pad==&old_entity->pads[0] || pad==&old_entity->pads[1]) ? old_entity : next_entity;
 for (unsigned i=0;i<entity->num_pads;i++) entity->pads[i].pipe=p;
 p->start_count++;
 return 0;
}
'''
tests = r'''
static void reset(struct media_entity *old,struct media_entity *next,struct media_device *m,struct media_pipeline *p) {
 *old=(struct media_entity){.graph_obj.mdev=m,.num_pads=2};
 *next=(struct media_entity){.graph_obj.mdev=m,.num_pads=2};
 *p=(struct media_pipeline){.start_count=3};
 old->pads[0].pipe=old->pads[1].pipe=p;
 old_entity=old;next_entity=next;starts=stops=fail_next=0;
}
int main(void) {
 struct media_entity old,next;struct media_device m;struct media_pipeline p,other={0};
 reset(&old,&next,&m,&p);
 assert(!mtk_cam_switch_pipeline(&old,&next));
 assert(stops==3&&starts==3&&p.start_count==3&&old.pads[0].pipe==NULL&&next.pads[0].pipe==&p);
 reset(&old,&next,&m,&p);fail_next=1;
 assert(mtk_cam_switch_pipeline(&old,&next)==-EIO);
 assert(stops==3&&starts==4&&p.start_count==3&&old.pads[0].pipe==&p&&next.pads[0].pipe==NULL);
 reset(&old,&next,&m,&p);p.allocated=true;
 assert(mtk_cam_switch_pipeline(&old,&next)==-EOPNOTSUPP&&starts==0&&stops==0);
 reset(&old,&next,&m,&p);next.pads[1].pipe=&other;
 assert(mtk_cam_switch_pipeline(&old,&next)==-EBUSY&&starts==0&&stops==0);
 reset(&old,&next,&m,&p);old.pads[1].pipe=&other;
 assert(mtk_cam_switch_pipeline(&old,&next)==-EBUSY&&starts==0&&stops==0);
 reset(&old,&next,&m,&p);assert(!mtk_cam_switch_pipeline(&old,&old)&&starts==0&&stops==0);
 next.graph_obj.mdev=NULL;assert(mtk_cam_switch_pipeline(&old,&next)==-EINVAL);
 puts("PASS: pipeline references, failed-start rollback, allocated lifetime and busy graph rejection");
}
'''
with tempfile.TemporaryDirectory() as directory:
    c = Path(directory)/'pipeline.c'
    binary = Path(directory)/'pipeline'
    c.write_text(prefix+code+tests)
    subprocess.run(['cc','-std=gnu11','-Werror','-fsanitize=address,undefined',str(c),'-o',str(binary)],check=True)
    subprocess.run([str(binary)],check=True)
