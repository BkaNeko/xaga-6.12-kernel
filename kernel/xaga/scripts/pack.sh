#!/bin/bash
# ---------------------------------------------------------------------------
# pack.sh — xaga (Redmi Note 11T Pro / MT6895) GKI 镜像打包
#
# 注意：**新的统一入口是 ./scripts/pack-all.sh**（原厂骨架 vendor_boot + 两层模块 +
# 符号闭包护栏 + vrt 自检 + 容量对照，见 docs/04-packaging.md）。本脚本保留作
# 「纯 GKI 自造 ramdisk」路线的备用/对照实现。
#
# 严格按 Android GKI 规范产出 4 个镜像到 $IMAGES_OUT（默认 out/images/）：
#
#   boot.img         只放 GKI 内核 Image（--header_version 4，可配）
#   vendor_boot.img  vendor ramdisk(gzip cpio, 第一阶段模块) + dtb 段(基座 dtb)
#                    header v4（可配），并导出 vendor_boot.modules.load
#   vendor_dlkm.img  第二阶段模块 + modules.load + modules.dep（ext4/erofs 可配）
#   dtbo.img         mkdtimg 打包 xaga.dtbo
#
# 目标（子命令）：
#   all            全部（默认）；boot / vendor_boot / vendor_dlkm / dtbo 单独
#   classify       只打印模块分拣结果（不打包）
#   info           解析并打印已生成镜像的大小与内部结构
#   env            打印解析后的全部变量（不打包）
#   clean          只删 $IMAGES_OUT（绝不碰 out/ 其余产物）
#
# 模块分拣（确定性，见 docs/04-packaging.md）：
#   1) PACK_EXCLUDE_RE 命中 → 不打包（测试/验证模块）
#   2) scripts/modules-first-stage.txt 命中 → 第一阶段（vendor_boot ramdisk）
#   3) scripts/modules-second-stage.txt 命中 → 第二阶段（vendor_dlkm，优先级高于规则）
#   4) FIRST_STAGE_RE 命中 → 第一阶段
#   5) 其余 → 第二阶段
#   每个模块的判定原因写入 $IMAGES_OUT/modules-manifest.txt
#
# 模块来源（自动合并，同名按 内核树 > 厂商设备模块树 > vendor/kernel_modules 先到先得）：
#   $KERNEL_OUT/**/*.ko、$DM_DIR/**/*.ko、$WS/vendor/**/*.ko、$MODULE_EXTRA_DIRS
#
# 可覆盖的关键参数（全部有默认值）：
#   KERNEL_OUT PAGESIZE BOOT_HEADER_VERSION VENDOR_BOOT_HEADER_VERSION BASE
#   KERNEL_OFFSET RAMDISK_OFFSET TAGS_OFFSET DTB_OFFSET CMDLINE VENDOR_CMDLINE BOARD
#   OS_VERSION OS_PATCH_LEVEL BOOT_RAMDISK VENDOR_BOOTCONFIG
#   FS_TYPE(ext4|erofs) EROFS_COMPRESS VENDOR_DLKM_SIZE DLKM_LAYOUT(kver|flat)
#   IMAGES_OUT STAGE_DIR DTB_DIR KERNEL_IMAGE GZIP_LEVEL STRIP_MODULES
#   PACK_EXCLUDE_RE FIRST_STAGE_RE MODULE_EXTRA_DIRS
#   MKBOOTIMG UNPACK_BOOTIMG MKDTIMG DEPMOD MODPROBE LLVM_STRIP CPIO GZIP
#   FIRST_STAGE_LIST SECOND_STAGE_LIST
# ---------------------------------------------------------------------------
set -euo pipefail

WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
CLANG=${CLANG:-/usr}          # XAGA-PORT: 宿主工具链优先
DM_DIR=${DM_DIR:-$WS/kernel/kernel_device_modules-6.12}

log()  { printf '\033[1;34m[pack]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[pack] WARN:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[pack] ERROR:\033[0m %s\n' "$*" >&2; exit 1; }
hdr()  { printf '\n\033[1;36m== %s\033[0m\n' "$*"; }

((BASH_VERSINFO[0] >= 4)) || die "需要 bash >= 4（当前 ${BASH_VERSION}）"

# ---- 内核产物目录：优先 <repo>/out，其次 <repo>/../out ----------------------
resolve_kernel_out() {
  [ -n "${KERNEL_OUT:-}" ] && { echo "$KERNEL_OUT"; return; }
  local c
  for c in "$WS/out" "$WS/../out"; do
    [ -f "$c/arch/arm64/boot/Image" ] && { echo "$c"; return; }
  done
  echo "$WS/out"   # 不存在时给出默认值，后面 need 检查会报错
}
KERNEL_OUT=$(resolve_kernel_out)
KERNEL_IMAGE=${KERNEL_IMAGE:-$KERNEL_OUT/arch/arm64/boot/Image}
IMAGES_OUT=${IMAGES_OUT:-$KERNEL_OUT/images}
STAGE_DIR=${STAGE_DIR:-$IMAGES_OUT/staging}

# ---- 设备树产物目录（scripts/dtb.sh 默认写到 <repo>/../out/dtb）-------------
resolve_dtb_dir() {
  [ -n "${DTB_DIR:-}" ] && { echo "$DTB_DIR"; return; }
  local c
  for c in "$KERNEL_OUT/dtb" "$WS/out/dtb" "$WS/../out/dtb"; do
    [ -f "$c/xiaomi_mt6895_common.dtb" ] && [ -f "$c/xaga.dtbo" ] && { echo "$c"; return; }
  done
  for c in "$KERNEL_OUT/dtb" "$WS/out/dtb" "$WS/../out/dtb"; do
    [ -d "$c" ] && { echo "$c"; return; }
  done
  echo "$WS/../out/dtb"
}

# ========================= 参数（env 可覆盖） ================================
# boot header 版本依据：见 docs/04-packaging.md「header 版本依据」
BOOT_HEADER_VERSION=${BOOT_HEADER_VERSION:-4}
VENDOR_BOOT_HEADER_VERSION=${VENDOR_BOOT_HEADER_VERSION:-4}
PAGESIZE=${PAGESIZE:-2048}                 # MTK lk 约定 2048；v3+ boot header 无此字段
BASE=${BASE:-0x40000000}                   # MTK 通用 kernel 载入基址
KERNEL_OFFSET=${KERNEL_OFFSET:-0x00008000}
RAMDISK_OFFSET=${RAMDISK_OFFSET:-0x01000000}
TAGS_OFFSET=${TAGS_OFFSET:-0x00000100}
DTB_OFFSET=${DTB_OFFSET:-0x01f00000}
BOARD=${BOARD:-mt6895}
# 与 dtbo/mediatek/mt6895.dts 的 chosen/bootargs 对齐（不重复也无害）
CMDLINE=${CMDLINE:-"console=tty0 root=/dev/ram rcupdate.rcu_expedited=1 transparent_hugepage=never 8250.nr_uarts=2 vmalloc=400M swiotlb=noforce firmware_class.path=/vendor/firmware"}
# 与 xiaomi-mt6895-common.dtsi 的 bootargs_ext(=console=tty0 root=/dev/ram androidboot.hardware=mt6895) 对齐
VENDOR_CMDLINE=${VENDOR_CMDLINE:-"bootopt=64S3,32N2,64N2 androidboot.hardware=mt6895"}
OS_VERSION=${OS_VERSION:-}
OS_PATCH_LEVEL=${OS_PATCH_LEVEL:-}
BOOT_RAMDISK=${BOOT_RAMDISK:-}             # 可选：GKI 第一阶段 ramdisk（含 /init）
VENDOR_BOOTCONFIG=${VENDOR_BOOTCONFIG:-}   # 可选：vendor_bootconfig 文本

FS_TYPE=${FS_TYPE:-ext4}                   # ext4 | erofs
EROFS_COMPRESS=${EROFS_COMPRESS:-lz4hc}    # lz4|lz4hc|lzma|deflate|zstd
VENDOR_DLKM_SIZE=${VENDOR_DLKM_SIZE:-auto} # auto | 数字字节 | 64M
EXT4_UUID=${EXT4_UUID:-}                   # 可选：固定 ext4 UUID（要字节级可重复时用）
DLKM_LAYOUT=${DLKM_LAYOUT:-flat}           # flat: lib/modules/*.ko ; kver: lib/modules/<kver>/*.ko
GZIP_LEVEL=${GZIP_LEVEL:-9}
SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-0}   # ramdisk 内文件 mtime 归一到该时间戳（保证 vendor_boot 可重复）
STRIP_MODULES=${STRIP_MODULES:-1}          # 1: 用 llvm-strip --strip-debug 精简 .ko（AOSP 同款做法；只剥 staging 里的副本）

FIRST_STAGE_LIST=${FIRST_STAGE_LIST:-$WS/kernel/xaga/scripts/modules-first-stage.txt}
SECOND_STAGE_LIST=${SECOND_STAGE_LIST:-$WS/kernel/xaga/scripts/modules-second-stage.txt}

# 默认规则：早期就要用的子系统（存储/显示/触摸/总线/电源/串口/PHY/DMA/ADC）
# 注意：这里按“路径/文件名子串”匹配（不锚定词首），因为厂商驱动普遍带 mtk-/mediatek- 前缀，
# 锚定词首会漏掉 mtk-mmsys / mtk-mutex / mtk-smi / mtk-pmic-wrap 等；误判风险由
# scripts/modules-second-stage.txt 的显式钉住（优先级更高）兜住。
FIRST_STAGE_RE=${FIRST_STAGE_RE:-'(ufs|scsi|mmc|cqhci|sdhci|drm|panel|backlight|display|mmsys|mutex|cmdq|smi|iommu|dma-buf|pwm-mtk|touch|input|pinctrl|pinconf|i2c|spi|spmi|gpio|regulator|pmic|charger|power|mfd|typec|battery|gauge|mca|phy|serial|8250|uart|tty|dma|adc|auxadc|thermal|wdt|watchdog)'}
# 默认排除：测试/验证模块（置空 PACK_EXCLUDE_RE= 则全部打包）
PACK_EXCLUDE_RE=${PACK_EXCLUDE_RE:-'(^|/)(.*kunit.*|.*[._-]test.*\.ko|exynos-hvm\.ko|ptp_kvm\.ko)$'}

MODULE_EXTRA_DIRS=${MODULE_EXTRA_DIRS:-}

# ========================= 工具探测 =========================================
find_tool() { # $1=tool名  其余=候选路径
  local name=$1; shift
  local c
  for c in "$@"; do [ -n "$c" ] && [ -x "$c" ] && { echo "$c"; return 0; }; done
  c=$(command -v "$name" 2>/dev/null || true)
  [ -n "$c" ] && { echo "$c"; return 0; }
  return 1
}

MKBOOTIMG=${MKBOOTIMG:-$(find_tool mkbootimg "$KERNEL_OUT/scripts/mkbootimg" 2>/dev/null || true)}
UNPACK_BOOTIMG=${UNPACK_BOOTIMG:-$(find_tool unpack_bootimg "$KERNEL_OUT/scripts/unpack_bootimg" 2>/dev/null || true)}
DEPMOD=${DEPMOD:-$(find_tool depmod || true)}
MODPROBE=${MODPROBE:-$(find_tool modprobe || true)}
CPIO=${CPIO:-$(find_tool cpio || true)}
GZIP=${GZIP:-$(find_tool gzip || true)}
MKE2FS=${MKE2FS:-$(find_tool mke2fs || true)}
MKFS_EROFS=${MKFS_EROFS:-$(find_tool mkfs.erofs || true)}
LLVM_STRIP=${LLVM_STRIP:-$(find_tool llvm-strip "$CLANG/bin/llvm-strip" || true)}
MKDTIMG=${MKDTIMG:-$(find_tool mkdtimg || true)}

kernel_release() {
  local f
  for f in "$KERNEL_OUT/include/config/kernel.release" "$KERNEL_OUT/include/generated/utsrelease.h"; do
    [ -f "$f" ] || continue
    case "$f" in
      *.h) sed -n 's/^#define UTS_RELEASE "\(.*\)"/\1/p' "$f" | head -1 ;;
      *)   head -1 "$f" ;;
    esac
    return 0
  done
  # 兜底：直接从 .config + kernel Makefile 拼
  local v p s
  v=$(sed -n 's/^VERSION = //p' "$WS/kernel/kernel-6.12/Makefile" | head -1)
  p=$(sed -n 's/^PATCHLEVEL = //p' "$WS/kernel/kernel-6.12/Makefile" | head -1)
  s=$(sed -n 's/^SUBLEVEL = //p' "$WS/kernel/kernel-6.12/Makefile" | head -1)
  echo "${v:-6}.${p:-12}.${s:-0}"
}

preflight() {
  local fail=0
  chk() { printf '  %-42s %s\n' "$1" "$([ -e "$2" ] && echo "OK  $2" || { fail=1; echo "MISSING $2"; })"; }
  hdr "前置检查"
  chk "GKI 内核 Image" "$KERNEL_IMAGE"
  chk "基座 dtb"       "$DTB_DIR/xiaomi_mt6895_common.dtb"
  chk "xaga dtbo"      "$DTB_DIR/xaga.dtbo"
  [ -n "$MKBOOTIMG" ] && printf '  %-42s %s\n' "mkbootimg" "OK  $MKBOOTIMG" \
    || { fail=1; printf '  %-42s %s\n' "mkbootimg" "MISSING（系统装 mkbootimg 或用 python 包 mkbootimg）"; }
  [ -n "$DEPMOD" ] && printf '  %-42s %s\n' "depmod" "OK  $DEPMOD" \
    || { fail=1; printf '  %-42s %s\n' "depmod" "MISSING（装 kmod，或系统路径加进去）"; }
  if [ -n "$MKDTIMG" ]; then
    printf '  %-42s %s\n' "mkdtimg" "OK  $MKDTIMG"
  else
    printf '  %-42s %s\n' "mkdtimg" "缺失 → 退化用 scripts/mkdtimg.py（已与 AOSP mkdtboimg.py 逐字节对齐）"
  fi
  case "$FS_TYPE" in
    ext4)  [ -n "$MKE2FS" ] || { fail=1; echo "  FS_TYPE=ext4 但缺少 mke2fs"; } ;;
    erofs) [ -n "$MKFS_EROFS" ] || { fail=1; echo "  FS_TYPE=erofs 但缺少 mkfs.erofs"; } ;;
    *) die "FS_TYPE 只支持 ext4 / erofs，当前: $FS_TYPE" ;;
  esac
  [ "$fail" -eq 0 ] || die "前置检查未通过"
}

# ========================= 模块收集与分拣 ===================================
# 全局（关联数组）：MOD_PATH[文件名] = 绝对路径；MOD_SRC[文件名] = 来源树标签
declare -A MOD_PATH=() MOD_SRC=() MOD_REL=()

collect_modules() {
  local roots=() r label f rel dup=0
  roots+=("$KERNEL_OUT:kernel-out")
  [ -d "$DM_DIR" ] && roots+=("$DM_DIR:device-modules")
  [ -d "$WS/vendor" ] && roots+=("$WS/vendor:vendor-kernel-modules")
  if [ -n "$MODULE_EXTRA_DIRS" ]; then
    IFS=':' read -r -a extra <<< "$MODULE_EXTRA_DIRS"
    for r in "${extra[@]}"; do [ -d "$r" ] && roots+=("$r:extra"); done
  fi
  for entry in "${roots[@]}"; do
    r=${entry%:*}; label=${entry##*:}
    [ -d "$r" ] || continue
    while IFS= read -r f; do
      case "$f" in */staging/*|*/images/*) continue ;; esac
      rel=${f#"$r"/}
      if [ -n "${MOD_PATH[${f##*/}]:-}" ]; then
        dup=$((dup + 1))
        log "  跳过重复模块 ${f##*/}（已来自 ${MOD_SRC[${f##*/}]}: ${MOD_REL[${f##*/}]}；本处 $label:$rel）"
        continue
      fi
      MOD_PATH[${f##*/}]=$f
      MOD_SRC[${f##*/}]=$label
      MOD_REL[${f##*/}]=$rel
    done < <(find "$r" -type f -name '*.ko' 2>/dev/null | sort)
  done
  log "  收集到 ${#MOD_PATH[@]} 个 .ko（重复 $dup 个已忽略）"
}

# 精确文本匹配：名单里不带 / 视为文件名 glob，带 / 视为相对路径后缀 glob
match_list() { # $1=list文件 $2=文件名 $3=相对路径
  local list=$1 base=$2 rel=$3 line
  [ -f "$list" ] || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%%#*}
    line=$(printf '%s' "$line" | tr -d '[:blank:]')
    [ -z "$line" ] && continue
    if [[ $line == */* ]]; then
      # shellcheck disable=SC2254
      case "/$rel" in */$line) return 0 ;; esac
    else
      # shellcheck disable=SC2254
      case "$base" in $line) return 0 ;; esac
    fi
  done < "$list"
  return 1
}

declare -a FIRST_MODS=() SECOND_MODS=()
MANIFEST=""

classify_modules() {
  FIRST_MODS=(); SECOND_MODS=()
  local name st reason
  MANIFEST=$IMAGES_OUT/modules-manifest.txt
  mkdir -p "$IMAGES_OUT"
  : > "$MANIFEST"
  for name in $(printf '%s\n' "${!MOD_PATH[@]}" | sort); do
    if [[ -n $PACK_EXCLUDE_RE && "/${MOD_REL[$name]}" =~ $PACK_EXCLUDE_RE ]]; then
      printf '%-6s %-46s %-16s %s\n' "skip" "$name" "${MOD_SRC[$name]}" "exclude:re" >> "$MANIFEST"
      continue
    fi
    if match_list "$FIRST_STAGE_LIST" "$name" "${MOD_REL[$name]}"; then
      FIRST_MODS+=("$name"); reason="list:first-stage"
    elif match_list "$SECOND_STAGE_LIST" "$name" "${MOD_REL[$name]}"; then
      SECOND_MODS+=("$name"); reason="list:second-stage"
    elif [[ "/${MOD_REL[$name]}" =~ $FIRST_STAGE_RE ]]; then
      FIRST_MODS+=("$name"); reason="rule:early-subsys"
    else
      SECOND_MODS+=("$name"); reason="default:second-stage"
    fi
    st=first; [[ $reason == list:second-stage || $reason == default:second-stage ]] && st=second
    printf '%-6s %-46s %-16s %s\n' "$st" "$name" "${MOD_SRC[$name]}" "$reason" >> "$MANIFEST"
  done
  log "  第一阶段 ${#FIRST_MODS[@]} 个 / 第二阶段 ${#SECOND_MODS[@]} 个（清单: $MANIFEST）"
}

# 把某阶段的 .ko 拷进 rootfs 的 lib/modules/<kver>/（depmod 需要的布局）
stage_modules_into() { # $1=rootfs $2=kver  余下=模块名
  local root=$1 kver=$2; shift 2
  local dir=$root/lib/modules/$kver name
  mkdir -p "$dir"
  for name in "$@"; do
    cp -f "${MOD_PATH[$name]}" "$dir/$name"
    if [ "$STRIP_MODULES" = "1" ]; then
      [ -n "$LLVM_STRIP" ] || die "STRIP_MODULES=1 但找不到 llvm-strip"
      "$LLVM_STRIP" --strip-debug "$dir/$name"
    fi
  done
}

run_depmod() { # $1=rootfs
  local root=$1
  [ -n "$DEPMOD" ] || die "缺少 depmod（kmod），无法生成 modules.dep"
  log "  depmod -b $root $KREL"
  if ! "$DEPMOD" -b "$root" -a "$KREL" 2> "$STAGE_DIR/depmod.log"; then
    warn "depmod 返回非 0，详见 $STAGE_DIR/depmod.log（常见原因：跨阶段符号未定义）"
  fi
  grep -E "unknown symbol|not found" "$STAGE_DIR/depmod.log" | head -10 >&2 || true
}

# 用 modprobe --show-depends 求出一个满足依赖的加载顺序（确定性 + 可解释）
gen_load_order() { # $1=rootfs $2=输出文件
  local root=$1 out=$2 base line dep f
  local -a order=()
  declare -A seen=()
  : > "$out"
  if [ -n "$MODPROBE" ]; then
    while IFS= read -r f; do
      base=${f##*/}; base=${base%.ko}
      while IFS= read -r line; do
        case "$line" in
          insmod\ *)
            dep=${line#insmod }; dep=${dep%% *}; dep=${dep##*/}
            if [ -z "${seen[$dep]:-}" ]; then seen[$dep]=1; order+=("$dep"); fi
            ;;
        esac
      done < <("$MODPROBE" -d "$root" -S "$KREL" --show-depends "$base" 2>/dev/null || true)
    done < <(find "$root/lib/modules/$KREL" -maxdepth 1 -name '*.ko' 2>/dev/null | sort)
  fi
  # 兜底：modprobe 找不到的模块按文件名排序追加
  while IFS= read -r f; do
    dep=${f##*/}
    if [ -z "${seen[$dep]:-}" ]; then seen[$dep]=1; order+=("$dep"); fi
  done < <(find "$root/lib/modules/$KREL" -maxdepth 1 -name '*.ko' 2>/dev/null | sort)
  if [ "${#order[@]}" -gt 0 ]; then printf '%s\n' "${order[@]}" > "$out"; fi
  log "  modules.load 条目 $(wc -l < "$out" | tr -d ' ')"
}

# ========================= 镜像 1: vendor_boot ==============================
make_vendor_boot() {
  hdr "vendor_boot.img"
  local rfs=$STAGE_DIR/vendor_boot-ramdisk
  rm -rf "$rfs"; mkdir -p "$rfs/lib/modules"
  stage_modules_into "$rfs" "$KREL" "${FIRST_MODS[@]}"
  run_depmod "$rfs"
  gen_load_order "$rfs" "$STAGE_DIR/vendor_boot.modules.load"

  # 第一阶段 ramdisk 用扁平布局（/lib/modules/*.ko）；depmod 记录的路径本就是
  # 相对 modules 根的文件名，扁平化后依然有效
  local f
  for f in "$rfs/lib/modules/$KREL"/*; do [ -e "$f" ] || continue; mv -f "$f" "$rfs/lib/modules/"; done
  rmdir "$rfs/lib/modules/$KREL" 2>/dev/null || true

  cp -f "$STAGE_DIR/vendor_boot.modules.load" "$rfs/lib/modules/modules.load"
  cp -f "$STAGE_DIR/vendor_boot.modules.load" "$rfs/lib/modules/vendor_boot.modules.load"
  cp -f "$STAGE_DIR/vendor_boot.modules.load" "$IMAGES_OUT/vendor_boot.modules.load"

  # 规范化 mtime（cpio 记录 mtime；配合 gzip -n 使 vendor_boot.img 字节级可重复）
  if [ -n "$SOURCE_DATE_EPOCH" ]; then
    find "$rfs" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} + 2>/dev/null || true
  fi

  # cpio (newc) + gzip
  local vr=$STAGE_DIR/vendor_ramdisk.cpio.gz
  local cpio_extra=""
  printf '' | "$CPIO" --reproducible -o -H newc >/dev/null 2>&1 && cpio_extra="--reproducible"
  ( cd "$rfs" && find . -mindepth 1 -printf '%P\n' | LC_ALL=C sort \
      | "$CPIO" -o -H newc -R 0:0 $cpio_extra 2>"$STAGE_DIR/cpio.log" ) \
    | "$GZIP" -"$GZIP_LEVEL" -n > "$vr"
  log "  vendor ramdisk: $(stat -c%s "$vr") 字节（gzip -$GZIP_LEVEL，$(wc -l < "$STAGE_DIR/vendor_boot.modules.load") 个模块）"

  local -a args=(--header_version "$VENDOR_BOOT_HEADER_VERSION"
                 --vendor_boot "$IMAGES_OUT/vendor_boot.img"
                 --vendor_ramdisk "$vr"
                 --dtb "$DTB_DIR/xiaomi_mt6895_common.dtb"
                 --pagesize "$PAGESIZE"
                 --vendor_cmdline "$VENDOR_CMDLINE"
                 --board "$BOARD"
                 --base "$BASE"
                 --kernel_offset "$KERNEL_OFFSET"
                 --ramdisk_offset "$RAMDISK_OFFSET"
                 --tags_offset "$TAGS_OFFSET"
                 --dtb_offset "$DTB_OFFSET")
  if [ "$VENDOR_BOOT_HEADER_VERSION" -ge 4 ] && [ -n "$VENDOR_BOOTCONFIG" ]; then
    [ -f "$VENDOR_BOOTCONFIG" ] || die "VENDOR_BOOTCONFIG 不存在: $VENDOR_BOOTCONFIG"
    args+=(--vendor_bootconfig "$VENDOR_BOOTCONFIG")
  fi
  "$MKBOOTIMG" "${args[@]}"
  log "  -> $IMAGES_OUT/vendor_boot.img ($(stat -c%s "$IMAGES_OUT/vendor_boot.img") 字节)"
}

# ========================= 镜像 2: vendor_dlkm ==============================
make_vendor_dlkm() {
  hdr "vendor_dlkm.img"
  local rfs=$STAGE_DIR/vendor_dlkm
  rm -rf "$rfs"; mkdir -p "$rfs/lib/modules/$KREL"
  stage_modules_into "$rfs" "$KREL" "${SECOND_MODS[@]}"
  run_depmod "$rfs"
  gen_load_order "$rfs" "$STAGE_DIR/vendor_dlkm.modules.load"
  cp -f "$STAGE_DIR/vendor_dlkm.modules.load" "$rfs/lib/modules/$KREL/modules.load"
  cp -f "$STAGE_DIR/vendor_dlkm.modules.load" "$IMAGES_OUT/vendor_dlkm.modules.load"

  if [ "$DLKM_LAYOUT" = "flat" ]; then
    local f
    for f in "$rfs/lib/modules/$KREL"/*; do [ -e "$f" ] || continue; mv -f "$f" "$rfs/lib/modules/"; done
    rmdir "$rfs/lib/modules/$KREL" 2>/dev/null || true
    # 扁平布局下 modules.load / modules.dep 落在 lib/modules/，init 可直接按
    # /vendor_dlkm/lib/modules/modules.load 读取
  else
    cp -f "$STAGE_DIR/vendor_dlkm.modules.load" "$rfs/lib/modules/modules.load"
  fi
  if [ -n "$SOURCE_DATE_EPOCH" ]; then
    find "$rfs" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} + 2>/dev/null || true
  fi
  log "  布局: $DLKM_LAYOUT，内容 $(du -sb "$rfs" | cut -f1) 字节"

  local img=$IMAGES_OUT/vendor_dlkm.img
  case "$FS_TYPE" in
    ext4)
      [ -n "$MKE2FS" ] || die "缺少 mke2fs"
      local bytes blocks need
      bytes=$(du -sb "$rfs" | cut -f1)
      case "$VENDOR_DLKM_SIZE" in
        auto) need=$(( bytes + 8 * 1024 * 1024 )); blocks=$(( need / 4096 + need / 4096 / 20 )) ;;
        *M|*m) blocks=$(( ${VENDOR_DLKM_SIZE%[Mm]} * 1024 * 1024 / 4096 )) ;;
        *) blocks=$(( VENDOR_DLKM_SIZE / 4096 )) ;;
      esac
      [ "$blocks" -ge $(( bytes / 4096 + 16 )) ] || die "VENDOR_DLKM_SIZE 太小放不下内容（需要 >= $(( (bytes / 4096 + 16) )) 块）"
      rm -f "$img"
      log "  mke2fs ext4: $blocks 块 x 4096 = $(( blocks * 4096 )) 字节"
      local -a mkfs_extra=()
      [ -n "$EXT4_UUID" ] && mkfs_extra+=(-U "$EXT4_UUID")
      "$MKE2FS" -q -F -t ext4 -b 4096 -m 0 -L vendor_dlkm "${mkfs_extra[@]}" -d "$rfs" "$img" "$blocks"
      ;;
    erofs)
      [ -n "$MKFS_EROFS" ] || die "缺少 mkfs.erofs"
      rm -f "$img"
      log "  mkfs.erofs: -z $EROFS_COMPRESS"
      "$MKFS_EROFS" -z "$EROFS_COMPRESS" -b 4096 -T 0 --mount-point=/vendor_dlkm "$img" "$rfs" >/dev/null
      ;;
  esac
  log "  -> $img ($(stat -c%s "$img") 字节)"
}

# ========================= 镜像 3: boot ====================================
make_boot() {
  hdr "boot.img"
  local -a args=(--header_version "$BOOT_HEADER_VERSION"
                 --kernel "$KERNEL_IMAGE"
                 --cmdline "$CMDLINE"
                 --board "$BOARD"
                 -o "$IMAGES_OUT/boot.img")
  if [ -n "$BOOT_RAMDISK" ]; then
    [ -f "$BOOT_RAMDISK" ] || die "BOOT_RAMDISK 不存在: $BOOT_RAMDISK"
    args+=(--ramdisk "$BOOT_RAMDISK")
    log "  ramdisk: $BOOT_RAMDISK（GKI 第一阶段 ramdisk）"
  else
    log "  ramdisk: 空（GKI 规范下 boot.img 只放内核；缺 /init 的 GKI ramdisk，见 docs/04-packaging.md 已知缺口）"
  fi
  [ -n "$OS_VERSION" ] && args+=(--os_version "$OS_VERSION")
  [ -n "$OS_PATCH_LEVEL" ] && args+=(--os_patch_level "$OS_PATCH_LEVEL")
  "$MKBOOTIMG" "${args[@]}"
  log "  -> $IMAGES_OUT/boot.img ($(stat -c%s "$IMAGES_OUT/boot.img") 字节)"
}

# ========================= 镜像 4: dtbo ====================================
make_dtbo() {
  hdr "dtbo.img"
  local out=$IMAGES_OUT/dtbo.img dtbo=$DTB_DIR/xaga.dtbo
  rm -f "$out"
  if [ -n "$MKDTIMG" ]; then
    log "  用 $MKDTIMG 打包 $dtbo"
    "$MKDTIMG" create "$out" --page_size="$PAGESIZE" "$dtbo"
  else
    warn "未找到 mkdtimg：退化用 scripts/mkdtimg.py（python 实现，输出与 AOSP mkdtboimg.py 逐字节一致）"
    warn "  想要真的 mkdtimg：从 AOSP system/libufdt(utils/src/mkdtimg.c) 编，或用本仓库 lk 源码"
    warn "  /home/zhaoqing412/pt/lk/lk-source/app/droidboot_gui/lib/libufdt/utils/src/mkdtboimg.py"
    python3 "$WS/kernel/xaga/scripts/mkdtimg.py" create -o "$out" --page_size "$PAGESIZE" "$dtbo" >/dev/null
  fi
  log "  -> $out ($(stat -c%s "$out") 字节)"
}

# ========================= info ============================================
show_info() {
  hdr "镜像清单"
  local f
  for f in boot.img vendor_boot.img vendor_dlkm.img dtbo.img; do
    if [ -f "$IMAGES_OUT/$f" ]; then
      printf '  %-18s %10s 字节\n' "$f" "$(stat -c%s "$IMAGES_OUT/$f")"
    else
      printf '  %-18s %10s\n' "$f" "(未生成)"
    fi
  done

  if [ -f "$IMAGES_OUT/boot.img" ]; then
    hdr "boot.img 结构"
    if [ -n "$UNPACK_BOOTIMG" ]; then
      local tmpb=$STAGE_DIR/unpack-boot
      rm -rf "$tmpb"; mkdir -p "$tmpb"
      "$UNPACK_BOOTIMG" --boot_img "$IMAGES_OUT/boot.img" --out "$tmpb" | sed 's/^/  /'
      printf '  kernel 大小: %s 字节\n' "$(stat -c%s "$tmpb/kernel" 2>/dev/null || echo '?')"
      [ -f "$tmpb/ramdisk" ] && printf '  ramdisk 大小: %s 字节\n' "$(stat -c%s "$tmpb/ramdisk")" \
        || printf '  ramdisk: 无（ramdisk_size = 0）\n'
    else
      warn "缺 unpack_bootimg，跳过解析"
    fi
  fi
  if [ -f "$IMAGES_OUT/vendor_boot.img" ]; then
    hdr "vendor_boot.img 结构"
    if [ -n "$UNPACK_BOOTIMG" ]; then
      local tmp=$STAGE_DIR/unpack-vendor_boot
      rm -rf "$tmp"; mkdir -p "$tmp"
      "$UNPACK_BOOTIMG" --boot_img "$IMAGES_OUT/vendor_boot.img" --out "$tmp" | sed 's/^/  /'
      if [ -f "$tmp/vendor_ramdisk00" ]; then
        hdr "vendor ramdisk 内容（第一阶段模块）"
        local lst=$STAGE_DIR/.vr.list
        gzip -dc "$tmp/vendor_ramdisk00" > "$STAGE_DIR/.vr.cpio" 2>/dev/null || cp "$tmp/vendor_ramdisk00" "$STAGE_DIR/.vr.cpio"
        "$CPIO" -it < "$STAGE_DIR/.vr.cpio" 2>/dev/null | LC_ALL=C sort > "$lst" || true
        printf '    .ko 数量: %s\n' "$(grep -c '\.ko$' "$lst" || true)"
        sed -n '1,8p' "$lst" | sed 's/^/    /'
        [ "$(wc -l < "$lst")" -gt 8 ] && printf '    ...（共 %s 项，完整见 %s）\n' "$(wc -l < "$lst")" "$lst"
      fi
    fi
  fi
  if [ -f "$IMAGES_OUT/vendor_dlkm.img" ]; then
    hdr "vendor_dlkm.img 结构（$FS_TYPE）"
    case "$FS_TYPE" in
      ext4)
        printf '  label: %s\n' "$(dumpe2fs -h "$IMAGES_OUT/vendor_dlkm.img" 2>/dev/null | sed -n 's/^Filesystem volume name: *//p')"
        printf '  blocks: %s x 4096\n' "$(dumpe2fs -h "$IMAGES_OUT/vendor_dlkm.img" 2>/dev/null | sed -n 's/^Block count: *//p')"
        printf '  files:\n'
        debugfs -R "ls -l /lib/modules" "$IMAGES_OUT/vendor_dlkm.img" 2>/dev/null \
          | awk 'NF>4{print "    "$NF}' | LC_ALL=C sort | head -12 | sed 's/^/ /'
        printf '    .ko 数量: %s\n' "$(debugfs -R "ls -l /lib/modules" "$IMAGES_OUT/vendor_dlkm.img" 2>/dev/null | grep -c '\.ko' || true)"
        ;;
      erofs)
        dump.erofs -s "$IMAGES_OUT/vendor_dlkm.img" 2>/dev/null | sed 's/^/  /' | head -20 || true
        ;;
    esac
  fi
  if [ -f "$IMAGES_OUT/dtbo.img" ]; then
    hdr "dtbo.img 结构"
    python3 "$WS/kernel/xaga/scripts/mkdtimg.py" dump "$IMAGES_OUT/dtbo.img" | sed 's/^/  /'
  fi
  hdr "模块分拣统计"
  awk 'NR>0{print $1}' "$MANIFEST" 2>/dev/null | sort | uniq -c | sed 's/^/  /' || true
  printf '  明细清单: %s\n' "$MANIFEST"
}

# ========================= 主流程 ==========================================
DTB_DIR=$(resolve_dtb_dir)
KREL=$(kernel_release)
export KREL

cmd=${1:-all}
case "$cmd" in
  env)
    hdr "解析后的变量"
    cat <<EOF
  WS                    $WS
  KERNEL_OUT            $KERNEL_OUT
  KERNEL_IMAGE          $KERNEL_IMAGE
  KERNEL_RELEASE        $KREL
  DM_DIR                $DM_DIR
  DTB_DIR               $DTB_DIR
  IMAGES_OUT            $IMAGES_OUT
  STAGE_DIR             $STAGE_DIR
  HEADER(boot/vendor)   $BOOT_HEADER_VERSION / $VENDOR_BOOT_HEADER_VERSION
  PAGESIZE              $PAGESIZE
  BASE/OFFSETS          $BASE $KERNEL_OFFSET $RAMDISK_OFFSET $TAGS_OFFSET $DTB_OFFSET
  BOARD                 $BOARD
  CMDLINE               $CMDLINE
  VENDOR_CMDLINE        $VENDOR_CMDLINE
  BOOT_RAMDISK          ${BOOT_RAMDISK:-(空)}
  FS_TYPE/SIZE/LAYOUT   $FS_TYPE / $VENDOR_DLKM_SIZE / $DLKM_LAYOUT
  EROFS_COMPRESS        $EROFS_COMPRESS
  FIRST_STAGE_RE        $FIRST_STAGE_RE
  PACK_EXCLUDE_RE       $PACK_EXCLUDE_RE
  FIRST_STAGE_LIST      $FIRST_STAGE_LIST
  SECOND_STAGE_LIST     $SECOND_STAGE_LIST
  工具 mkbootimg        ${MKBOOTIMG:-(缺失)}
  工具 unpack_bootimg   ${UNPACK_BOOTIMG:-(缺失)}
  工具 mkdtimg          ${MKDTIMG:-(缺失→用 scripts/mkdtimg.py)}
  工具 depmod           ${DEPMOD:-(缺失)}
  工具 modprobe         ${MODPROBE:-(缺失，load 顺序退化为字母序)}
  工具 mke2fs           ${MKE2FS:-(缺失)}
  工具 mkfs.erofs       ${MKFS_EROFS:-(缺失)}
  工具 llvm-strip       ${LLVM_STRIP:-(缺失)}
EOF
    ;;
  clean)
    [ -n "${IMAGES_OUT:-}" ] && [ "$IMAGES_OUT" != "/" ] || die "拒绝清理 $IMAGES_OUT"
    log "删除 $IMAGES_OUT"
    rm -rf "$IMAGES_OUT"
    ;;
  classify|all|boot|vendor_boot|vendor_dlkm|dtbo|info)
    if [ "$cmd" != "info" ]; then
      preflight
      mkdir -p "$IMAGES_OUT" "$STAGE_DIR"
      hdr "收集模块"
      collect_modules
      hdr "分拣模块"
      classify_modules
    else
      [ -f "$IMAGES_OUT/modules-manifest.txt" ] || warn "尚未跑过打包，manifest 不存在"
      MANIFEST=$IMAGES_OUT/modules-manifest.txt
    fi
    case "$cmd" in
      classify) show_info | sed -n '/模块分拣统计/,$p' ;;
      all)        make_boot; make_vendor_boot; make_vendor_dlkm; make_dtbo; show_info ;;
      boot)       make_boot; show_info ;;
      vendor_boot) make_vendor_boot; show_info ;;
      vendor_dlkm) make_vendor_dlkm; show_info ;;
      dtbo)       make_dtbo; show_info ;;
      info)       show_info ;;
    esac
    ;;
  *)
    sed -n '3,50p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 1
    ;;
esac
