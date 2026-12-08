// SPDX-License-Identifier: GPL-2.0
#include <linux/module.h>
#include <linux/io.h>
#include <linux/sysfs.h>
#include <linux/vmalloc.h>
#define SNAP_SIZE 0x180000
static void *snapshot;
static ssize_t snapshot_read(struct file *f, struct kobject *k,
 struct bin_attribute *a, char *buf, loff_t off, size_t count)
{
 return memory_read_from_buffer(buf, count, &off, snapshot, SNAP_SIZE);
}
static struct bin_attribute snapshot_attr = {
 .attr = { .name = "xaga_scp_snapshot", .mode = 0400 },
 .size = SNAP_SIZE, .read = snapshot_read,
};
static int __init snapshot_init(void)
{
 void __iomem *tcm;
 int ret;
 snapshot = vzalloc(SNAP_SIZE);
 if (!snapshot) return -ENOMEM;
 tcm = ioremap(0x1c400000, SNAP_SIZE);
 if (!tcm) { vfree(snapshot); return -ENOMEM; }
 memcpy_fromio(snapshot, tcm, SNAP_SIZE);
 iounmap(tcm);
 ret = sysfs_create_bin_file(kernel_kobj, &snapshot_attr);
 if (ret) vfree(snapshot);
 return ret;
}
static void __exit snapshot_exit(void)
{
 sysfs_remove_bin_file(kernel_kobj, &snapshot_attr);
 vfree(snapshot);
}
module_init(snapshot_init);
module_exit(snapshot_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Read-only snapshot of xaga SCP TCM; no reset or register writes");
