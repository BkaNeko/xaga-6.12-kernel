/* SPDX-License-Identifier: GPL-2.0-only */
#ifndef _LINUX_XAGA_ADBROOT_H
#define _LINUX_XAGA_ADBROOT_H
#include <linux/types.h>
struct cred;
struct linux_binprm;
#ifdef CONFIG_XAGA_ADBROOT
bool xaga_adbroot_enabled(void);
void xaga_adbroot_disable(void);
bool xaga_adbroot_prepare(struct linux_binprm *bprm);
int xaga_adbroot_cred_security(struct cred *cred);
#else
static inline bool xaga_adbroot_enabled(void) { return false; }
static inline bool xaga_adbroot_prepare(struct linux_binprm *bprm) { return false; }
#endif
#endif
