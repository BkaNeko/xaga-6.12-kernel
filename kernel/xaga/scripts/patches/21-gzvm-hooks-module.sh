#!/bin/bash
# XAGA-PORT: build the GenieZone vendor hooks module.
# drivers/hooks/geniezone_vendor_hooks/gzvm_hooks.c exports
# gzvm_register_iommu_sync_cb, used by mtk-iommu-vendor; the OSS Makefile
# has the only obj rule commented out, so the provider was never built.
set -e
F=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../kernel/kernel_device_modules-6.12" && pwd)/drivers/hooks/geniezone_vendor_hooks/Makefile
grep -q 'XAGA-PORT: gzvm-hooks' "$F" && { echo "已打过补丁"; exit 0; }
cat >> "$F" <<'EOF'

# XAGA-PORT: gzvm-hooks -- 提供 gzvm_register_iommu_sync_cb（mtk-iommu-vendor 依赖）
obj-$(CONFIG_MTK_GZVM_VENDOR_HOOKS) += gzvm_hooks.o
EOF
echo "已恢复 gzvm_hooks 构建规则"
