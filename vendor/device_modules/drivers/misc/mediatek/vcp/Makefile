# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: 本目录在 OSS drop 里没有 Makefile（rv/、rv_v2/ 也都没有），
# 导致 vcp_A_register_notify_ex 等符号无人提供。
# 版本选择：mt6895 走 **rv/（VCP v1）**，依据：
#   1) kernel/configs/mt6895_overlay.config: CONFIG_MTK_TINYSYS_VCP_SUPPORT=m（未开 V2）
#   2) interconnect/BUILD.bazel 的 ko_deps 里 mmqos-common 依赖 vcp/rv:vcp_status
#   3) cmdq/mailbox/Makefile 的 include 也是 vcp/rv/
#   （mgk_64_k612_defconfig 同时把 V2 打开，是给 mt6991/mt6993 那类新平台的；
#     rv_v2/ 因此**故意不建 Makefile**，避免两套 vcp_A_register_notify_ex 冲突）
obj-$(CONFIG_MTK_TINYSYS_VCP_SUPPORT) += rv/
