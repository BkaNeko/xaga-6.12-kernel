# SPDX-License-Identifier: GPL-2.0

# XAGA-PORT: hf_manager 提供者（hf_device_register/hf_manager_create 等全部导出符号的
# 唯一来源），OSS 树把这行注释掉了，导致 2.0 下所有 *_common 与 sensorhub 都缺符号。
obj-$(CONFIG_MTK_SENSORHUB) += core/

obj-$(CONFIG_CUSTOM_KERNEL_SENSORHUB) += mtk_nanohub/
obj-$(CONFIG_MTK_SENSORHUB) += sensorhub/
obj-$(CONFIG_MTK_HF_LSM6DSM_SECONDARY) += lsm6dsm_secondary/
obj-$(CONFIG_MTK_HF_TEST_CASE) += test/
