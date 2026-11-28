#!/bin/bash
# ---------------------------------------------------------------------------
# build-gpu.sh — xaga (MT6895) GPU 栈：Mali r54 接入构建
#
# 背景：手机用户态 libGLES_mali.so / mali_csffw.bin 是 r54p1（UK 1.38），而 OSS 树里
# 只有 r32p1 的 Mali；这里用 vendor/mediatek/kernel_modules/gpu/mali-r54 里的
# r54p1-11eac0 内核驱动（来自 cixtech/cix_opensource__gpu_kernel@fb5839a，与手机
# 用户态版本一致）配合树内 GED / GPUEB / GPUFREQ，构建出能在 6.12 / Clang 22 下
# 加载的 Mali 内核模块。GLES 用户态不动。
#
# 关键：Mali 源码里大量使用 IS_ENABLED(CONFIG_MALI_*)。kbuild 不会把命令行传入的
# CONFIG_*=y 变成 -D（那只对 obj-$(CONFIG_X) 起作用），必须像 ARM 官方 Makefile 那样
# 用 EXTRA_CFLAGS 显式 -DCONFIG_MALI_X=1 传入。否则 CONFIG_MALI_REAL_HW 为假，
# kbase_install/release/synchronize_irqs 会被 #if 掉，模块加载时缺符号。
# 这正是第一版 GPU 测试镜像 Mali 不 probe 的根因之一。
#
# 产出（都复制到 $OUT/vb-modules/）：
#   ged.ko  mtk_mdpm.ko  mtk_qos.ko          ← 树内 vendor/device_modules（Makefile 已修）
#   mali_kbase.ko                            ← 仓库内 mali-r54（r54p1-11eac0）
#   mali_mgm.ko  mali_prot_alloc.ko          ← 树内 mali_avalon/a16w 的两个源文件
#
# 其余 GPU 依赖（gpueb / gpufreq / pbm / sspm_v3 / thermal_interface / dvfsrc 等）
# 由常规 vendor 构建产出，这里不重复。
#
# 用法：
#   CLANG=<llvm-22 根> bash scripts/build-gpu.sh
# 环境：
#   CLANG   工具链根（含 bin/clang、bin/ld.lld），默认 /usr
#   OUT     内核构建目录，默认 <repo>/out
#   JOBS    并行度，默认 nproc
# ---------------------------------------------------------------------------
set -euo pipefail

WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$WS"

export CLANG=${CLANG:-/usr}
OUT=${OUT:-$WS/out}
JOBS=${JOBS:-$(nproc)}

[ -x "$CLANG/bin/clang" ] || { echo "缺少工具链: $CLANG/bin/clang (设 CLANG=...)" >&2; exit 1; }
[ -f "$OUT/Module.symvers" ] || { echo "内核尚未构建（缺 $OUT/Module.symvers），先运行 scripts/build.sh kernel" >&2; exit 1; }

MALI=$WS/vendor/mediatek/kernel_modules/gpu/mali-r54/drivers/gpu/arm/midgard
[ -f "$MALI/Kbuild" ] || { echo "缺少 Mali r54 源码: $MALI" >&2; exit 1; }

# 与 build-vendor-one.sh 相同的环境
export PATH="$CLANG/bin:$PATH:/usr/sbin"
export LD_LIBRARY_PATH="${CLANG_LIBPATH:-$CLANG/lib}:${LD_LIBRARY_PATH:-}"
export ARCH=arm64 LLVM=1 LLVM_IAS=1
export MTK_PLATFORM=${MTK_PLATFORM:-mt6895}
export KCONFIG_EXT_PREFIX="$WS/vendor/device_modules/"
export DEVICE_MODULES_REL_DIR=../vendor/device_modules
export DEVICE_MODULES_PATH='$(srctree)/../vendor/device_modules'
export STRIP="$CLANG/bin/llvm-strip"

KM=(make -C "$WS/kernel" O="$OUT" -j"$JOBS")

# ---------------------------------------------------------------------------
# 1. 树内 GED / MDPM / QOS（Makefile 已在仓库里修好，直接编）
# ---------------------------------------------------------------------------
for rel in drivers/gpu/mediatek/ged drivers/misc/mediatek/mdpm drivers/misc/mediatek/qos; do
  echo "== vendor $rel"
  CLANG="$CLANG" JOBS="$JOBS" bash scripts/build-vendor-one.sh "$rel"
done

# ---------------------------------------------------------------------------
# 2. Mali r54 内核驱动（仓库内源码，外部模块方式构建，不改源码树）
#    CONFIG_* 必须同时以 make 变量（给 Kbuild 的 ifeq / obj-$(...) 用）和
#    -D（给源码里的 IS_ENABLED 用）两套传入，见文件头的说明。
#    CIX 电源模型是 cixtech 自家功能，手机用户态不用；KUTF 是测试框架。
echo "== Mali r54 (mali_kbase)"
MALI_DEFS="-DCONFIG_MALI_MIDGARD=1 -DCONFIG_MALI_CSF_SUPPORT=1 -DCONFIG_MALI_REAL_HW=1 -DCONFIG_MALI_PLATFORM_NAME='\"devicetree\"' -DCONFIG_LARGE_PAGE_SUPPORT=1"
"${KM[@]}" M="$MALI" modules \
  CONFIG_MALI_MIDGARD=m \
  CONFIG_MALI_PLATFORM_NAME=devicetree \
  CONFIG_MALI_CSF_SUPPORT=y \
  CONFIG_MALI_KUTF=n \
  CONFIG_MALI_CIX_POWER_MODEL=n \
  CONFIG_MALI_REAL_HW=y \
  EXTRA_CFLAGS="$MALI_DEFS" \
  KCFLAGS=-D__ANDROID_COMMON_KERNEL__ \
  KBUILD_MODPOST_WARN=1

# ---------------------------------------------------------------------------
# 3. MGM / 受保护内存分配器（树内 mali_avalon/a16w 的两个源文件）
#    复制到构建目录并用 scripts/gpu/a16w-6.12.Kbuild（a16w 自带的 Kbuild 是
#    给 5.10 写的，6.12 下直接编不过）。
# ---------------------------------------------------------------------------
A16W=$WS/vendor/mediatek/kernel_modules/gpu/mt6895/mali_avalon/a16w
echo "== mali_mgm / mali_prot_alloc (a16w)"
SUPPORT=$OUT/gpu-support
rm -rf "$SUPPORT"; mkdir -p "$SUPPORT"
cp "$A16W/drivers/base/arm/memory_group_manager/memory_group_manager.c" \
   "$A16W/drivers/base/arm/memory_group_manager/mtk_platform_utils.h" \
   "$A16W/drivers/base/arm/protected_memory_allocator/protected_memory_allocator.c" "$SUPPORT/"
cp "$WS/scripts/gpu/a16w-6.12.Kbuild" "$SUPPORT/Kbuild"
"${KM[@]}" M="$SUPPORT" modules \
  KCFLAGS="-I$A16W/include -I$A16W/drivers/gpu/arm/midgard/include -DCONFIG_MALI_MTK_GPU_PROTECTED_MEMORY_SUPPORT=1" \
  KBUILD_MODPOST_WARN=1

# ---------------------------------------------------------------------------
# 4. 收拢到模块池
# ---------------------------------------------------------------------------
mkdir -p "$OUT/vb-modules"
for ko in \
  "$WS/vendor/device_modules/drivers/gpu/mediatek/ged/ged.ko" \
  "$WS/vendor/device_modules/drivers/misc/mediatek/mdpm/mtk_mdpm.ko" \
  "$WS/vendor/device_modules/drivers/misc/mediatek/qos/mtk_qos.ko" \
  "$MALI/mali_kbase.ko" \
  "$SUPPORT/mali_mgm.ko" "$SUPPORT/mali_prot_alloc.ko"; do
  [ -f "$ko" ] || { echo "缺少产物: $ko" >&2; exit 1; }
  "$STRIP" --strip-debug "$ko" -o "$OUT/vb-modules/$(basename "$ko")" 2>/dev/null || cp "$ko" "$OUT/vb-modules/"
  echo "   + $(basename "$ko")"
done

echo
echo "== 完成。GPU 模块分层加载顺序见 scripts/gpu/xaga-gpu-stage.names"
echo "   下一步：把 16 个模块追加到 vendor_boot 的 modules.load（仅 Android 启动），再跑符号闭包校验"
