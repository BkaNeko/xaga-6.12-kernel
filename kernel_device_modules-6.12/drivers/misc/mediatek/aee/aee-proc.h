/* SPDX-License-Identifier: GPL-2.0 */
#ifndef __MTK_AEE_PROC_H
#define __MTK_AEE_PROC_H

struct proc_dir_entry;

/* The returned parent is owned by the AEE proc provider, not the caller. */
struct proc_dir_entry *aee_proc_dir_get(void);

#endif /* __MTK_AEE_PROC_H */
