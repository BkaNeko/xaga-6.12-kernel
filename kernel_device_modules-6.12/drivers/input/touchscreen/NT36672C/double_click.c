// SPDX-License-Identifier: GPL-2.0
/*
 * Novatek NT36672E (xaga) - double click state helper.
 *
 * 5.10 had this as a standalone module (drivers/input/touchscreen/double_click.c,
 * CONFIG_TOUCHSCREEN_NVT36672C_DOUBLE_CLICK) exporting tp_enable_doubleclick()
 * for the touch driver while the display driver (mtk_dsi.c, l16 panels) queried
 * is_tp_doubleclick_enable().
 *
 * XAGA-PORT (6.12): the 6.12 display stack has no double-click consumer at all
 * and the standalone module was not carried over, so the two helpers are folded
 * into this driver to keep the touch driver's logic identical to 5.10. They are
 * deliberately not EXPORT_SYMBOL()'d: nothing outside this module needs them,
 * and keeping them unexported means a future standalone double_click.ko can
 * still be added without a symbol clash.
 */

#include <linux/kernel.h>
#include <linux/types.h>
#include <linux/module.h>

static bool doubleclick;

void tp_enable_doubleclick(bool state)
{
	doubleclick = state;
}

bool is_tp_doubleclick_enable(void)
{
	return doubleclick;
}
