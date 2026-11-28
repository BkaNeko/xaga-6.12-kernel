# SPDX-License-Identifier: GPL-2.0
#
# Copyright (c) 2024 MediaTek Inc.
#

# MT6895 has no separate directory in this drop; 6881 is the matching
# GCE (0x1e980000/0x1e990000) and LARB layout.
PLATFORM := 6881
# XAGA-PORT: pkvm-cmdq-hyp -- self-contained external-module hyp build (platform 6881).

subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/include
subdir-ccflags-y += -I$(src)
subdir-ccflags-y += -I$(src)/$(PLATFORM)
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/pkvm_mgmt/hyp/include
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/pkvm_mgmt/hyp
subdir-ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/pkvm_mgmt

subdir-ccflags-y += -DCMDQ_DEBUG
subdir-ccflags-y += -DCMDQ_IOVA

hyp-obj-y := pkvm_cmdq_hyp.o $(PLATFORM)/pkvm_cmdq_platform.o \
	$(PLATFORM)/isp_sec_platform.o $(PLATFORM)/fd_sec_platform.o \
	$(PLATFORM)/mdp_sec_platform.o secio_api.o

$(obj)/secio_api.nvhe.o: $(DEVICE_MODULES_PATH)/drivers/misc/mediatek/pkvm_mgmt/hyp/secio_api.c FORCE
	$(call if_changed_rule,cc_o_c)

# The in-tree Makefile.module expects module.lds.S relative to $(objtree),
# which does not exist for an external module build.
$(obj)/hyp.lds: $(srctree)/arch/arm64/kvm/hyp/nvhe/module.lds.S FORCE
	$(call if_changed_dep,cpp_lds_S)
include $(srctree)/arch/arm64/kvm/hyp/nvhe/Makefile.nvhe
ccflags-y += -I$(srctree)/arch/arm64/kvm/hyp/include/module
ccflags-y += -DMODULE
