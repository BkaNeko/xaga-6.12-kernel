#!/bin/bash
# ---------------------------------------------------------------------------
# build-gpu.sh — xaga (MT6895) GPU 栈的 Mali r54 接入构建
#
# 背景：手机用户态 libGLES_mali.so / mali_csffw.bin 是 r54p1（UK 1.38），而 OSS 树里
# 只有 r32p1 的 Mali；这里用 cixtech 开源的 r54p1-11eac0 内核驱动（与手机用户态
# 哈希一致）配合树内 GED / GPUEB / GPUFREQ，构建出能在 6.12 / Clang 22 下加载的
# Mali 内核模块。GLES 用户态不动。
#
# 产出（都复制到 $OUT/vb-modules/）：
#   ged.ko  mtk_mdpm.ko  mtk_qos.ko          ← 树内 vendor/device_modules（Makefile 已修）
#   mali_kbase.ko                            ← 外部源码 Mali r54（clone 自 cixtech）
#   mali_mgm.ko  mali_prot_alloc.ko          ← 树内 mali_avalon/a16w 的两个源文件
#
# 其余 GPU 依赖（gpueb / gpufreq / pbm / sspm_v3 / thermal_interface / dvfsrc 等）
# 由常规 vendor 构建产出，这里不重复。
#
# 用法：
#   MALI_SRC=<path> bash scripts/build-gpu.sh          # 已有 Mali 源码目录
#   bash scripts/build-gpu.sh                          # 自动 clone 到 ../mali-r54-source
# 环境：
#   CLANG   工具链根（含 bin/clang、bin/ld.lld），默认 /usr
#   OUT     内核构建目录，默认 <repo>/out
#   JOBS    并行度，默认 nproc
#   MALI_SRC Mali r54 源码目录；没有则 git clone 到 $WS/../mali-r54-source
# ---------------------------------------------------------------------------
set -euo pipefail

WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$WS"

export CLANG=${CLANG:-/usr}
OUT=${OUT:-$WS/out}
JOBS=${JOBS:-$(nproc)}
MALI_REPO=https://github.com/cixtech/cix_opensource__gpu_kernel.git
# r54p1-11eac0（与手机 vendor 的 libGLES_mali.so 版本字符串一致）
MALI_COMMIT=fb5839a

[ -x "$CLANG/bin/clang" ] || { echo "缺少工具链: $CLANG/bin/clang (设 CLANG=...)" >&2; exit 1; }
[ -f "$OUT/Module.symvers" ] || { echo "内核尚未构建（缺 $OUT/Module.symvers），先运行 scripts/build.sh kernel" >&2; exit 1; }

# Mali r54 源码：外部 clone，不入库（约 100 MB）
MALI_SRC=${MALI_SRC:-$WS/../mali-r54-source}
if [ ! -d "$MALI_SRC/drivers/gpu/arm/midgard" ]; then
  echo "== clone Mali r54 源码到 $MALI_SRC"
  git clone "$MALI_REPO" "$MALI_SRC"
  git -C "$MALI_SRC" checkout -q "$MALI_COMMIT"
fi
HEAD_MALI=$(git -C "$MALI_SRC" rev-parse --short HEAD 2>/dev/null || echo '?')
echo "== Mali 源码: $MALI_SRC @ $HEAD_MALI（期望 $MALI_COMMIT）"
[ "$HEAD_MALI" = "$MALI_COMMIT" ] || echo "   WARN: 不是期望的 commit，用户态 UK 版本可能不匹配"

# 与 build-vendor-one.sh 相同的环境
export PATH="$CLANG/bin:$PATH:/usr/sbin"
export LD_LIBRARY_PATH="${CLANG_LIBPATH:-$CLANG/lib:${LD_LIBRARY_PATH:-}}"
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
# 2. Mali r54 内核驱动（外部模块方式，不修改源码树）
#    CONFIG_* 通过 make 命令行传入；KBUILD_MODPOST_WARN=1 允许首轮符号未闭合
# ---------------------------------------------------------------------------
echo "== Mali r54 (mali_kbase)"
"${KM[@]}" M="$MALI_SRC/drivers/gpu/arm/midgard" modules \
  CONFIG_MALI_MIDGARD=m \
  CONFIG_MALI_PLATFORM_NAME=devicetree \
  CONFIG_MALI_CSF_SUPPORT=y \
  CONFIG_MALI_KUTF=n \
  CONFIG_MALI_CIX_POWER_MODEL=n \
  CONFIG_MALI_REAL_HW=y \
  KCFLAGS=-D__ANDROID_COMMON_KERNEL__ \
  KBUILD_MODPOST_WARN=1

# ---------------------------------------------------------------------------
# 3. MGM / 受保护内存分配器（树内 mali_avalon/a16w 的两个源文件）
#    源码原地编译，不复制：用 M=<dir> 指向 a16w/drivers/base/arm，
#    由该目录的 Kbuild 决定编哪些。a16w 的 Kbuild 是给 5.10 写的，
#    这里的 scripts/gpu/a16w-6.12.Kbuild 是 6.12 下能工作的最小子集。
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
  "$MALI_SRC/drivers/gpu/arm/midgard/mali_kbase.ko" \
  "$SUPPORT/mali_mgm.ko" "$SUPPORT/mali_prot_alloc.ko"; do
  [ -f "$ko" ] || { echo "缺少产物: $ko" >&2; exit 1; }
  "$STRIP" --strip-debug "$ko" -o "$OUT/vb-modules/$(basename "$ko")" 2>/dev/null || cp "$ko" "$OUT/vb-modules/"
  echo "   + $(basename "$ko")"
done

echo
echo "== 完成。GPU 模块分层加载顺序见 scripts/gpu/xaga-gpu-stage.names"
echo "   下一步：按该清单把 16 个模块追加到 vendor_boot 的 modules.load，并重跑符号闭包校验"
