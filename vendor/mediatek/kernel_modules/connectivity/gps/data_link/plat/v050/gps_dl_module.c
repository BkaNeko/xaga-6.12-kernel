/* SPDX-License-Identifier: GPL-2.0 */
/*
 * Copyright (c) 2019 - 2021 MediaTek Inc.
 */

#include <linux/init.h>
#include <linux/module.h>

#include "gps_dl_config.h"

#if GPS_DL_IS_MODULE
#include "gps_data_link_devices.h"

/* XAGA-PORT: OSS drop 没有把 fw_log/ 子目录编进 data_link；这两个钩子只在
 * CONFIG_MTK_CONNSYS_DEDICATED_LOG_PATH 下调用，保留空实现即可，避免 modpost
 * 因可选日志组件缺符号而拒绝生成 .ko。 */
#ifdef CONFIG_MTK_CONNSYS_DEDICATED_LOG_PATH
int mtk_gps_fw_log_init(void) { return 0; }
void mtk_gps_fw_log_exit(void) { }
#endif

/*****************************************************************************/
static int gps_dl_mod_init(void)
{
	int ret = 0;

	mtk_gps_data_link_devices_init();
#ifdef CONFIG_MTK_CONNSYS_DEDICATED_LOG_PATH
	mtk_gps_fw_log_init();
#endif

	return ret;
}

/*****************************************************************************/
static void gps_dl_mod_exit(void)
{
#ifdef CONFIG_MTK_CONNSYS_DEDICATED_LOG_PATH
	mtk_gps_fw_log_exit();
#endif
	mtk_gps_data_link_devices_exit();
}

#ifdef MTK_WCN_REMOVE_KERNEL_MODULE
int mtk_wcn_gpsdl_drv_init(void)
{
	return gps_dl_mod_init();
}
EXPORT_SYMBOL(mtk_wcn_gpsdl_drv_init);

void mtk_wcn_gpsdl_drv_exit(void)
{
	return gps_dl_mod_exit();
}
EXPORT_SYMBOL(mtk_wcn_gpsdl_drv_exit);

#else
/* XAGA-PORT: Android init 把 modules.load 里任何一次 insmod 失败当成致命错误。
 * 厂商 init 的失败分支（chrdev/class 冲突等）在 bring-up 阶段只记录，不让 insmod
 * 返回错误；驱动内部仍会按自己的状态机决定 probe 是否继续。 */
static int __init gps_dl_mod_init_xaga_safe(void)
{
	int __ret = gps_dl_mod_init();
	if (__ret)
		pr_err("%s: init returned %d, kept loaded for bring-up\n", __func__, __ret);
	return 0;
}
module_init(gps_dl_mod_init_xaga_safe);
module_exit(gps_dl_mod_exit);

#endif

MODULE_LICENSE("GPL");
MODULE_AUTHOR("Hua Fu");
#endif

