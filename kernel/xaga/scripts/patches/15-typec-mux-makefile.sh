#!/bin/bash
# XAGA-PORT: build the vendor Type-C mux switch driver.
#
# kernel/kernel_device_modules-6.12/drivers/misc/mediatek/typec/mux/ ships
# mux_switch.c (compatible "mediatek,typec_mux_switch" / "mediatek,typec_switch")
# and Kconfig exposes it as CONFIG_MTK_USB_TYPEC_MUX (which our .config sets to
# =m), but the Makefile only builds pi3dpx1205a.o.  So the DT node
# /soc/typec_mux_switch had no driver, the typec role never reached the
# mtu3 controller, and USB stayed "not attached" (no adb, no OTG VBUS).
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/drivers/misc/mediatek/typec/mux/Makefile
grep -q 'XAGA-PORT: typec-mux-makefile' "$F" && { echo "已打过补丁"; exit 0; }
cp "$F" "$F.orig"
# The OSS file has no trailing newline; without this the appended comment would
# be glued onto the pi3dpx1205a rule.
[ -n "$(tail -c1 "$F")" ] && printf '\n' >> "$F"
printf '%s\n' \
  '# XAGA-PORT: typec-mux-makefile（OSS 只留了 pi3dpx1205a 的规则，mux_switch.c 从未编译）' \
  'obj-$(CONFIG_MTK_USB_TYPEC_MUX) += mux_switch.o' >> "$F"
echo "[patched] typec/mux/Makefile"
tail -3 "$F"
