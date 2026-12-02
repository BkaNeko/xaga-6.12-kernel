#!/usr/bin/env python3
"""UUID queries from a TEE RPC must not deadlock on the command context lock."""
from pathlib import Path
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
code = (repo/'kernel/kernel_device_modules-6.12/drivers/tee/teei/520/tz_driver/teei_fp.c').read_text()
code = '\n'.join(line for line in code.splitlines() if not line.startswith('#include'))
prefix = r'''
#include <assert.h>
#include <errno.h>
#include <pthread.h>
#include <stdint.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
struct TEEC_UUID {uint32_t low; uint16_t mid, high; uint8_t bytes[8];};
struct TEEC_Context {int initialized;};
#define DEFINE_MUTEX(name) pthread_mutex_t name = PTHREAD_MUTEX_INITIALIZER
#define mutex_lock(p) assert(!pthread_mutex_lock(p))
#define mutex_unlock(p) assert(!pthread_mutex_unlock(p))
#define EXPORT_SYMBOL_GPL(name)
#define IMSG_INFO(...) ((void)0)
#define IMSG_ERROR(...) ((void)0)
void teei_fp_get_uuid(struct TEEC_UUID *uuid);
int teei_fp_set_uuid(const struct TEEC_UUID *uuid);
static int initialized,finalized,fail_transfer;
static int ut_pf_gp_initialize_context(struct TEEC_Context *c) {initialized++;c->initialized=1;return 0;}
static void ut_pf_gp_finalize_context(struct TEEC_Context *c) {finalized++;c->initialized=0;}
static int ut_pf_gp_transfer_user_data(struct TEEC_Context *c,struct TEEC_UUID *uuid,int command,void *buffer,unsigned long size) {
 struct TEEC_UUID original=*uuid, next, queried;
 assert(c->initialized);
 /* The RPC daemon can query/select a TA while the transfer is in flight. */
 teei_fp_get_uuid(&queried);assert(!memcmp(&original,&queried,sizeof(original)));
 next=original;next.low++;
 assert(!teei_fp_set_uuid(&next));
 teei_fp_get_uuid(&queried);assert(!memcmp(&next,&queried,sizeof(next)));
 assert(!memcmp(&original,uuid,sizeof(original)));
 return fail_transfer ? -EIO : 0;
}
'''
tests = r'''
int main(void) {
 char data=0;struct TEEC_UUID uuid={.low=1};
 assert(teei_fp_set_uuid(NULL)==-EINVAL);
 assert(!teei_fp_set_uuid(&uuid));
 assert(!send_fp_command(&data,1));assert(initialized==1&&finalized==0);
 fail_transfer=1;assert(send_fp_command(&data,1)==-EIO);assert(initialized==1&&finalized==1);
 fail_transfer=0;assert(!send_fp_command(&data,1));assert(initialized==2&&finalized==1);
 assert(send_fp_command(NULL,1)==-1);
 puts("PASS: in-flight UUID snapshot, RPC UUID query, context reuse and failure cleanup");
}
'''
with tempfile.TemporaryDirectory() as directory:
    c=Path(directory)/'fp.c'
    binary=Path(directory)/'fp'
    c.write_text(prefix+code+tests)
    subprocess.run(['cc','-std=gnu11','-Werror','-fsanitize=address,undefined','-pthread',str(c),'-o',str(binary)],check=True)
    subprocess.run([str(binary)],check=True,timeout=5)
