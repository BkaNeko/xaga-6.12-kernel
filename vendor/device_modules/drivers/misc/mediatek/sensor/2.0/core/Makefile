# SPDX-License-Identifier: GPL-2.0
#
# XAGA-PORT: OSS 树里本文件是空的（0 条 obj 规则），于是 hf_manager.ko 从来没被编过。
# 后果：hf_device_register / hf_device_unregister / hf_manager_create / hf_manager_destroy
#       等 20+ 个导出符号全缺，accel_common / alsps_common / baro_common / mag_common /
#       gyro_common / fusion / situation / step_counter 以及 sensorhub.ko 全部挂在上面。
# 符号沿用同目录已存在的 CONFIG_MTK_SENSORHUB（sensor/2.0/sensorhub/Kconfig:1）。
obj-$(CONFIG_MTK_SENSORHUB) += hf_manager.o
