#!/bin/bash
# XAGA-PORT: build-only placeholder for the proprietary Xiaomi fingerprint SPI
# header.  The OSS drop ships drivers/spi/fp_spi.h as a symlink into a
# proprietary mifingerprint tree that does not exist, which breaks the SPI
# controller build before it can even be compiled.
# spi-mt65xx.c only needs the fingerprint controller name and a private
# pointer; xaga does not enable the fingerprint driver in this bring-up.
set -e
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
H=$WS/kernel/kernel_device_modules-6.12/drivers/spi/fp_spi.h
if [ -L "$H" ] && [ -f "$H" ]; then
  echo "已有真实 fp_spi.h（符号链接目标存在），保留不覆盖"
  exit 0
fi
if [ -f "$H" ] && [ ! -L "$H" ]; then
  grep -q 'XAGA-PORT: fp-spi-stub' "$H" && { echo "已打过补丁: fp-spi-stub"; exit 0; }
  echo "已有真实 fp_spi.h，保留不覆盖"
  exit 0
fi
[ -L "$H" ] && rm -f "$H"
cat > "$H" <<'EOF'
/* SPDX-License-Identifier: GPL-2.0 */
/*
 * XAGA-PORT: fp-spi-stub -- build-only placeholder for the proprietary
 * Xiaomi fingerprint SPI header (mifingerprint) that is absent from the
 * OSS drop.  spi-mt65xx.c only uses FP_USE_SPI, FP_USE_SPI_LENGTH and the
 * private fingerprint_ms pointer; xaga does not enable that driver here.
 */
#ifndef _XAGA_FP_SPI_STUB_H
#define _XAGA_FP_SPI_STUB_H
struct mtk_spi;
static struct mtk_spi *fingerprint_ms;
#define FP_USE_SPI "__xaga_no_fp__"
#define FP_USE_SPI_LENGTH 14
#endif
EOF
echo "已写入 fp_spi.h 构建占位头"
