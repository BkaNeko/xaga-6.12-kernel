#!/usr/bin/env python3
"""Compile the driver's actual workbuf release helper against fault-stage mocks.

Also check the dev_t rollback ordering that caused the CCCI collision. This is
not a hardware/IOMMU test and does not establish camera functionality.
"""
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'kernel/kernel_device_modules-6.12/drivers/misc/mediatek/cameraisp/dpe/isp_70/camera_dpe.c'


class DpeRollback(unittest.TestCase):
    def test_workbuf_reference_balance(self):
        text = SOURCE.read_text()
        start = text.index('static void DPE_release_workbuf(void)')
        end = text.index('\n#endif', start)
        helper = text[start:end]
        code = r'''
#include <assert.h>
#include <stdint.h>
#include <stddef.h>
struct buf { void *dma_sgt; int refs; };
static struct buf backing, attachment;
static struct buf *kernel_dpebuf, *dpebuf;
static void *dbuf, *gdev;
static int allocated, exported, attached, mapped;
#define IS_ERR_OR_NULL(p) (!(p) || (uintptr_t)(p) >= (uintptr_t)-4095)
static void vb2_dc_unmap_dmabuf(struct buf *b) {
    assert(b == &attachment && mapped); mapped = 0; b->dma_sgt = NULL;
}
static void vb2_dc_detach_dmabuf(struct buf *b) {
    assert(b == &attachment && attached && !mapped); attached = 0;
}
static void vb2_dc_put(struct buf *b) {
    assert(b == &backing && allocated && b->refs > 0);
    if (!--b->refs) allocated = 0;
}
static void dma_buf_put(void *b) {
    assert(b == &backing && exported && !attached);
    exported = 0; vb2_dc_put(&backing);
}
''' + helper + r'''
int main(void) {
    for (int stage = 0; stage <= 4; stage++) {
        allocated = stage >= 1; exported = stage >= 2;
        attached = stage >= 3; mapped = stage >= 4;
        backing.refs = allocated + exported;
        kernel_dpebuf = allocated ? &backing : (void *)(intptr_t)-12;
        dbuf = exported ? &backing : NULL;
        dpebuf = attached ? &attachment : (void *)(intptr_t)-12;
        attachment.dma_sgt = mapped ? &backing : NULL;
        gdev = &backing;
        DPE_release_workbuf();
        assert(!allocated && !exported && !attached && !mapped);
        assert(!kernel_dpebuf && !dbuf && !dpebuf && !gdev);
        DPE_release_workbuf(); /* cleanup must be idempotent */
    }
    return 0;
}
'''
        with tempfile.TemporaryDirectory() as d:
            src = Path(d) / 'test.c'
            exe = Path(d) / 'test'
            src.write_text(code)
            subprocess.run(['cc', '-Wall', '-Wextra', '-Werror', '-o', str(exe), str(src)], check=True)
            subprocess.run([str(exe)], check=True)

    def test_node_removed_before_major_release(self):
        text = SOURCE.read_text()
        probe = text.split('static signed int DPE_probe(', 1)[1].split('static void DPE_remove(', 1)[0]
        cleanup = probe.rsplit('EXIT:', 1)[1]
        self.assertLess(cleanup.index('device_destroy('), cleanup.index('DPE_UnregCharDev('))
        self.assertLess(cleanup.index('class_destroy('), cleanup.index('DPE_UnregCharDev('))
        self.assertIn('if (device_registered)', cleanup)
        self.assertIn('if (class_registered)', cleanup)
        self.assertIn('if (char_registered)', cleanup)
        self.assertNotIn('refcount_dec(&kernel_dpebuf->refcount)', probe)

    def test_irqs_wait_for_shared_state_and_log_storage(self):
        text = SOURCE.read_text()
        probe = text.split('static signed int DPE_probe(', 1)[1].split('static void DPE_remove(', 1)[0]
        init = text.split('static signed int __init DPE_Init(', 1)[1]
        self.assertIn('irq_info[2] | IRQF_NO_AUTOEN', probe)
        self.assertLess(probe.index('video_register_device('), probe.index('enable_irq('))
        self.assertLess(init.index('pLog_kmalloc = kmalloc'), init.index('platform_driver_register('))
        remove = text.split('static void DPE_remove(', 1)[1].split('static signed int DPE_suspend(', 1)[0]
        self.assertLess(remove.index('disable_irq('), remove.index('destroy_workqueue('))
        self.assertLess(remove.index('cancel_work_sync(&logWork)'), remove.index('destroy_workqueue('))
        self.assertNotIn('disable_irq(DPEInfo.IrqNum)', remove)


if __name__ == '__main__':
    unittest.main()
