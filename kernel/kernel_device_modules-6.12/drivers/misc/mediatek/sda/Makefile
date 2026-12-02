ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include/
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/sda/include
ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/aee/aed/
ccflags-y += -I$(srctree)/kernel/


# XAGA-PORT: sda/irq-dbg -- 导出 mt_irq_dump_status（UFS/显示等模块使用）
# XAGA-PORT: irq-dbg-module -- 导出 mt_irq_dump_status，必须生成独立 .ko
obj-m += irq-dbg.o
obj-$(CONFIG_MTK_SDA)     += systracker.o cache-parity.o dbg_error_flag.o
