#!/usr/bin/env python3
"""Run the real CCD export bookkeeping against fd reuse and allocation failures."""
from pathlib import Path
import subprocess,tempfile
repo=Path(__file__).resolve().parents[1]
s=(repo/'kernel/kernel_device_modules-6.12/drivers/remoteproc/mtk_ccd_mem.c').read_text()
a=s.index('int mtk_ccd_get_buffer_fd(');z=s.index('\nint mtk_ccd_put_buffer_fd(',a)
functions=s[a:z].replace('EXPORT_SYMBOL_GPL(mtk_ccd_get_buffer_fd);','')
prefix=r'''#include <assert.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <errno.h>
#include <fcntl.h>
#define GFP_KERNEL 0
struct list_head {struct list_head *next,*prev;};
#define INIT_LIST_HEAD(h) ((h)->next=(h)->prev=(h))
#define container_of(p,t,m) ((t*)((char*)(p)-offsetof(t,m)))
#define list_for_each_entry_safe(p,n,h,m) \
 for(p=container_of((h)->next,__typeof__(*p),m),n=container_of(p->m.next,__typeof__(*p),m); \
 &p->m!=(h);p=n,n=container_of(n->m.next,__typeof__(*n),m))
static void list_add_tail(struct list_head *p,struct list_head *h) {p->prev=h->prev;p->next=h;h->prev->next=p;h->prev=p;}
static void list_del(struct list_head *p) {p->next->prev=p->prev;p->prev->next=p->next;}
static int allocated,fail_alloc,fail_fd;
static void *kzalloc(size_t n,int flags) {if(fail_alloc){fail_alloc=0;return NULL;}void*p=calloc(1,n);assert(p);allocated++;return p;}
static void kfree(void *p) {if(p){allocated--;free(p);}}
#define mutex_lock(p) ((void)(p))
#define mutex_unlock(p) ((void)(p))
struct dma_buf {int refs;};
struct mtk_ccd_export {struct list_head list;int fd;};
struct mtk_ccd_buf {struct dma_buf *dbuf;void *vaddr;struct list_head exports;};
struct mtk_ccd_memory {int mmap_lock;unsigned int num_buffers;struct {void *mem_priv;size_t size;} bufs[4];};
struct mtk_ccd {struct mtk_ccd_memory *ccd_memory;};
struct mem_obj {void *va;unsigned int len;};
static struct dma_buf *fds[32];
static void get_dma_buf(struct dma_buf *p){p->refs++;}
static void dma_buf_put(struct dma_buf *p){assert(p->refs>0);p->refs--;}
static int dma_buf_fd(struct dma_buf *p,int flags){if(fail_fd){fail_fd=0;return -EMFILE;}for(int i=3;i<32;i++)if(!fds[i]){fds[i]=p;return i;}return -EMFILE;}
static void app_close(int fd){assert(fds[fd]);dma_buf_put(fds[fd]);fds[fd]=NULL;}
'''
tests=r'''
int main(void){
 struct dma_buf db={.refs=1},unrelated={.refs=1};
 struct mtk_ccd_buf buf={.dbuf=&db,.vaddr=(void*)0x1234};INIT_LIST_HEAD(&buf.exports);
 struct mtk_ccd_memory memory={.num_buffers=1,.bufs={{.mem_priv=&buf,.size=4096}}};
 struct mtk_ccd ccd={&memory};struct mem_obj mem={(void*)0x1234,4096};
 int fd=mtk_ccd_get_buffer_fd(&ccd,&buf);assert(fd==3&&db.refs==2&&allocated==1);
 app_close(fd);assert(db.refs==1);fds[fd]=&unrelated;
 assert(!mtk_ccd_put_fd(&ccd,&mem,fd));assert(fds[fd]==&unrelated&&unrelated.refs==1&&db.refs==1&&allocated==0);
 assert(mtk_ccd_put_fd(&ccd,&mem,fd)==-EINVAL);app_close(fd);
 fail_alloc=1;assert(mtk_ccd_get_buffer_fd(&ccd,&buf)==-ENOMEM&&db.refs==1&&allocated==0);
 fail_fd=1;assert(mtk_ccd_get_buffer_fd(&ccd,&buf)==-EMFILE&&db.refs==1&&allocated==0);
 assert(mtk_ccd_get_buffer_fd(&ccd,(void*)1)==-EINVAL&&allocated==0);
 int a=mtk_ccd_get_buffer_fd(&ccd,&buf),b=mtk_ccd_get_buffer_fd(&ccd,&buf);
 assert(db.refs==3&&allocated==2);assert(!mtk_ccd_put_fd(&ccd,&mem,b));assert(!mtk_ccd_put_fd(&ccd,&mem,a));
 assert(db.refs==3&&allocated==0);app_close(a);app_close(b);assert(db.refs==1);
 assert(mtk_ccd_get_buffer_fd(NULL,&buf)==-EINVAL);
 puts("PASS: fd reuse cannot close another file; user/driver references, double put and allocation failures");
}
'''
with tempfile.TemporaryDirectory() as d:
 c=Path(d)/'ccd.c';binary=Path(d)/'ccd';c.write_text(prefix+functions+tests)
 subprocess.run(['cc','-std=gnu11','-Werror','-fsanitize=address,undefined',str(c),'-o',str(binary)],check=True)
 subprocess.run([str(binary)],check=True)
