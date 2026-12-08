// SPDX-License-Identifier: GPL-2.0
#include <linux/module.h>
#include <linux/kobject.h>
#include <linux/sysfs.h>
#include <linux/io.h>
#include <linux/delay.h>
#include <linux/vmalloc.h>
#include <linux/iommu.h>
#include <linux/soc/mediatek/mtk_tinysys_ipi.h>
#include "../../../kernel/kernel_device_modules-6.12/drivers/misc/mediatek/vcp/rv/vcp_status.h"
extern int vcp_awake_lock(void *);
extern int vcp_awake_unlock(void *);
static unsigned int feature;
module_param(feature,uint,0400);
static void *log_copy;
static ssize_t log_read(struct file *f,struct kobject *k,struct bin_attribute *a,char *b,loff_t off,size_t n){return memory_read_from_buffer(b,n,&off,log_copy,0x180000);}
static struct bin_attribute log_attr={.attr={.name="log",.mode=0400},.size=0x180000,.read=log_read};
static bool acquired;

static ssize_t ping_show(struct kobject *k,struct kobj_attribute *a,char *buf)
{u32 message=0x5a5a;int lock_ret,send_ret,unlock_ret;
 if(!is_vcp_ready_ex(RTOS_FEATURE_ID))return sysfs_emit(buf,"not ready\n");
 lock_ret=vcp_awake_lock((void *)0);
 send_ret=mtk_ipi_send(vcp_get_ipidev(RTOS_FEATURE_ID),IPI_OUT_TEST_0,IPI_SEND_WAIT,&message,1,500);
 unlock_ret=lock_ret==0?vcp_awake_unlock((void *)0):-999;
 return sysfs_emit(buf,"awake_lock=%d stock_test_send=%d awake_unlock=%d ready=%u\n",lock_ret,send_ret,unlock_ret,is_vcp_ready_ex(RTOS_FEATURE_ID));}
static struct kobj_attribute ping_attr=__ATTR_RO(ping);
static ssize_t state_show(struct kobject *k, struct kobj_attribute *a, char *buf)
{
 return sysfs_emit(buf,"ready=%u enabled=%d count=%d\n",is_vcp_ready_ex(RTOS_FEATURE_ID),is_mmup_enable_ex(),mmup_enable_count_ex());
}
static struct kobj_attribute state_attr=__ATTR_RO(state);
static struct kobject *probe_kobj;
static int __init probe_init(void)
{
 int ret;
 pr_info("[VCP-RUNTIME] before ready=%u count=%d\n",is_vcp_ready_ex(RTOS_FEATURE_ID),mmup_enable_count_ex());
 ret=vcp_register_feature_ex(feature);
 pr_info("[VCP-RUNTIME] request ret=%d ready=%u count=%d\n",ret,is_vcp_ready_ex(RTOS_FEATURE_ID),mmup_enable_count_ex());
 acquired=ret==0;
 if(acquired){void __iomem *r=ioremap(0x1ec30000,0x200);int i;
 if(r){for(i=0;i<6;i++){msleep(10);pr_info("[VCP-RUNTIME] pc=%08x lr=%08x sp=%08x latch=%08x/%08x/%08x\n",readl(r+0x80),readl(r+0x84),readl(r+0x88),readl(r+0xd0),readl(r+0xd4),readl(r+0xd8));}iounmap(r);}}

 probe_kobj=kobject_create_and_add("xaga_vcp_runtime",kernel_kobj);
 if(!probe_kobj)return 0;
 log_copy=vzalloc(0x180000);
 if(log_copy){void __iomem *v=vcp_get_sram_virt_ex();if(v)memcpy_fromio(log_copy,v,0x40000);ret=sysfs_create_bin_file(probe_kobj,&log_attr);}
 ret=sysfs_create_file(probe_kobj,&ping_attr.attr);
 if(ret)pr_info("[VCP-RUNTIME] ping sysfs ret=%d\n",ret);
 ret=sysfs_create_file(probe_kobj,&state_attr.attr);
 if(ret)pr_info("[VCP-RUNTIME] sysfs ret=%d\n",ret);
 return 0;
}
static void __exit probe_exit(void)
{
 if(log_copy){sysfs_remove_bin_file(probe_kobj,&log_attr);vfree(log_copy);}
 if(probe_kobj){sysfs_remove_file(probe_kobj,&ping_attr.attr);sysfs_remove_file(probe_kobj,&state_attr.attr);kobject_put(probe_kobj);}
 if(acquired)vcp_deregister_feature_ex(feature);

}
module_init(probe_init);module_exit(probe_exit);MODULE_LICENSE("GPL");
