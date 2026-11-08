# SPDX-License-Identifier: GPL-2.0
# XAGA-PORT: OSS drop 把本目录 Makefile 清空（0 字节），导致 system_heap.ko 等
# 全部编不出来 -> dma_buf_get_gid / mtk_dma_buf_set_name 无提供者（mediatek-drm、
# mtk-mml、vcodec 都依赖它们）。
# 按本目录 BUILD.bazel 的 4 个 define_mgk_ddk_ko() 逐条恢复。
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
# XAGA-PORT: 按 BUILD.bazel 的 includes/header_deps 补齐头文件搜索路径
ccflags-y += -I$(src)                                                    # mtk_dmabuf_events.h 的 TRACE_INCLUDE_PATH=.
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/iommu/arm/arm-smmu-v3       # mtk-smmu-v3.h（system_heap）
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/monitor_hang   # hang_detect.h（heap_debug）

# bazel: define_mgk_ddk_ko(name = "system_heap", out = "system_heap.ko")
obj-$(CONFIG_DEVICE_MODULES_DMABUF_HEAPS_SYSTEM) += system_heap.o
system_heap-y := mtk-deferred-free-helper.o \
		 mtk_cache_pool.o \
		 mtk_dmabuf_monitor.o \
		 mtk_page_pool.o \
		 mtk_system_heap.o

# bazel: define_mgk_ddk_ko(name = "mtk_heap_refill", ko_deps = [":system_heap"])
obj-$(CONFIG_DEVICE_MODULES_DMABUF_HEAPS_REFILL) += mtk_heap_refill.o

# bazel: define_mgk_ddk_ko(name = "mtk_sec_heap", ko_deps = [iommu_gz, trusted_mem, :system_heap])
# XAGA-PORT: 本目录 Kconfig 里没有对应符号，且它依赖 iommu_gz / trusted_mem（安全内存通路，
# xaga bring-up 阶段未启用）——先不编；需要时再按 bazel 恢复。
# XAGA-PORT: 本目录 Kconfig 没有独立符号，借 CONFIG_MTK_TRUSTED_MEMORY_SUBSYSTEM
# （xaga 已在 out/.config 里开了 =m）作为门槛恢复；mtk_disp_sec / mtk_heap_debug
# 需要它导出的 is_mtk_sec_heap_dmabuf。依赖 trusted_mem.ko（已编出）。
obj-$(CONFIG_MTK_TRUSTED_MEMORY_SUBSYSTEM) += mtk_sec_heap.o
mtk_sec_heap-y := mtk_sec_heap_main.o mtk_tmem_interop.o
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/iommu/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/trusted_mem/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/iommu/

# bazel: define_mgk_ddk_ko(name = "mtk_heap_debug")
obj-$(CONFIG_DMABUF_HEAPS_DEBUG) += mtk_heap_debug.o
