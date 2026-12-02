#!/bin/bash
# XAGA-PORT: adsp-modules
# adsp/Makefile 和 v2/Makefile 的 obj 行在 OSS 树里被清空（bazel 走 BUILD.bazel），
# 但 CONFIG_MTK_AUDIODSP_SUPPORT=m / CONFIG_MTK_ADSP_V2=m 是开的，且 audio_ipi.ko
# 依赖 adsp_* / hook_* 符号。对象列表取自 adsp/BUILD.bazel 的 srcs（6.12 版比
# XagaForge 5.10 多 adsp_platform_wrap/qos/bus_monitor/ipic/dbg_dump/dbg 六个）。
# MT6895 是 v2 平台，只接 v2/，v0/v1/v3 保持不动。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
A=$WS/kernel/kernel_device_modules-6.12/drivers/misc/mediatek/adsp
for F in "$A/Makefile" "$A/v2/Makefile"; do
  grep -q 'XAGA-PORT: adsp-modules' "$F" && { echo "已打过补丁: $(basename $(dirname $F))/Makefile"; continue; }
  case "$F" in
    */v2/Makefile)
      cat >> "$F" <<'MK'

# XAGA-PORT: adsp-modules -- 恢复 classic make 规则（OSS 树只剩 include 路径）
obj-$(CONFIG_MTK_ADSP_V2) += adsp-v2.o
adsp-v2-objs += adsp_driver_v2.o
adsp-v2-objs += adsp_clk_audio.o
adsp-v2-objs += adsp_platform.o
MK
      ;;
    *)
      cat >> "$F" <<'MK'

# XAGA-PORT: adsp-modules -- 恢复 classic make 规则（OSS 树只剩 include 路径）
# 对象列表来自 BUILD.bazel adsp target 的 srcs
obj-$(CONFIG_MTK_AUDIODSP_SUPPORT) += adsp.o
obj-$(CONFIG_MTK_ADSP_V2) += v2/
adsp-objs += adsp_core.o
adsp-objs += adsp_fs.o
adsp-objs += adsp_semaphore.o
adsp-objs += adsp_logger.o
adsp-objs += adsp_feature_table.o
adsp-objs += adsp_timesync.o
adsp-objs += adsp_awake.o
adsp-objs += adsp_reserved_mem.o
adsp-objs += adsp_platform_wrap.o
adsp-objs += adsp_mbox.o
adsp-objs += adsp_platform_driver.o
adsp-objs += adsp_excep.o
adsp-objs += adsp_qos.o
adsp-objs += adsp_bus_monitor.o
adsp-objs += adsp_ipic.o
adsp-objs += adsp_dbg_dump.o
adsp-objs += adsp_dbg.o
MK
      ;;
  esac
  echo "patched $F"
done
