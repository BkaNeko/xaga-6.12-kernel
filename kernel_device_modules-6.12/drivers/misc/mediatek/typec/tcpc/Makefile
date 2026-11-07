# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 本目录 Makefile 在 OSS drop 里**整个文件缺失**（不是被注释），
# 导致 tcpci_set_cc / tcpm_* 等符号无人提供。这里按本目录 BUILD.bazel 的
# define_mgk_ddk_ko 源清单重建（模块划分与 BUILD.bazel 完全一致）：
#   pd_dbg_info.ko     <- pd_dbg_info.c
#   tcpc_class.ko      <- rt-regmap.c tcpci*.c tcpm.c (+ CONFIG_USB_POWER_DELIVERY 时的 pd_*.c)
#   tcpci_late_sync.ko <- tcpci_late_sync.c
#   rt_pd_manager.ko   <- rt_pd_manager.c
#   tcpc_<chip>.ko     <- tcpc_<chip>.c
# 与 5.10 基线 ../xaga-baseline/.../typec/tcpc/Makefile 的差异（6.12 目录实际对象）：
#   - 无 tcpc_mt6362.c / pd_dpm_uvdm.c / pd_dpm_alt_mode_dc.c（6.12 已删除）→ 不写
#   - 新增 tcpc_mt6379.c / tcpc_rt1718s.c / tcpc_sc2150.c / rt-regmap.c → 加入
#   - 不写 -Werror（6.12 厂商代码告警多，且本仓已有全局 -Wno-error 补丁）

ccflags-y += -Wall
ccflags-y += -DCONFIG_RT_REGMAP
ccflags-y += -I$(src) -I$(src)/inc
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/power/supply/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/mfd/

# ---- tcpc class（Type-C 状态机 + TCPM + 可选的 USB PD 协议栈）----------------
obj-$(CONFIG_PD_DBG_INFO) += pd_dbg_info.o

tcpc_class-y := rt-regmap.o tcpci.o tcpci_alert.o tcpci_core.o tcpci_timer.o tcpci_typec.o tcpm.o

ifneq (,$(filter y m,$(CONFIG_USB_POWER_DELIVERY)))
tcpc_class-y += tcpci_event.o \
                pd_core.o pd_dpm_core.o pd_dpm_alt_mode_dp.o pd_dpm_pdo_select.o pd_dpm_reaction.o \
                pd_policy_engine.o pd_policy_engine_com.o pd_policy_engine_dbg.o \
                pd_policy_engine_dfp.o pd_policy_engine_dr.o pd_policy_engine_drs.o \
                pd_policy_engine_prs.o pd_policy_engine_snk.o pd_policy_engine_src.o \
                pd_policy_engine_ufp.o pd_policy_engine_vcs.o \
                pd_process_evt.o pd_process_evt_com.o pd_process_evt_dbg.o pd_process_evt_drs.o \
                pd_process_evt_prs.o pd_process_evt_snk.o pd_process_evt_src.o \
                pd_process_evt_tcp.o pd_process_evt_vcs.o pd_process_evt_vdm.o
endif

obj-$(CONFIG_TCPC_CLASS) += tcpc_class.o

# ---- class 的卫星模块 --------------------------------------------------------
obj-$(CONFIG_TCPC_CLASS) += tcpci_late_sync.o
obj-$(CONFIG_TCPC_CLASS) += rt_pd_manager.o

# ---- 各 Type-C 控制器 --------------------------------------------------------
obj-$(CONFIG_TCPC_MT6360)  += tcpc_mt6360.o
obj-$(CONFIG_TCPC_MT6370)  += tcpc_mt6370.o
obj-$(CONFIG_TCPC_MT6375)  += tcpc_mt6375.o
obj-$(CONFIG_TCPC_MT6379)  += tcpc_mt6379.o
obj-$(CONFIG_TCPC_RT1711H) += tcpc_rt1711h.o
obj-$(CONFIG_TCPC_RT1718S) += tcpc_rt1718s.o
obj-$(CONFIG_TCPC_SC2150)  += tcpc_sc2150.o
