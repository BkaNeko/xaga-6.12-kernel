# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: OSS drop 没有这个 Makefile，drivers/dma-buf/heaps/ 因此从未被编译，
# system_heap.ko 缺失 → dma_buf_get_gid / mtk_dma_buf_set_name 无提供者
# （mediatek-drm、mtk-mml、vcodec 都依赖）。内核树里的同名 mainline 实现不含
# 这些 MTK 扩展符号，不能替代。
obj-y += heaps/
