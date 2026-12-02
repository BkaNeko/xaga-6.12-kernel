# SPDX-License-Identifier: GPL-2.0 WITH Linux-syscall-note
# 6.12 最小子集：只编 Mali r54 需要的 memory group manager 与受保护内存分配器。
# 由 scripts/build-gpu.sh 复制到构建目录使用，include 路径在命令行传入。
obj-m += mali_mgm.o mali_prot_alloc.o
mali_mgm-y := memory_group_manager.o
mali_prot_alloc-y := protected_memory_allocator.o
CFLAGS_protected_memory_allocator.o += -DCONFIG_MALI_MTK_GPU_PROTECTED_MEMORY_SUPPORT=1
