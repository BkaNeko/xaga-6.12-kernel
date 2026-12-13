/* SPDX-License-Identifier: GPL-2.0 */
#ifndef MTK_XAGA_PROBE_H
#define MTK_XAGA_PROBE_H
struct mtk_ddp_comp;
void xaga_probe_dsi(struct mtk_ddp_comp *comp, const char *stage);
void xaga_probe_ovl(struct mtk_ddp_comp *comp, const char *stage);
#endif
