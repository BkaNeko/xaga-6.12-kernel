// SPDX-License-Identifier: GPL-2.0-only
/* Diagnostic-only adbd bootstrap for xaga, based on tiann/KernelSU's
 * adb_root feature and the cannon (MT6853) 6.12 port's adaptation.
 *
 * Opt in per boot with xaga.adbroot=1. Only PID1's root-owned,
 * non-writable adbd ELF is selected. The shim is prepared in the final
 * /dev tmpfs, then the existing su SELinux context is pinned across
 * exec. Other system services keep their policy.
 */
#include <linux/binfmts.h>
#include <linux/capability.h>
#include <linux/cred.h>
#include <linux/file.h>
#include <linux/fs.h>
#include <linux/init.h>
#include <linux/of.h>
#include <linux/sched.h>
#include <linux/string.h>
#include <linux/uidgid.h>
#include <linux/xaga_adbroot.h>
#include "xaga_adbroot_blob.h"

static bool enabled;

static int __init xaga_adbroot_param(char *value)
{
	if (!value || strcmp(value, "1"))
		return -EINVAL;
	enabled = true;
	return 0;
}
early_param("xaga.adbroot", xaga_adbroot_param);

bool xaga_adbroot_enabled(void)
{
	return enabled && of_machine_is_compatible("mediatek,MT6895");
}

void xaga_adbroot_disable(void)
{
	enabled = false;
}

static bool target_adbd(struct linux_binprm *bprm)
{
	struct inode *inode = file_inode(bprm->file);
	const char *name = bprm->filename;
	size_t length = strlen(name);
	kuid_t uid = current_uid();
	bool path;

	path = !strcmp(name, "/system/bin/adbd") ||
	       (!strncmp(name, "/apex/com.android.adbd", 22) &&
		length > 9 && !strcmp(name + length - 9, "/bin/adbd"));
	if (!path)
		return false;
	/* init starts adbd as root; on a debuggable userdebug boot it may
	 * already be shell. Either way the file must be root-owned and not
	 * writable by group/other, and the parent must be PID 1. */
	if (!(uid_eq(uid, GLOBAL_ROOT_UID) || uid_eq(uid, KUIDT_INIT(2000))) ||
	    task_ppid_nr(current) != 1 || !uid_eq(inode->i_uid, GLOBAL_ROOT_UID) ||
	    !S_ISREG(inode->i_mode) || (inode->i_mode & 0022)) {
		pr_notice("xaga-adbroot: adbd exec skipped: uid=%u ppid=%d owner=%u mode=%o\n",
			  from_kuid(&init_user_ns, uid), task_ppid_nr(current),
			  from_kuid(&init_user_ns, inode->i_uid), inode->i_mode);
		return false;
	}
	return true;
}

bool xaga_adbroot_prepare(struct linux_binprm *bprm)
{
	struct cred *cred;
	const struct cred *old;
	struct file *file;
	loff_t position = 0;
	ssize_t written;
	int result;

	if (!xaga_adbroot_enabled() || !target_adbd(bprm))
		return false;
	cred = prepare_creds();
	if (!cred)
		return false;
	result = xaga_adbroot_cred_security(cred);
	if (result) {
		pr_err("xaga-adbroot: su context unavailable: %d\n", result);
		abort_creds(cred);
		return false;
	}
	cred->uid = cred->euid = cred->suid = cred->fsuid = GLOBAL_ROOT_UID;
	cred->gid = cred->egid = cred->sgid = cred->fsgid = GLOBAL_ROOT_GID;
	cred->cap_effective = cred->cap_permitted = CAP_FULL_SET;
	cred->cap_inheritable = cred->cap_bset = cred->cap_ambient = CAP_FULL_SET;
	old = override_creds(cred);
	file = filp_open("/dev/xaga-adbroot.so", O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW, 0500);
	if (IS_ERR(file)) {
		result = PTR_ERR(file);
	} else {
		written = kernel_write(file, xaga_adbroot_blob, sizeof(xaga_adbroot_blob), &position);
		result = written == sizeof(xaga_adbroot_blob) ? 0 : -EIO;
		fput(file);
	}
	revert_creds(old);
	if (result) {
		pr_err("xaga-adbroot: shim creation failed: %d\n", result);
		abort_creds(cred);
		return false;
	}
	commit_creds(cred);
	pr_notice("xaga-adbroot: authenticated adbd bootstrap enabled, shim=%zu bytes\n",
		  sizeof(xaga_adbroot_blob));
	return true;
}
