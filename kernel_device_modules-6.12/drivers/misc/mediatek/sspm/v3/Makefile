# XAGA-PORT: 规则被 OSS 注释（-y 列表本身是完整的）。sspm_v3.ko 提供
# sspm_ipi_* / sspm_ipidev，是 dvfsrc-helper / met / cm_mgr 的上游。
obj-$(CONFIG_MTK_TINYSYS_SSPM_SUPPORT) += sspm_v3.o

sspm_v3-y += sspm_sysfs.o
sspm_v3-y += sspm_helper.o
sspm_v3-y += sspm_plt.o
sspm_v3-y += sspm_logger_impl.o
sspm_v3-y += sspm_timesync.o

sspm_v3-$(CONFIG_OF_RESERVED_MEM) += sspm_reservedmem.o

ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sspm/v3
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/tinysys_scmi

#ccflags-y += -DDEBUG
