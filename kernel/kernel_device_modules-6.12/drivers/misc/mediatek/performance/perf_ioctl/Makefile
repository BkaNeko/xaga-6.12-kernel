# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 本目录在 OSS 里没有 Makefile（构建规则只存在于
# ../BUILD.bazel 的 mtk_perf_ioctl / mtk_ioctl_powerhal / mtk_sbe_ioctl /
# mtk_ioctl_touch_boost / mtk_perf_ioctl_magt 五个 ko 目标里）。
# 这五个模块是 perf HAL（vendor 侧 libperfmgr）的 ioctl 入口，也是
# fpsgo_v3 的 ko_deps；缺它们 fpsgo/perf 整条链都起不来。
# 父级挂载：../Makefile 里的 obj-$(CONFIG_MTK_PERFORMANCE_MODULE) += perf_ioctl/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/perf_ioctl/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/pelt_hint/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sched/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/mt-plat/
# XAGA-PORT: 补三处 OSS 缺失的头路径
#  - kernel/sched/sched.h（perf_ioctl_magt.h、pelt_hint 直接 include "sched/sched.h"）
#  - fpsgo_v3 的 fpsgo_frame_info.h（fpsgo_v3/include）
ccflags-y += -I$(srctree)/kernel
# XAGA-PORT: perf_ioctl_magt.h 用 "sched/eas/eas_plus.h"（MTK sched 扩展），
# 该头在 dm 树 drivers/misc/mediatek/sched/eas/ 下 → -I 要指到 mediatek/ 一层。
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/fpsgo_v3/base/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/performance/fpsgo_v3/

# XAGA-PORT: 【暂缓】perf_ioctl 家族在本 OSS 快照里编不过 —— 不是规则问题，
# 而是源码/头版本不一致（无法用 Makefile 修）：
#   1) perf_ioctl.h 用到 struct render_fw_info / render_fps_info，这两个结构
#      只在 fpsgo_v8/base/include/fpsgo_frame_info.h 里有，fpsgo_v3 的同名头
#      没有定义 → "array has incomplete element type"；
#   2) magt2fpsgo_get_fpsgo_frame_info 在 perf_ioctl_magt.c 里的函数指针原型
#      与 fpsgo_v8 头不一致（少了 int max_num 形参）→ redefinition 错误。
# 结论：需要先把 perf_ioctl 对齐到 fpsgo_v3 的 API（或改用 fpsgo_v8 路径），
# 属于源码移植工单，不阻塞开机（perf HAL 的 ioctl 只在用户态 perfmgr 用到）。
# 规则先保留在下面，修好后去掉注释即可：
#
# obj-$(CONFIG_MTK_PERFORMANCE_MODULE) += mtk_perf_ioctl.o
# mtk_perf_ioctl-y := perf_ioctl.o
#
# obj-$(CONFIG_MTK_PERFORMANCE_MODULE) += mtk_ioctl_powerhal.o
# mtk_ioctl_powerhal-y := ioctl_powerhal.o
#
# obj-$(CONFIG_MTK_PERFORMANCE_MODULE) += mtk_ioctl_touch_boost.o
# mtk_ioctl_touch_boost-y := ioctl_touch_boost.o
#
# obj-$(CONFIG_MTK_SBE) += mtk_sbe_ioctl.o
# mtk_sbe_ioctl-y := sbe_ioctl.o
#
# obj-$(CONFIG_MTK_PERF_IOCTL_MAGT) += mtk_perf_ioctl_magt.o
# mtk_perf_ioctl_magt-y := perf_ioctl_magt.o
