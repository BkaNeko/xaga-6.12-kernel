#!/bin/bash
# XAGA-PORT: build bootprof from the OSS mtprof source.
# The 6.12 drop ships bootprof_main.c but has no mtprof Makefile or parent
# rule; isee (TEEI) needs bootprof_log_boot.
set -e
DM=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)
F=$DM/drivers/misc/mediatek/Makefile
M=$DM/drivers/misc/mediatek/mtprof/Makefile
grep -q 'XAGA-PORT: mtprof-bootprof' "$F" && [ -f "$M" ] && { echo "已打过补丁"; exit 0; }
if [ ! -f "$M" ]; then
  cat > "$M" <<'MK'
# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: the OSS 6.12 drop has bootprof_main.c but no Makefile; isee
# (TEEI) needs bootprof_log_boot.
obj-$(CONFIG_MTPROF) += bootprof.o
bootprof-y := bootprof_main.o
MK
fi
grep -q 'XAGA-PORT: mtprof-bootprof' "$F" || cat >> "$F" <<'MK'

# XAGA-PORT: mtprof-bootprof -- bootprof_log_boot 供 isee/TEE 使用
obj-$(CONFIG_MTPROF) += mtprof/
MK
echo "已接入 mtprof/bootprof"
