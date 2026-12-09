#!/bin/bash
# Run manually from a packaged four-image directory while the phone is in fastbootd.
set -euo pipefail
cd -- "$(dirname -- "$0")"
sha256sum -c SHA256SUMS
read_var() {
    fastboot getvar "$1" 2>&1 | awk -F': ' -v key="$1" '{sub(/^\(bootloader\) /, "", $1)} $1 == key {gsub(/[[:space:]]/, "", $2); print $2}'
}
if [ "$(read_var is-userspace)" != yes ]; then
    echo 'Enter fastbootd first; ordinary bootloader fastboot cannot resize logical partitions.' >&2
    exit 1
fi
slot=$(read_var current-slot)
case "$slot" in a|b) ;; *) echo 'Cannot determine the active slot.' >&2; exit 1 ;; esac
partition="vendor_dlkm_$slot"
required=$(python3 -c 'import json; print(json.load(open("manifest.json"))["required_vendor_dlkm_partition_bytes"])')
current=$(read_var "partition-size:$partition")
if ! [[ "$current" =~ ^(0x[0-9a-fA-F]+|[0-9]+)$ ]]; then
    echo "Cannot read $partition size; stopping before writes." >&2
    exit 1
fi
if (( current < required )); then
    # Fails without flashing if super has insufficient allocatable space.
    fastboot resize-logical-partition "$partition" "$required"
fi
fastboot flash "$partition" vendor_dlkm.img
fastboot flash "dtbo_$slot" dtbo.img
fastboot flash "boot_$slot" boot.img
fastboot flash "vendor_boot_$slot" vendor_boot.img
echo "Four images written to slot $slot. Reboot with: fastboot reboot"
