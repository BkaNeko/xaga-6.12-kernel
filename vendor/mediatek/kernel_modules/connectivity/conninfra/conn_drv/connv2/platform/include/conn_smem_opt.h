/* SPDX-License-Identifier: GPL-2.0 */
/* XAGA-PORT: optional binding for the modem shared-memory helper.
 * conninfra only uses it to advertise the MD/consys shared EMI window.  The
 * provider lives in ccci_md_all.ko, which may not be present in a WiFi/BT-only
 * vendor_boot; resolve it at runtime instead of hard-linking against it.
 */
#ifndef __CONN_SMEM_OPT_H__
#define __CONN_SMEM_OPT_H__

#include <linux/module.h>
#include <linux/types.h>
#include <mtk_ccci_common.h>

typedef phys_addr_t (*conn_get_smem_phy_start_addr_t)(int id,
						      enum SMEM_USER_ID user_id,
						      int *size_o);

static inline phys_addr_t conn_smem_get_phy_start_addr(int id,
						       enum SMEM_USER_ID user_id,
						       int *size_o)
{
	conn_get_smem_phy_start_addr_t fn;
	phys_addr_t addr = 0;

	fn = (conn_get_smem_phy_start_addr_t)symbol_get("get_smem_phy_start_addr");
	if (fn) {
		addr = fn(id, user_id, size_o);
		symbol_put("get_smem_phy_start_addr");
	}
	return addr;
}

#endif /* __CONN_SMEM_OPT_H__ */
