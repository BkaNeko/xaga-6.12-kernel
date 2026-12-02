#!/bin/bash
# 补齐 OSS 树中缺失（未公开 DDK/proprietary）的 Kconfig 引用，避免 kconfig 解析失败。
# 说明：占位文件不含任何 config，因此相关目录永远不会被编入；真正需要时再从 5.10 基线移植。
set -e
DM=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)
files="
drivers/gpu/drm/mediatek/mediatek_v2/driver_novatek/V2/D2/vis_display/Kconfig
drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_auto/Kconfig
drivers/input/misc/aac_haptic/Kconfig
drivers/input/misc/cs40l26_haptic/Kconfig
drivers/input/misc/si_haptic/Kconfig
drivers/input/touchscreen/BoTai_Multi_Touch/Kconfig
drivers/input/touchscreen/GT9966/Kconfig
drivers/input/touchscreen/NT36532/Kconfig
drivers/misc/mediatek/sensor/1.0/accelerometer/bmi160-i2c/Kconfig
drivers/misc/mediatek/sensor/1.0/accelerometer/lis3dh/Kconfig
drivers/misc/mediatek/sensor/1.0/accelerometer/mc3433/Kconfig
drivers/misc/mediatek/sensor/1.0/accelerometer/mpu6050g/Kconfig
drivers/misc/mediatek/sensor/1.0/gyroscope/bmi160gy-i2c/Kconfig
drivers/misc/mediatek/sensor/1.0/gyroscope/mpu6050gy/Kconfig
drivers/misc/mediatek/sensor/1.0/magnetometer/akm09915/Kconfig
drivers/misc/mediatek/sensor/1.0/sensorHub/SCP_sensorHub/Kconfig
drivers/misc/mediatek/sensor/1.0/sensorHub/SCP_sensorHub_v1/Kconfig
drivers/misc/mediatek/sensor/1.0/sensorHub/SCP_shf/Kconfig
"
for f in $files; do
  if [ ! -f "$DM/$f" ]; then
    mkdir -p "$DM/$(dirname "$f")"
    printf '# XAGA-PORT: stub for missing proprietary DDK subtree (%s)\n' "$(basename "$(dirname "$f")")" > "$DM/$f"
    echo "[stub] $f"
  fi
done
echo "done"
