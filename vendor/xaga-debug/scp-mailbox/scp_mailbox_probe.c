// SPDX-License-Identifier: GPL-2.0
#include <linux/module.h>
#include <linux/io.h>
#include <linux/kprobes.h>
#include <linux/arm-smccc.h>
struct scp_call_data { unsigned long fn, op; struct arm_smccc_res *res; };
static int scp_smc_entry(struct kretprobe_instance *ri, struct pt_regs *regs)
{
 struct scp_call_data *d = (void *)ri->data;
 unsigned long fn = regs_get_kernel_argument(regs, 0);
 if ((fn & 0xffff) != 0x528 && (fn & 0xffff) != 0x232) return 1;
 d->fn = fn; d->op = regs_get_kernel_argument(regs, 1);
 d->res = *(struct arm_smccc_res **)regs->sp;
 return 0;
}
static int scp_smc_return(struct kretprobe_instance *ri, struct pt_regs *regs)
{
 struct scp_call_data *d = (void *)ri->data;
 pr_info("[SCP-SMC-PROBE] fn=%#lx op=%#lx ret=%#lx/%#lx/%#lx/%#lx\n",
  d->fn, d->op, d->res->a0, d->res->a1, d->res->a2, d->res->a3);
 return 0;
}
static struct kretprobe scp_smc_probe = {
 .kp.symbol_name = "__arm_smccc_smc", .entry_handler = scp_smc_entry,
 .handler = scp_smc_return, .data_size = sizeof(struct scp_call_data), .maxactive = 64,
};
static int __init scp_mailbox_probe_init(void)
{
 void __iomem *ctl, *box;
 int i, j;
 ctl = ioremap(0x1c721000, 0x100);
 if (!ctl) return -ENOMEM;
 pr_info("[SCP-CLK-PROBE] L1_PD=%08x CPU0_PD=%08x CPU1_PD=%08x TAIL_PD=%08x\n",
  readl(ctl+0x2c), readl(ctl+0x80), readl(ctl+0x84), readl(ctl+0x94));
 iounmap(ctl);
 ctl = ioremap(0x1c7a5000, 0x40);
 if (!ctl) return -ENOMEM;
 for (i = 0; i < 5; i++) {
  box = ioremap(0x1c7fb000 + i * 0x1000, 0x110);
  if (!box) { iounmap(ctl); return -ENOMEM; }
  pr_info("[SCP-MBOX-PROBE] box%d init=%08x set=%08x pending=%08x\n",
   i, readl(ctl + 0x20 + i * 4), readl(box + 0x100), readl(box + 0x10c));
  for (j = 0; j < 0x100; j += 16)
   pr_info("[SCP-MBOX-PROBE] box%d +%02x: %08x %08x %08x %08x\n", i, j,
    readl(box+j), readl(box+j+4), readl(box+j+8), readl(box+j+12));
  iounmap(box);
 }
 iounmap(ctl);
 return register_kretprobe(&scp_smc_probe);
}
static void __exit scp_mailbox_probe_exit(void) { unregister_kretprobe(&scp_smc_probe); }
module_init(scp_mailbox_probe_init);
module_exit(scp_mailbox_probe_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Read-only MT6895 SCP mailbox diagnostics");
