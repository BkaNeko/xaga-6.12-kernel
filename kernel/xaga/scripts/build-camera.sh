#!/bin/bash
# Reproducible driver-only MT6895 ISP build against an existing kernel output.
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
exec bash "$WS/kernel/xaga/scripts/build-vendor-one.sh" ../../vendor/mediatek/kernel_modules/mtkcam/camsys/mt6895-camera CONFIG_VIDEO_MTK_CAM_ISP_MT6895=m "$@"
