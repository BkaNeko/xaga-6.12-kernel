# SPDX-License-Identifier: GPL-2.0-only
#
# XAGA-PORT: 6.12 内核没有 ION，而 MIUI 的相机/显示 allocator
# (libion.so / libion_mtk.so) 仍然发 4.14 ION 的 handle 式 ioctl。
# 本模块在 6.12 的 dma-heap 之上实现同一套 ABI，注册成 /dev/ion。
# 移植自 android_kernel_modules_xiaomi_mt6853_k612 的 cannon-ion.c。
obj-$(CONFIG_MTK_ION_COMPAT) += ion-compat.o
