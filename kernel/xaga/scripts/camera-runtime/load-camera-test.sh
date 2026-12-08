#!/system/bin/sh
set -eu
[ "$(id -u)" = 0 ] || { echo "Run as root"; exit 1; }
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
while IFS= read -r file; do
    name=${file%.ko}
    name=$(echo "$name" | tr '-' '_')
    if [ -d "/sys/module/$name" ]; then
        echo "already loaded: $name"
    else
        echo "loading: $file"
        insmod "$base/$file" || { echo "FAILED: $file; save dmesg before retrying"; exit 1; }
    fi
done < "$base/modules.load.camera-test"
# The stock ueventd has no rule for the newly supplied CCD node.
# Keep access restricted to the camera service and camera group.
if [ -c /dev/mtk_ccd ]; then
    chown cameraserver:camera /dev/mtk_ccd
    chmod 0660 /dev/mtk_ccd
fi
echo "Modules loaded; this does not verify sensor probe or camera streaming."
