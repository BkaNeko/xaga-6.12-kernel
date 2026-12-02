#!/usr/bin/env python3
"""Exercise the actual wire adapter against a simulated stock GPUEB peer."""
from pathlib import Path
import os
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
base = repo / 'kernel/kernel_device_modules-6.12/drivers/gpu/mediatek/gpufreq/v2'
source = '\n'.join(line for line in (base / 'gpufreq_xaga_legacy.c').read_text().splitlines()
                   if not line.startswith('#include'))
wrapper_source = (base / 'gpufreq_v2.c').read_text()
start = wrapper_source.index('int gpufreq_power_control(enum gpufreq_power_state power)\n{')
wrapper_power = wrapper_source[start:wrapper_source.index('\n}\n', start) + 2]
prefix = r'''
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include <errno.h>
#define BIT(n) (1UL << (n))
#define __iomem
#define static_assert _Static_assert
#define ARRAY_SIZE(a) (sizeof(a) / sizeof((a)[0]))
#define WRITE_ONCE(dst, value) ((dst) = (value))
#define DEFINE_RAW_SPINLOCK(name) int name
#define raw_spin_lock_irqsave(lock, flags) ((void)(lock), (flags) = mock_irqs, mock_irqs = 0)
#define raw_spin_unlock_irqrestore(lock, flags) ((void)(lock), mock_irqs = (flags))
static unsigned long mock_irqs = 1;
#define pr_info(...) printf(__VA_ARGS__)
#define pr_err(...) printf(__VA_ARGS__)
#define min(a,b) ((a) < (b) ? (a) : (b))
#define readl(p) (*(const uint32_t *)(p))
#define memcpy_fromio memcpy
#define unlikely(x) (x)
#define IPI_SEND_POLLING 1
#define IPI_ACTION_DONE 0
#define IPI_TIMEOUT_MS 1000
typedef uint32_t u32;
typedef uintptr_t phys_addr_t;
#include <gpufreq_v2.h>
#include <gpufreq_ipi.h>
#include <gpufreq_xaga_legacy.h>
static int mtk_ipi_send_compl(void *, int, int, void *, int, unsigned long);
static int mtk_ipi_register(void *, int, void *, void *, void *);
static void *get_gpueb_ipidev(void);
static int gpueb_get_send_PIN_ID_by_name(const char *);
static phys_addr_t gpueb_get_reserve_mem_phys_by_name(const char *);
static phys_addr_t gpueb_get_reserve_mem_virt_by_name(const char *);
static phys_addr_t gpueb_get_reserve_mem_size_by_name(const char *);
'''
wrappers = r'''
static int gpufreq_power_lock, gpufreq_ipi_lock;
static int g_gpueb_support = 1, g_gpufreq_wrapper_ready = 1;
static struct gpufreq_platform_fp *gpufreq_fp;
static struct gpufreq_ipi_data g_recv_msg;
unsigned int gpufreq_power_ctrl_enable(void) { return xaga_shadow.power_control; }
static int gpufreq_ipi_to_gpueb(struct gpufreq_ipi_data data)
{ return gpufreq_xaga_legacy_send(&data, &g_recv_msg); }
''' + wrapper_power
suffix = r'''
static union { uint64_t align; unsigned char bytes[16384]; } peer_memory;
static void *peer_reply;
static int sent, last_cmd, last_limiter, bad_reply, transport_failure, bad_opps;
static struct xaga_gpufreq_shared_status *peer_status(void)
{
    return (void *)peer_memory.bytes;
}
static void *get_gpueb_ipidev(void) { return NULL; }
static int gpueb_get_send_PIN_ID_by_name(const char *s) { return 1; }
static phys_addr_t gpueb_get_reserve_mem_phys_by_name(const char *s) { return 0x7c600000; }
static phys_addr_t gpueb_get_reserve_mem_virt_by_name(const char *s) { return (uintptr_t)peer_memory.bytes; }
static phys_addr_t gpueb_get_reserve_mem_size_by_name(const char *s) { return sizeof(peer_memory); }
static int mtk_ipi_register(void *dev, int id, void *cb, void *data, void *reply)
{
    peer_reply = reply;
    return 0;
}
static int mtk_ipi_send_compl(void *dev, int id, int opt, void *data, int len, unsigned long timeout)
{
    struct xaga_gpufreq_ipi_data *msg = data, *reply = peer_reply;
    struct xaga_gpufreq_shared_status *status = peer_status();
    int count = msg->target == TARGET_GPU ? 6 : 42;
    assert(len == 8);
    sent++;
    last_cmd = msg->cmd_id;
    if (transport_failure) return -ETIMEDOUT;
    memset(reply, 0, sizeof(*reply));
    reply->cmd_id = bad_reply ? XAGA_CMD_NUM : msg->cmd_id;
    switch (msg->cmd_id) {
    case XAGA_CMD_INIT_SHARED_MEM:
        assert(msg->u.addr.status_base == 0x7c600000);
        assert(msg->u.addr.status_size == 0x400);
        assert(msg->u.addr.debug_base == 0x7c600400);
        assert(msg->u.addr.debug_size == 0x3c00);
        memset(status, 0, sizeof(*status));
        status->opp_num_gpu = bad_opps ? 0 : 6;
        status->opp_num_stack = 42;
        status->shader_present = 0x77;
        status->power_control = 1;
        status->cur_fgpu = 350000;
        status->cur_fstack = 219000;
        break;
    case XAGA_CMD_GET_DEBUG_OPP_INFO:
        status->opp_info.signed_opp_num = count;
        status->opp_info.fmeter_freq = 349984;
        break;
    case XAGA_CMD_GET_WORKING_TABLE:
    case XAGA_CMD_GET_SIGNED_TABLE: {
        struct gpufreq_opp_info *table = (void *)(peer_memory.bytes + 0x400);
        for (int i = 0; i < count; i++) {
            table[i].freq = 950000 - i * 10000;
            table[i].volt = 80000;
            table[i].power = 3000 - i;
        }
        break;
    }
    case XAGA_CMD_GET_FREQ_BY_IDX:
        reply->u.freq = 950000 - msg->u.oppidx * 10000;
        break;
    case XAGA_CMD_COMMIT:
        status->cur_oppidx_stack = msg->u.oppidx;
        break;
    case XAGA_CMD_SET_LIMIT:
    case XAGA_CMD_SWITCH_LIMIT:
        last_limiter = msg->u.setlimit.limiter;
        status->cur_c_limiter_stack = last_limiter;
        break;
    case XAGA_CMD_POWER_CONTROL:
        status->power_count = msg->u.power_state ? 1 : 0;
        break;
    case XAGA_CMD_FIX_TARGET_OPPIDX:
        break;
    default:
        assert(!"unexpected stock firmware command");
    }
    return 0;
}
int main(void)
{
    struct gpufreq_shared_status *status = NULL;
    struct gpufreq_ipi_data data = {}, reply;
    int before;
    bad_opps = 1;
    assert(gpufreq_xaga_legacy_init(&status) == -EPROTO);
    assert(!gpufreq_xaga_legacy_active() && !status);
    bad_opps = 0;
    assert(!gpufreq_xaga_legacy_init(&status));
    assert(gpufreq_xaga_legacy_active());
    assert(status->opp_num_gpu == 6 && status->opp_num_stack == 42);
    assert(status->working_table_gpu[5].freq == 900000);
    assert(status->working_table_stack[41].freq == 540000);
    assert(status->signed_opp_num_gpu == 6 && status->signed_opp_num_stack == 42);
    assert(status->shader_present == 0x77 && status->power_control == 1);
    data.cmd_id = CMD_GET_FREQ_BY_IDX;
    data.target = TARGET_GPU;
    data.u.oppidx = 2;
    assert(!gpufreq_xaga_legacy_send(&data, &reply));
    assert(reply.u.freq == 930000);
    data.cmd_id = CMD_COMMIT;
    data.target = TARGET_STACK;
    data.u.oppidx = 4;
    assert(!gpufreq_xaga_legacy_send(&data, &reply));
    assert(last_cmd == 7 && status->cur_oppidx_stack == 4);
    data.cmd_id = CMD_SET_LIMIT;
    data.u.set_limit.limiter = LIMIT_THERMAL_AP;
    assert(!gpufreq_xaga_legacy_send(&data, &reply));
    assert(last_limiter == 2 && status->cur_c_limiter == LIMIT_THERMAL_AP);
    data.u.set_limit.limiter = LIMIT_POWERHAL;
    assert(!gpufreq_xaga_legacy_send(&data, &reply));
    assert(last_limiter == 10 && status->cur_c_limiter == LIMIT_POWERHAL);
    data.cmd_id = CMD_FIX_TARGET_OPPIDX;
    assert(!gpufreq_xaga_legacy_send(&data, &reply) && last_cmd == 14);
    data.cmd_id = CMD_POWER_CONTROL;
    data.u.power_state = 1;
    assert(!gpufreq_xaga_legacy_send(&data, &reply) && status->power_count == 1);
    assert(mock_irqs == 1);
    assert(!gpufreq_power_control(GPU_PWR_ON));
    assert(mock_irqs == 1 && status->power_count == 1);
    mock_irqs = 0;
    assert(!gpufreq_power_control(GPU_PWR_OFF));
    assert(mock_irqs == 0 && status->power_count == 0);
    mock_irqs = 1;
    peer_status()->cur_fstack = 610000;
    gpufreq_xaga_legacy_refresh();
    assert(status->cur_fstack == 610000);
    assert(status->cur_out_fstack == 610000 && status->prbc_info.avg_freq == 610000);
    before = sent;
    data.cmd_id = CMD_DUAL_COMMIT;
    assert(gpufreq_xaga_legacy_send(&data, &reply) == -EOPNOTSUPP && sent == before);
    data.cmd_id = CMD_SET_LIMIT;
    data.u.set_limit.limiter = LIMIT_GPM3;
    assert(gpufreq_xaga_legacy_send(&data, &reply) == -EOPNOTSUPP && sent == before);
    data.cmd_id = CMD_GET_FREQ_BY_IDX;
    bad_reply = 1;
    assert(gpufreq_xaga_legacy_send(&data, &reply) == -EPROTO);
    bad_reply = 0;
    transport_failure = 1;
    assert(gpufreq_xaga_legacy_send(&data, &reply) == -ETIMEDOUT);
    puts("PASS: split buffers, tables, live status, commands, limiter IDs, nested IRQ state and failure paths");
}
'''
with tempfile.TemporaryDirectory(prefix='xaga-gpufreq-test-') as tmp:
    tmp = Path(tmp)
    err = tmp / 'uapi/asm-generic/errno-base.h'
    err.parent.mkdir(parents=True)
    err.write_text('#include <asm-generic/errno-base.h>\n')
    c = tmp / 'test.c'
    c.write_text(prefix + source + wrappers + suffix)
    exe = tmp / 'test'
    subprocess.run([os.environ.get('CC', 'cc'), '-std=gnu11', '-Wall', '-Werror',
                    '-I' + str(tmp), '-I' + str(base / 'include'), str(c), '-o', str(exe)], check=True)
    subprocess.run([str(exe)], check=True)
