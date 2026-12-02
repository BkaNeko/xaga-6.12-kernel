# debug KOs for ssc
# XAGA-PORT: the OSS drop commented this whole file out, and the v2 block also
# gated on CONFIG_MTK_SSC_DBG_V1 instead of _V2 (copy-paste slip).
ifeq ($(CONFIG_MTK_SSC_DBG_V1), m)
ifneq ($(wildcard $(src)/v1),)
obj-$(CONFIG_MTK_SSC_DBG_V1) += v1/
endif
endif
ifeq ($(CONFIG_MTK_SSC_DBG_V2), m)
ifneq ($(wildcard $(src)/v2),)
obj-$(CONFIG_MTK_SSC_DBG_V2) += v2/
endif
endif
