#!/bin/bash
# XAGA-PORT: audio-ipi-module
# audio_ipi/Makefile 的 obj 行在 OSS 树里被整段注释（bazel 走 BUILD.bazel），
# 但 CONFIG_MTK_AUDIO_IPI=m 是开的，且 vow/ver01 的 mtk-vow.ko 依赖它导出的
# audio_send_ipi_msg / audio_task_register_callback。补回 classic make 规则。
# 对象列表与 XagaForge 5.10 android_kernel_xiaomi_mt6895 的 audio_ipi/Makefile 一致。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
F=$WS/kernel/kernel_device_modules-6.12/drivers/misc/mediatek/audio_ipi/Makefile
grep -q 'XAGA-PORT: audio-ipi-module' "$F" && { echo "已打过补丁: audio-ipi-module"; exit 0; }
python3 - "$F" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
old = """### target object
# obj-$(CONFIG_MTK_AUDIO_IPI) += audio_ipi.o

### build codes
# audio_ipi-objs += common/audio_ipi.o
# audio_ipi-objs += common/audio_task_manager.o
# audio_ipi-objs += common/audio_messenger_ipi.o
# audio_ipi-objs += common/audio_ipi_queue.o
# audio_ipi-objs += common/adsp_ipi_queue.o
# audio_ipi-objs += common/audio_ipi_dma.o
# audio_ipi-objs += common/audio_ringbuf.o
# audio_ipi-objs += common/audio_ipi_platform_common.o

### platform codes
# IPI_PLATFORM_VERSION = v4
# audio_ipi-objs += $(IPI_PLATFORM_VERSION)/audio_ipi_platform.o
"""
new = """# XAGA-PORT: audio-ipi-module -- 恢复被注释的 classic make 规则
### target object
obj-$(CONFIG_MTK_AUDIO_IPI) += audio_ipi.o

### build codes
audio_ipi-objs += common/audio_ipi.o
audio_ipi-objs += common/audio_task_manager.o
audio_ipi-objs += common/audio_messenger_ipi.o
audio_ipi-objs += common/audio_ipi_queue.o
audio_ipi-objs += common/adsp_ipi_queue.o
audio_ipi-objs += common/audio_ipi_dma.o
audio_ipi-objs += common/audio_ringbuf.o
audio_ipi-objs += common/audio_ipi_platform_common.o

### platform codes
IPI_PLATFORM_VERSION = v4
audio_ipi-objs += $(IPI_PLATFORM_VERSION)/audio_ipi_platform.o
"""
assert old in s, 'anchor not found'
open(p, 'w', encoding='utf-8').write(s.replace(old, new, 1))
print('patched audio_ipi/Makefile')
PY
