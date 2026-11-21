// SPDX-License-Identifier: GPL-2.0
/*
 * xaga-scmi-stub — QEMU bring-up stand-in for the tinysys SCMI provider.
 *
 * 背景（为什么需要它）
 * --------------------
 * xaga(MT6895) 的显示栈（mediatek-drm / mtk-mml / mtk-mminfra）通过 SCMI 向
 * tinysys 侧（SSPM/MML）索取 MML 的上下文与 QoS 信息，用到两个由
 * drivers/misc/mediatek/tinysys_scmi/tinysys-scmi-drv.c 导出的符号：
 *
 *     struct scmi_tinysys_info_st *get_scmi_tinysys_info(void);
 *     int scmi_tinysys_common_set(const struct scmi_protocol_handle *ph, ...);
 *
 * 那份 tinysys 驱动是按厂商 6.12 树的 SCMI 内部实现写的：它直接使用
 * `struct scmi_protocol_handle` 与 `struct scmi_xfer` 的**内部字段**
 * （ph->xops->xfer_get_init / do_xfer / xfer_put，t->tx.buf），而这两个结构
 * 在 6.12 的公共头 <linux/scmi_protocol.h> 里是不完整类型，内核也没有把
 * drivers/firmware/arm_scmi/common.h 提供给外部模块。因此它在本仓库里编译不过，
 * 导致上面两个符号无提供者，进而 mediatek-drm 整条显示链因符号不闭合被剔除，
 * recovery(skyward) 报 "open /dev/dri/card0: No such file or directory"，
 * 屏幕永远出不来。
 *
 * 本模块做的是「功能等价的最小实现」，而不是伪造硬件行为：
 *   - get_scmi_tinysys_info() 返回一个静态句柄，其 ->ph 为空（表示"没有 SCMI
 *     通道"）。调用方在 ph 为空时会走各自的无 SCMI 分支。
 *   - scmi_tinysys_common_set()/get() 在没有通道时返回 -ENODEV，让上层把 MML
 *     相关的可选功能关掉，而不是崩溃。
 *   - 事件注册类接口按空实现处理（QEMU 侧没有 tinysys 回推事件）。
 *
 * 影响面：显示合成的主路径（OVL/RDMA/DSI）不依赖 SCMI；只有 MML 的 QoS/带宽
 * 协商与 mmdvfs 调频会因此退化为默认值。对 recovery UI 与静态画面没有影响。
 *
 * 真机上必须用真正的 tinysys-scmi 驱动替代本模块（把 CONFIG_MTK_TINYSYS_SCMI
 * 的目录规则恢复、并补齐 6.12 SCMI 内部 API 适配）。
 */

#include <linux/module.h>
#include <linux/kernel.h>
#include <linux/errno.h>

/* 与 tinysys-scmi.h 保持一致的最小结构定义（避免引入未导出的 SCMI 内部头）。 */
struct scmi_protocol_handle;

struct scmi_tinysys_info_st {
	void *sdev;
	struct scmi_protocol_handle *ph;
};

struct scmi_tinysys_status {
	u32 value;
};

typedef void (*f_handler_t)(u32 feature_id, void *report);

static struct scmi_tinysys_info_st xaga_stub_tinfo;

struct scmi_tinysys_info_st *get_scmi_tinysys_info(void)
{
	/* ph == NULL：调用方据此跳过 SCMI 交互。 */
	return &xaga_stub_tinfo;
}
EXPORT_SYMBOL_GPL(get_scmi_tinysys_info);

int scmi_tinysys_common_set(const struct scmi_protocol_handle *ph, u32 feature_id,
			    u32 p1, u32 p2, u32 p3, u32 p4, u32 p5)
{
	pr_debug("xaga-scmi-stub: common_set(feature=%u) -> ENODEV\n", feature_id);
	return -ENODEV;
}
EXPORT_SYMBOL_GPL(scmi_tinysys_common_set);

int scmi_tinysys_common_get(const struct scmi_protocol_handle *ph, u32 feature_id,
			    u32 p1, struct scmi_tinysys_status *rvalue)
{
	if (rvalue)
		rvalue->value = 0;
	return -ENODEV;
}
EXPORT_SYMBOL_GPL(scmi_tinysys_common_get);

int scmi_tinysys_slbc_ctrl(const struct scmi_protocol_handle *ph, u32 cmd,
			   u32 r1, u32 r2, u32 r3, u32 r4, void *rvalue)
{
	return -ENODEV;
}
EXPORT_SYMBOL_GPL(scmi_tinysys_slbc_ctrl);

int scmi_tinysys_event_notify(u32 feature_id, u32 notify_enable)
{
	return -ENODEV;
}
EXPORT_SYMBOL_GPL(scmi_tinysys_event_notify);

void scmi_tinysys_register_event_notifier(u32 feature_id, f_handler_t hand)
{
	/* QEMU 侧没有 tinysys 事件源，注册即为空操作。 */
}
EXPORT_SYMBOL_GPL(scmi_tinysys_register_event_notifier);

static int __init xaga_scmi_stub_init(void)
{
	pr_info("xaga-scmi-stub: QEMU bring-up stub for tinysys SCMI loaded (ph=NULL)\n");
	return 0;
}

static void __exit xaga_scmi_stub_exit(void)
{
}

module_init(xaga_scmi_stub_init);
module_exit(xaga_scmi_stub_exit);

MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("xaga QEMU bring-up stub for the tinysys SCMI provider");
