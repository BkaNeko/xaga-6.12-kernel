# SPDX-License-Identifier: GPL-2.0

obj-$(CONFIG_MTK_DEVINFO)        += mtk-devinfo.o

#obj-$(CONFIG_MT6681_EFUSE)        += nvmem-mt6681-efuse.o
#nvmem-mt6681-efuse-y              := mt6681-efuse.o

# XAGA-PORT: MT635x PMIC efuse (module name matches the stock vendor_dlkm).
obj-$(CONFIG_MT635X_EFUSE) += nvmem-mt635x-efuse.o
nvmem-mt635x-efuse-y := mt635x-efuse.o
