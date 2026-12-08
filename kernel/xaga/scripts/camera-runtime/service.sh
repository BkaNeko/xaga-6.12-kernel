#!/system/bin/sh
MODDIR=${0%/*}
while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 2; done
exec > "$MODDIR/load.log" 2>&1
sh "$MODDIR/camera-test/load-camera-test.sh" || exit 1
# Vidhance dereferences a null reader when the SCP motion sensors are absent.
# Keep real sensors and stabilization enabled when both required types exist.
sensors=$(dumpsys sensorservice)
if echo "$sensors" | grep -q 'android.sensor.gyroscope(4)' &&
   echo "$sensors" | grep -q 'android.sensor.accelerometer(1)'; then
    setprop vendor.vidhance.enabled 1
    echo "Motion sensors available: Vidhance enabled"
else
    setprop vendor.vidhance.enabled 0
    echo "Motion sensors unavailable: ordinary video, Vidhance disabled"
fi
setprop ctl.restart camerahalserver
