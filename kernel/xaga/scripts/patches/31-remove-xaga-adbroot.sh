#!/bin/bash
# XAGA-PORT: remove-xaga-adbroot -- 撤销 CONFIG_XAGA_ADBROOT（KernelSU 风格 adbd
# 引导诊断）在内核树内的全部本地代码，让 kernel-6.12/ 回到 AOSP 原样：
#   fs/exec.c                            #include、original_envc/xaga_adbroot 局部变量、
#                                        xaga_adbroot_prepare()、bprm->envc++、
#                                        copy_string_kernel("LD_PRELOAD=...")
#   security/selinux/hooks.c             #include、xaga_adbroot_cred_security()
#   security/selinux/ss/services.c       #include、security_load_policy() 里的 su 域补丁
#   kernel/Makefile                      obj-$(CONFIG_XAGA_ADBROOT) += xaga_adbroot.o
#   drivers/misc/Kconfig                 config XAGA_ADBROOT 块（保留 XAGA_MARKER_WRITER）
#   include/linux/xaga_adbroot.h         删除
#   kernel/xaga_adbroot.c                删除
#   kernel/xaga_adbroot_blob.h           删除（build_adbroot.py 生成的垫片 ELF）
# 执行后 exec.c / hooks.c / services.c / kernel/Makefile 与 pristine
# (b4a1e9715 = AOSP android16-6.12 导入) 逐字节一致，脚本自行 diff 校验。
# 用户已决定放弃该功能；xaga.adbroot=1 留在 cmdline 上只是无效参数，由上层决定去留。
set -e
# 约定路径（与 06/09 一致）。注意：24038dbf8 把脚本挪到 kernel/xaga/scripts/patches/ 之后，
# 约定的相对路径会落到 kernel/xaga/kernel/kernel-6.12（不存在），所以再按新布局兜底一次。
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
K=$HERE/../../../../kernel-6.12
[ -d "$K" ] || K=$HERE/../../../kernel-6.12
K=$(cd "$K" && pwd)
PRISTINE=b4a1e9715

# 幂等：四个被改过的上游文件里没有标记、三个独立文件也不存在 → 已经撤干净。
MARKED=0
for f in fs/exec.c security/selinux/hooks.c security/selinux/ss/services.c kernel/Makefile; do
	grep -q -e 'xaga_adbroot' -e 'XAGA_ADBROOT' -e 'xaga-adbroot' "$K/$f" && MARKED=1
done
grep -q 'XAGA_ADBROOT' "$K/drivers/misc/Kconfig" && MARKED=1
if [ "$MARKED" = 0 ] && [ ! -e "$K/include/linux/xaga_adbroot.h" ] \
		&& [ ! -e "$K/kernel/xaga_adbroot.c" ] && [ ! -e "$K/kernel/xaga_adbroot_blob.h" ]; then
	echo "已打过补丁（XAGA_ADBROOT 已移除）"
	exit 0
fi

python3 - "$K" <<'PY'
import io, sys
K = sys.argv[1]

def edit(path, replacements):
    full = K + "/" + path
    s = io.open(full, encoding="utf-8", newline="").read()
    if "xaga_adbroot" not in s and "XAGA_ADBROOT" not in s and "xaga-adbroot" not in s:
        print("跳过 %s（已干净）" % path)
        return
    for old, new in replacements:
        # 已经没有该锚点（例如上一次运行只做了一半）就跳过；有则必须恰好出现一次。
        if s.count(old) == 0:
            continue
        assert s.count(old) == 1, "%s: anchor not found exactly once:\n%s" % (path, old)
        s = s.replace(old, new, 1)
    # 走到这里文件里不应再有任何 adbroot 痕迹，否则说明锚点与实际内容不符。
    for marker in ("xaga_adbroot", "XAGA_ADBROOT", "xaga-adbroot"):
        assert marker not in s, "%s: %s still present after edit" % (path, marker)
    io.open(full, "w", encoding="utf-8", newline="").write(s)
    print("已清理 %s" % path)

# ---- fs/exec.c：恢复 upstream 的 do_execveat_common 逻辑 ----
edit("fs/exec.c", [
	("#include <linux/xaga_adbroot.h>\n", ""),
	("\tint retval;\n\tint original_envc;\n\tbool xaga_adbroot;\n",
	 "\tint retval;\n"),
	("\tbprm->envc = retval;\n"
	 "\toriginal_envc = retval;\n"
	 "\txaga_adbroot = xaga_adbroot_prepare(bprm);\n"
	 "\tif (xaga_adbroot)\n"
	 "\t\tbprm->envc++;\n",
	 "\tbprm->envc = retval;\n"),
	("\tretval = copy_strings(original_envc, envp, bprm);\n"
	 "\tif (retval < 0)\n"
	 "\t\tgoto out_free;\n"
	 "\tif (xaga_adbroot) {\n"
	 "\t\tretval = copy_string_kernel(\"LD_PRELOAD=/dev/xaga-adbroot.so\", bprm);\n"
	 "\t\tif (retval < 0)\n"
	 "\t\t\tgoto out_free;\n"
	 "\t}\n",
	 "\tretval = copy_strings(bprm->envc, envp, bprm);\n"
	 "\tif (retval < 0)\n"
	 "\t\tgoto out_free;\n"),
])

# ---- security/selinux/hooks.c：去掉 su 上下文 SID 注入 ----
edit("security/selinux/hooks.c", [
	("#include <linux/xaga_adbroot.h>\n", ""),
	("#ifdef CONFIG_XAGA_ADBROOT\n"
	 "/* Same SID/exec-SID mechanism as KernelSU's adb_root credential transition.\n"
	 " * Policy preparation in security_load_policy() below makes only the\n"
	 " * otherwise unused su debug type permissive. */\n"
	 "int xaga_adbroot_cred_security(struct cred *cred)\n"
	 "{\n"
	 "\tstatic const char context[] = \"u:r:su:s0\";\n"
	 "\tstruct task_security_struct *security;\n"
	 "\tu32 sid;\n"
	 "\tint result;\n"
	 "\n"
	 "\tif (!xaga_adbroot_enabled() || !selinux_initialized())\n"
	 "\t\treturn -EAGAIN;\n"
	 "\tresult = security_context_to_sid(context, sizeof(context) - 1, &sid, GFP_KERNEL);\n"
	 "\tif (result)\n"
	 "\t\treturn result;\n"
	 "\tsecurity = selinux_cred(cred);\n"
	 "\tsecurity->sid = sid;\n"
	 "\tsecurity->exec_sid = sid;\n"
	 "\tsecurity->create_sid = 0;\n"
	 "\tsecurity->keycreate_sid = 0;\n"
	 "\tsecurity->sockcreate_sid = 0;\n"
	 "\treturn 0;\n"
	 "}\n"
	 "#endif\n"
	 "\n",
	 ""),
])

# ---- security/selinux/ss/services.c：去掉 su 调试域 permissive 补丁 ----
edit("security/selinux/ss/services.c", [
	("#include <linux/xaga_adbroot.h>\n", ""),
	("#ifdef CONFIG_XAGA_ADBROOT\n"
	 "\tif (xaga_adbroot_enabled()) {\n"
	 "\t\tstruct policydb *db = &newpolicy->policydb;\n"
	 "\t\tstruct type_datum *su = symtab_search(&db->p_types, \"su\");\n"
	 "\t\tstruct type_datum *domain = symtab_search(&db->p_types, \"domain\");\n"
	 "\t\tstruct role_datum *role = symtab_search(&db->p_roles, \"r\");\n"
	 "\t\tint error = -EINVAL;\n"
	 "\n"
	 "\t\t/* Like KernelSU's su domain, but reuse the type already in the\n"
	 "\t\t * official policy. No global permissive or HWC policy changes. */\n"
	 "\t\tif (su && role && domain && !su->attribute && domain->attribute) {\n"
	 "\t\t\terror = ebitmap_set_bit(&role->types, su->value - 1, 1);\n"
	 "\t\t\tif (!error)\n"
	 "\t\t\t\terror = ebitmap_set_bit(&db->type_attr_map_array[su->value - 1],\n"
	 "\t\t\t\t\t domain->value - 1, 1);\n"
	 "\t\t\tif (!error)\n"
	 "\t\t\t\terror = ebitmap_set_bit(&db->permissive_map, su->value, 1);\n"
	 "\t\t}\n"
	 "\t\tif (error) {\n"
	 "\t\t\txaga_adbroot_disable();\n"
	 "\t\t\tpr_err(\"xaga-adbroot: debug su policy unavailable: %d\\n\", error);\n"
	 "\t\t} else {\n"
	 "\t\t\tpr_notice(\"xaga-adbroot: only su debug domain enabled; global enforcing unchanged\\n\");\n"
	 "\t\t}\n"
	 "\t}\n"
	 "#endif\n"
	 "\n",
	 ""),
])

# ---- kernel/Makefile ----
edit("kernel/Makefile", [
	("obj-$(CONFIG_XAGA_ADBROOT) += xaga_adbroot.o\n", ""),
])

# ---- drivers/misc/Kconfig：只删 XAGA_ADBROOT 块，保留 XAGA_MARKER_WRITER ----
kcf = K + "/drivers/misc/Kconfig"
lines = io.open(kcf, encoding="utf-8", newline="").read().split("\n")
if "config XAGA_ADBROOT" not in lines:
	print("跳过 drivers/misc/Kconfig（已干净）")
else:
	# 块首 = "config XAGA_ADBROOT"；块尾 = 其后第一个非空且不以 Tab 开头的行
	# （下一个顶层关键字，此处是 endmenu）。
	start = lines.index("config XAGA_ADBROOT")
	end = start + 1
	while end < len(lines) and (lines[end] == "" or lines[end].startswith("\t")):
		end += 1
	block = "\n".join(lines[start:end])
	assert "Diagnostic-only adb root for xaga" in block, "Kconfig: unexpected block content"
	assert "endmenu" not in block and "XAGA_MARKER_WRITER" not in block, "Kconfig: block boundary wrong"
	# 块前面的空行一并删掉，避免留下双空行
	if start > 0 and lines[start - 1] == "":
		start -= 1
	del lines[start:end]
	io.open(kcf, "w", encoding="utf-8", newline="").write("\n".join(lines))
	print("已清理 drivers/misc/Kconfig（保留 config XAGA_MARKER_WRITER）")
PY

# ---- 删除独立文件 ----
for f in include/linux/xaga_adbroot.h kernel/xaga_adbroot.c kernel/xaga_adbroot_blob.h; do
	if [ -e "$K/$f" ]; then
		rm -f "${K:?}/${f:?}"
		echo "已删除 ${f}"
	fi
done

# ---- 校验：四个上游文件必须与 pristine 逐字节一致 ----
rc=0
for f in fs/exec.c security/selinux/hooks.c security/selinux/ss/services.c kernel/Makefile; do
	if git -C "$K" show "$PRISTINE:kernel-6.12/$f" | diff -u - "$K/$f" >/tmp/xaga-adbroot-check.$$ 2>&1; then
		echo "OK  $f 与 $PRISTINE 一致"
	else
		echo "FAIL $f 与 $PRISTINE 不一致：" >&2
		cat /tmp/xaga-adbroot-check.$$ >&2
		rc=1
	fi
done
rm -f /tmp/xaga-adbroot-check.$$
[ "$rc" = 0 ] || { echo "补丁结果与 pristine 不一致，请检查" >&2; exit 1; }

echo
echo "drivers/misc/Kconfig 相对 $PRISTINE 的剩余差异："
git -C "$K" show "$PRISTINE:kernel-6.12/drivers/misc/Kconfig" | diff -u - "$K/drivers/misc/Kconfig" || true
