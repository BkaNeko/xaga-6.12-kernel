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
