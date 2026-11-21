// SPDX-License-Identifier: GPL-2.0

#include <linux/init.h>
#include <linux/module.h>
#include <linux/proc_fs.h>

#include "aee-proc.h"

static struct proc_dir_entry *aee_dir;

struct proc_dir_entry *aee_proc_dir_get(void)
{
	return aee_dir;
}
EXPORT_SYMBOL_GPL(aee_proc_dir_get);

static int __init aee_proc_init(void)
{
	aee_dir = proc_mkdir("aed", NULL);
	if (!aee_dir && IS_ENABLED(CONFIG_PROC_FS))
		pr_warn("AEE: cannot create /proc/aed\n");
	return 0;
}
postcore_initcall(aee_proc_init);

static void __exit aee_proc_exit(void)
{
	/* Drivers importing aee_proc_dir_get() have already removed their files. */
	proc_remove(aee_dir);
}
module_exit(aee_proc_exit);

MODULE_DESCRIPTION("MediaTek AEE shared proc directory");
MODULE_LICENSE("GPL");
