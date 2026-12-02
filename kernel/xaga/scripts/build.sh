#!/bin/bash
# ---------------------------------------------------------------------------
# xaga 6.12 构建驱动
#
# 接线模型（与 MTK 官方 legacy 流程等价，遵循 Android GKI）：
#   OUT/                 内核构建输出（.config / Image / Module.symvers / 内核 .ko）
#   OUT/dm/              厂商设备模块输出（.ko，走 vendor_boot / vendor_dlkm）
#   OUT/staging/vendor_boot/   第一阶段模块（关键驱动，进 vendor_boot ramdisk）
#   OUT/staging/vendor_dlkm/   第二阶段模块（其余，进 vendor_dlkm 分区）
#
# 用法：./scripts/build.sh <target>
#   env          打印全部接线变量（不编译）
#   wire-check   只校验接线与前置条件（不编译）
#   defconfig    生成 .config（不清空 OUT）
#   clean        清空 OUT 与两棵树的中间产物
#   kernel       Image + 内核模块
#   vendor       厂商设备模块（两遍：第二遍解析厂商内部符号依赖）
#   all          kernel + vendor
#   install      收集模块并分拣到 staging（vendor_boot / vendor_dlkm）
#   dtb          设备树（基座 dtb + xaga.dtbo）
# ---------------------------------------------------------------------------
set -euo pipefail

WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
# XAGA-PORT: 默认用宿主工具链（/usr/bin/clang 等），不再写死 AOSP clang-r536225 / llvm-19。
CLANG=${CLANG:-/usr}
KERNEL=$WS/kernel/kernel-6.12
DMREL=kernel/kernel_device_modules-6.12
DM=$WS/$DMREL
OUT=${OUT:-$WS/out}
JOBS=${JOBS:-$(nproc)}
# bring-up：置 1 可让 modpost 只告警不致命（全局符号尚未闭合时仍能产出全部 .ko）
MODPOST_WARN=${MODPOST_WARN:-0}

# 厂商树各子模块的 include 目录（由 scripts/fix-includes.py 扫描生成，OSS 删空了各模块 Makefile 的 ccflags）
# 厂商头文件扁平目录（避免上百个 -I 触发 ARG_MAX 参数列表过长）
VENDOR_INC=""
if [ -f "$WS/kernel/xaga/scripts/vendor-includes.txt" ]; then
  python3 "$WS/kernel/xaga/scripts/make-vendor-incdir.py" "${OUT:-$WS/out}" >/dev/null 2>&1 || true
  [ -d "${OUT:-$WS/out}/vendor-inc" ] && VENDOR_INC="-I${OUT:-$WS/out}/vendor-inc"
fi

# ---- 目标设备/平台 ----------------------------------------------------------
MTK_PLATFORM=${MTK_PLATFORM:-mt6895}

# ---- 配置片段（顺序即优先级，后者覆盖前者）----------------------------------
CFG_MGK=$DM/arch/arm64/configs/mgk_64_k612_defconfig
CFG_PLATFORM=$DM/kernel/configs/mt6895_overlay.config
CFG_DEVICE=$DM/kernel/configs/xaga.config
CFG_SIGN=$DM/kernel/configs/sign.config
CFG_LOCAL=$DM/kernel/configs/xaga_bringup.config

# ---- 环境（内核与厂商树共用）-----------------------------------------------
export PATH=$CLANG/bin:$PATH
export ARCH=arm64
export LLVM=1 LLVM_IAS=1
export MTK_PLATFORM
export KCONFIG_EXT_PREFIX=$DM/
export DEVICE_MODULES_REL_DIR=../$DMREL
export DEVICE_MODULES_PATH='$(srctree)/../'$DMREL
export DEVCIE_MODULES_INCLUDE='-I$(srctree)/../'$DMREL'/include'
export DEVICE_MODULES_INCLUDE=$DEVCIE_MODULES_INCLUDE      # 兼容别名

KM=(make -C "$KERNEL" O="$OUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 -j"$JOBS")

# 厂商模块：与 MTK 官方一致，产物生成在厂商树内（.ko 与源码同目录），
# 由 install 目标统一收拢到 staging；经 dm 自己的 Makefile 汇总内部符号依赖
DM_MAKE=(make -C "$DM" O="$OUT" OUT_DIR="$OUT"
         KERNEL_SRC="$KERNEL" M="$DM" ARCH=arm64 LLVM=1 LLVM_IAS=1 V=0
         DEVICE_MODULES_REL_DIR="$DEVICE_MODULES_REL_DIR"
         DEVICE_MODULES_PATH="$DEVICE_MODULES_PATH"
         DEVCIE_MODULES_INCLUDE="$DEVCIE_MODULES_INCLUDE"
         KCONFIG_EXT_PREFIX="$KCONFIG_EXT_PREFIX"
         MTK_PLATFORM="$MTK_PLATFORM"
         KCFLAGS="-I$DM/include -I$DM/include/uapi -I$DM -I$DM/drivers/misc/mediatek/include -I$DM/drivers/gpu/drm/mediatek/mediatek_v2 -I$DM/drivers/tee/teei/520/common/include -I$DM/drivers/interconnect/mediatek -I$DM/drivers/misc/mediatek/aee/aed -I$DM/drivers/misc/mediatek/hwccf/include -I$DM/drivers/misc/mediatek/typec/tcpc -I$DM/drivers/misc/mediatek/mtk-interconnect -I$DM/drivers/misc/mediatek/mm_monitor -I$DM/drivers/misc/mediatek/smi -I$DM/drivers/clk/mediatek -I$DM/drivers/memory -I$DM/drivers/soc/mediatek -I$DM/drivers/tee/teei/520/tz_driver/include -I$DM/drivers/tee/teei/520/teei_fp $VENDOR_INC"
         -j"$JOBS")

need_clang() {
  [ -x "$CLANG/bin/clang" ] || { echo "缺少工具链: $CLANG/bin/clang"; exit 1; }
}
need_config() {
  [ -f "$OUT/.config" ] || { echo "缺少 $OUT/.config，请先运行: $0 defconfig"; exit 1; }
}
need_kernel_built() {
  [ -f "$OUT/Module.symvers" ] || { echo "内核尚未构建（缺 $OUT/Module.symvers），请先运行: $0 kernel"; exit 1; }
}

dump_env() {
  cat <<EOF
== 接线变量
WS                  $WS
KERNEL              $KERNEL
DM (厂商设备模块)    $DM
OUT                 $OUT
厂商 .ko 输出         $DM/**/*.ko（源码树内，官方行为）
CLANG               $CLANG
JOBS                $JOBS
MTK_PLATFORM        $MTK_PLATFORM
KCONFIG_EXT_PREFIX  $KCONFIG_EXT_PREFIX
DEVICE_MODULES_REL_DIR  $DEVICE_MODULES_REL_DIR
DEVICE_MODULES_PATH     $DEVICE_MODULES_PATH
DEVCIE_MODULES_INCLUDE  $DEVCIE_MODULES_INCLUDE
== 配置片段
$(for f in "$CFG_MGK" "$CFG_PLATFORM" "$CFG_DEVICE" "$CFG_SIGN" "$CFG_LOCAL"; do printf '  %-70s %s\n' "$f" "$([ -f "$f" ] && echo OK || echo MISSING)"; done)
EOF
}

wire_check() {
  local fail=0
  dump_env
  echo "== 前置条件"
  check() { printf '  %-52s %s\n' "$1" "$([ -e "$2" ] && echo OK || { fail=1; echo MISSING; })"; }
  check "clang" "$CLANG/bin/clang"
  check "内核 defconfig 源(gki)" "$KERNEL/arch/arm64/configs/gki_defconfig"
  check "厂商 Kconfig.ext" "$DM/Kconfig.ext"
  check "厂商 Makefile.include.ddk" "$DM/Makefile.include.ddk"
  check "厂商 Makefile" "$DM/Makefile"
  check "厂商 include 目录" "$DM/include"
  check "合并脚本 merge_config.sh" "$KERNEL/scripts/kconfig/merge_config.sh"
  check "dtc" "$OUT/scripts/dtc/dtc"
  echo "== 已应用的移植补丁"
  grep -q 'XAGA-PORT' "$DM/Makefile.include.ddk" 2>/dev/null && echo "  symvers 补丁              OK" || echo "  symvers 补丁              MISSING (scripts/patches/04)"
  grep -q 'drivers/gpu/drm/mediatek/\*Module.symvers' "$DM/Makefile.include.ddk" 2>/dev/null && echo "  drm 符号表补丁            OK" || echo "  drm 符号表补丁            MISSING (scripts/patches/05)"
  grep -q 'XAGA-PORT: no-werror' "$KERNEL/scripts/Makefile.lib" 2>/dev/null && echo "  全局 -Wno-error           OK" || echo "  全局 -Wno-error           MISSING (scripts/patches/06)"
  grep -q 'XAGA-PORT: display-module' "$DM/drivers/gpu/drm/mediatek/mediatek_v2/Makefile" 2>/dev/null && echo "  显示模块构建规则          OK" || echo "  显示模块构建规则          MISSING (scripts/patches/07)"
  grep -q 'XAGA-PORT: dsi-probe-power' "$DM/drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.c" && echo "  DSI 上电与 MMIO 顺序      OK" || { echo "  DSI 上电补丁缺失 (scripts/patches/10)"; fail=1; }
  grep -q 'XAGA-PORT: pmif-mt6895-clocks' "$DM/drivers/spmi/spmi-mtk-pmif-core.c" && echo "  MT6895 PMIF 时钟          OK" || { echo "  PMIF 时钟补丁缺失 (scripts/patches/11)"; fail=1; }
  grep -q 'XAGA-PORT: tinysys-scmi-provider' "$DM/drivers/misc/mediatek/tinysys_scmi/Makefile" && echo "  tinysys SCMI 真机实现     OK" || { echo "  SCMI 补丁缺失 (scripts/patches/13)"; fail=1; }
  grep -q 'XAGA-PORT: tinysys-mailbox' "$DM/drivers/mailbox/Makefile" && echo "  tinysys mailbox 传输     OK" || { echo "  mailbox 补丁缺失 (scripts/patches/14)"; fail=1; }
  grep -q 'XAGA-PORT: ufs-hardware-suppliers' "$DM/drivers/ufs/ufs-mediatek.c" && grep -q 'XAGA-PORT: ufs-hardware-suppliers' "$WS/kernel/xaga/dtbo/mediatek/xiaomi_mt6895_common.dts" && echo "  UFS 真机供应者依赖       OK" || { echo "  UFS 真机补丁缺失 (scripts/patches/12)"; fail=1; }
  echo "== Kconfig 钩子"
  grep -q 'KCONFIG_EXT_PREFIX' "$KERNEL/Kconfig" && echo "  内核 Kconfig 已挂载 Kconfig.ext   OK" || { echo "  内核 Kconfig 未挂载              FAIL"; fail=1; }
  grep -q 'XAGA-PORT' "$KERNEL/Makefile" && echo "  警告: 内核 Makefile 仍残留 builtin 钩子" || true
  echo "== 结论"
  [ $fail -eq 0 ] && echo "  接线检查通过" || echo "  存在缺失项，请先修复"
  return $fail
}

case "${1:-}" in
  env)       dump_env ;;
  wire-check) wire_check ;;
  defconfig)
    need_clang
    mkdir -p "$OUT"
    "${KM[@]}" gki_defconfig
    ( cd "$OUT" && bash "$KERNEL/scripts/kconfig/merge_config.sh" -m .config \
        "$CFG_MGK" "$CFG_PLATFORM" "$CFG_DEVICE" "$CFG_SIGN" "$CFG_LOCAL" )
    "${KM[@]}" olddefconfig
    "${KM[@]}" syncconfig >/dev/null   # 强制刷新 include/config/auto.conf，否则 kbuild 用旧值
    echo "== =y: $(grep -c '=y$' "$OUT/.config")  =m: $(grep -c '=m$' "$OUT/.config")"
    ;;
  kernel)
    need_clang; need_config
    "${KM[@]}" Image modules
    ;;
  vendor)
    need_kernel_built
    # 显式汇总两侧的厂商符号表（源码树 + out/），排除内核自身 Module.symvers 以免重复导出
    ext_symvers() {
      { find "$OUT" -name 'Module.symvers' ! -path "$OUT/Module.symvers" 2>/dev/null
        find "$DM" -name 'Module.symvers' 2>/dev/null
      } | sort -u | tr '\n' ' '
    }
    EXTRA_SYMVERS="$(ext_symvers)"
    # 第一遍：编译全部厂商模块（modpost 可能因厂商内部符号尚未汇总而失败，忽略）
    "${DM_MAKE[@]}" KBUILD_MODPOST_WARN="$MODPOST_WARN" modules || true
    # 第二遍：带上第一遍产生的全部厂商符号表，modpost 应通过
    EXTRA_SYMVERS="$(ext_symvers)"
    "${DM_MAKE[@]}" KBUILD_MODPOST_WARN="$MODPOST_WARN" modules
    ;;
  all)
    need_clang; need_config
    "${KM[@]}" Image modules
    "${DM_MAKE[@]}" KBUILD_MODPOST_WARN=1 modules || true
    "${DM_MAKE[@]}" modules
    ;;
  install)
    need_kernel_built
    # XAGA-PORT: 厂商树 Makefile 里 `modules_install: headers_install`，而 OSS drop
    # 没有 usr/ 目录（make -C $DM 会把 srctree 设成厂商树）→ rsync $DM/usr 失败。
    # 建一个空 usr/include 让 headers_install 空跑通过（我们不需要 DDK uapi 头）。
    mkdir -p "$DM/usr/include"
    rm -rf "$OUT/staging"; mkdir -p "$OUT/staging/vendor_boot" "$OUT/staging/vendor_dlkm"
    # 内核模块（GKI 之外由内核树编出的，作为 vendor_dlkm 后备）
    "${KM[@]}" INSTALL_MOD_PATH="$OUT/staging/vendor_dlkm" INSTALL_MOD_STRIP=1 modules_install
    # 厂商模块
    "${DM_MAKE[@]}" INSTALL_MOD_PATH="$OUT/staging/vendor_dlkm" INSTALL_MOD_STRIP=1 modules_install
    echo "== 已安装到 $OUT/staging/vendor_dlkm/lib/modules/$(make -s -C "$KERNEL" O="$OUT" kernelrelease 2>/dev/null || echo '?')"
    ;;
  dtb)
    "$WS/kernel/xaga/scripts/dtb.sh" all
    ;;
  clean)
    rm -rf "$OUT"
    make -C "$KERNEL" mrproper >/dev/null 2>&1 || true
    find "$DM" -name '*.o' -o -name '*.ko' -o -name '*.mod' -o -name '*.cmd' -o -name 'Module.symvers' -o -name 'sum.Module.symvers.*' 2>/dev/null | xargs -r rm -f
    echo "已清理"
    ;;
  *)
    sed -n '2,22p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 1 ;;
esac
