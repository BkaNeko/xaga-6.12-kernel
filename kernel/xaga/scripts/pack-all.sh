#!/bin/bash
# ---------------------------------------------------------------------------
# pack-all.sh — xaga (Redmi Note 11T Pro / MT6895) 四个镜像的统一打包入口
#
# 规范依据：Android GKI + 原厂实测参数（docs/09-flashing.md / docs/04-packaging.md）
#
#   boot.img         GKI 内核（Image.gz，gzip -n：MTK bootloader requirement）
#                    + GKI 第一阶段 ramdisk（原厂 boot.img 里那份，默认自动取）
#   vendor_boot.img  原厂 vendor_boot 为骨架（保留 init 环境/fstab/rc/sepolicy）
#                    + 第一阶段模块（/lib/modules）+ dtb 段（dt_table）+ v4 header
#                    参数与原厂逐项一致：page 4096 / kernel 0x40000000 /
#                    ramdisk 0x66f00000 / tags+dtb 0x47c80000
#   vendor_dlkm.img  EROFS（原厂同为 EROFS，分区 19,435,520 B），放第二阶段模块
#   dtbo.img         mkdtimg 打包 xaga.dtbo
#
# 模块两层（scripts/layer-modules.py）：
#   第一阶段 = scripts/modules-stage1.txt 白名单 ∩ 模块池 → 符号闭包 → vendor_boot ramdisk
#   第二阶段 = 池 - 第一阶段 - 黑名单 - 测试 → 符号闭包(kernel ∪ 第一阶段导出) → vendor_dlkm
#   每个阶段都生成 modules.load / modules.dep / modules.alias / modules.softdep
#
# 护栏（缺一不可，失败即中止）：
#   ① 分层前：stage1 发布集必须符号闭合（白名单缺模块会告警，可用 STRICT_STAGE1=1 升级为失败）
#   ② 打包前：`layer-modules.py --verify` 对两层清单做符号闭包自检，任何 shipped 模块
#      有未满足符号 → 退出码 1，脚本中止（Android init 对 insmod 失败是致命的）
#   ③ vendor_boot 打包后：`vrt-check.py` 独立复算 v4 布局与 vendor ramdisk 长度
#   ④ 每个镜像与分区上限对照，超限默认中止（ALLOW_OVERSIZE=1 降级为告警）
#
# 用法：
#   ./scripts/pack-all.sh                 # 分层 + 校验 + 打全部 4 个镜像
#   ./scripts/pack-all.sh layers          # 只分层（不打包）
#   ./scripts/pack-all.sh verify          # 只做符号闭包自检
#   ./scripts/pack-all.sh boot|vendor_boot|vendor_dlkm|dtbo
#   ./scripts/pack-all.sh env             # 打印解析后的变量
#
# 可覆盖的环境变量（都有默认值）：
#   POOL(模块池,冒号分隔) SYMVERS IMAGES_OUT WORK OUT ARCH KERNEL_IMAGE
#   BOOT_RAMDISK CMDLINE VENDOR_CMDLINE BOARD
#   STOCK_VBOOT(原厂 vendor_boot 解包目录) DTB DTBO
#   VBOOT_PAGESIZE VBOOT_BASE VBOOT_KERNEL_OFFSET VBOOT_RAMDISK_OFFSET
#   VBOOT_TAGS_OFFSET VBOOT_DTB_OFFSET LZ4_LEVEL LZ4_BLOCK
#   FS_TYPE(erofs|ext4) EROFS_COMPRESS EROFS_LEVEL
#   CAP_BOOT CAP_VBOOT CAP_DTBO CAP_VDLKM ALLOW_OVERSIZE STRICT_STAGE1
#   NM MKBOOTIMG MKDTIMG MKFS_EROFS LZ4 CPIO GZIP
# ---------------------------------------------------------------------------
set -euo pipefail

WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
ARCH=${ARCH:-arm64}
KOUT=${KOUT:-$WS/out}
OUT=${OUT:-$WS/out}                 # 内核构建输出（只读）
IMAGES_OUT=${IMAGES_OUT:-$OUT/images}
WORK=${WORK:-$IMAGES_OUT/work}
LAYERS=${LAYERS:-$IMAGES_OUT/layers}

# XAGA-PORT: 宿主工具链优先
CLANG=${CLANG:-/usr}
NM=${NM:-$CLANG/bin/llvm-nm}

# 内核镜像（boot.img 里放 gzip 压缩后的；MTK bootloader 要求 gzip -n）
KERNEL_IMAGE=${KERNEL_IMAGE:-$OUT/arch/$ARCH/boot/Image}
# GKI 第一阶段 ramdisk（原厂 boot.img 里那份，LZ4 legacy；空则 boot.img 不带 ramdisk）
BOOT_RAMDISK=${BOOT_RAMDISK:-$( [ -f "$WS/../stock/gki_ramdisk.lz4" ] && echo "$WS/../stock/gki_ramdisk.lz4" || true )}
# 原厂 vendor_boot 解包骨架（保留 init 环境，只换 lib/modules）
STOCK_VBOOT=${STOCK_VBOOT:-$WS/../stock/vboot}
# 设备树
# 设备树：用本树构建的基座 DTB（xiaomi_mt6895_common.dtb）。
# 不能用原厂 vendor_boot 里的 DTB：原厂 DT 的 compatible 名（-disp-pwm /
# -disp-SPR）与我们这版 6.12 驱动的匹配表（-disp-pwm0 / -disp-spr）不一致，
# PWM0/SPR0 绑不上 → crtc0 不创建。本树 DTB 的 UFS 供电/电源域已还原，
# 真机可用；模拟器用 XAGA_EMU_DT=1 单独构建（见 scripts/dtb.sh）。
DTB=${DTB:-$WS/../out/dtb/xiaomi_mt6895_common.dtb}
DTBO=${DTBO:-$WS/../out/dtb/xaga.dtbo}

POOL=${POOL:-$OUT/vb-modules}
SYMVERS=${SYMVERS:-$OUT/Module.symvers}
STAGE1_LIST=${STAGE1_LIST:-$WS/kernel/xaga/scripts/modules-stage1.txt}
DENY_LIST=${DENY_LIST:-$WS/kernel/xaga/scripts/modules-deny.txt}

# --- 原厂实测的 vendor_boot header 参数（改了就刷不亮，见 docs/11-bringup-log.md 卡点 1）---
BOARD=${BOARD:-mt6895}
VBOOT_PAGESIZE=${VBOOT_PAGESIZE:-4096}
VBOOT_BASE=${VBOOT_BASE:-0}
VBOOT_KERNEL_OFFSET=${VBOOT_KERNEL_OFFSET:-0x40000000}
VBOOT_RAMDISK_OFFSET=${VBOOT_RAMDISK_OFFSET:-0x66f00000}
VBOOT_TAGS_OFFSET=${VBOOT_TAGS_OFFSET:-0x47c80000}
VBOOT_DTB_OFFSET=${VBOOT_DTB_OFFSET:-0x47c80000}
# XAGA-PORT: fw_devlink=permissive
# MIPI DSI 的 panel 是 dsi 节点的子设备：panel 依赖 dsi（父设备），dsi 又等 panel
# 调 mipi_dsi_host_attach，形成依赖环。内核日志可见
#   "Fixed dependency cycle(s) with /soc/dsi@14017000/panel1@0"
# 之后 fw_devlink 仍然强制这条边，panel 永不 probe，dsi 就一直
#   "mtk-dsi 14017000.dsi: Waiting for bridge or panel driver"
# → mediatek-drm 不注册 /dev/dri/card0 → recovery(skyward) 反复退出。
# permissive 让非必需边不阻塞 probe（保留真正必需的强制边语义）。
VENDOR_CMDLINE=${VENDOR_CMDLINE:-"bootopt=64S3,32N2,64N2 androidboot.hardware=mt6895 fw_devlink=permissive earlycon=uart8250,mmio32,0x11001000 console=ttyS0,921600n8"}
CMDLINE=${CMDLINE:-"console=tty0 root=/dev/ram panic=10 oops=panic rcupdate.rcu_expedited=1 transparent_hugepage=never 8250.nr_uarts=2 vmalloc=400M swiotlb=noforce firmware_class.path=/vendor/firmware"}

LZ4_LEVEL=${LZ4_LEVEL:-12}
LZ4_BLOCK=${LZ4_BLOCK:-8M}          # 与原厂一致：8 MiB 一块的 LZ4 legacy 帧
FS_TYPE=${FS_TYPE:-erofs}           # 原厂 vendor_dlkm 就是 EROFS
EROFS_COMPRESS=${EROFS_COMPRESS:-lz4hc,9}
RTYPE_DTB_PAGE=${DTB_TABLE_PAGE:-2048}

# --- 分区上限（原厂实测，见 docs/09-flashing.md）---------------------------
CAP_BOOT=${CAP_BOOT:-67108864}      # boot_a 64 MiB
CAP_VBOOT=${CAP_VBOOT:-67108864}    # vendor_boot_a 64 MiB
CAP_DTBO=${CAP_DTBO:-33554432}      # dtbo_a 32 MiB
CAP_VDLKM=${CAP_VDLKM:-19435520}    # vendor_dlkm_a 18.5 MiB（super 内）
ALLOW_OVERSIZE=${ALLOW_OVERSIZE:-0}
STRICT_STAGE1=${STRICT_STAGE1:-0}

MKBOOTIMG=${MKBOOTIMG:-$(command -v mkbootimg || true)}
MKFS_EROFS=${MKFS_EROFS:-$(command -v mkfs.erofs || true)}
LZ4=${LZ4:-$(command -v lz4 || true)}
CPIO=${CPIO:-$(command -v cpio || true)}
GZIP=${GZIP:-$(command -v gzip || true)}

log()  { printf '\033[1;34m[pack]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[pack] WARN:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[pack] ERROR:\033[0m %s\n' "$*" >&2; exit 1; }
hdr()  { printf '\n\033[1;36m== %s\033[0m\n' "$*"; }
bytes() { stat -c%s "$1" 2>/dev/null || echo 0; }
mib()  { awk -v b="$1" 'BEGIN{printf "%.2f", b/1048576}'; }

# ========================= 分层 + 护栏 ======================================
do_layers() {
  hdr "1) 模块两层分层（$POOL）"
  local strict=""
  [ "$STRICT_STAGE1" = "1" ] && strict="--strict-stage1"
  NM="$NM" python3 "$WS/kernel/xaga/scripts/layer-modules.py" \
      --pool "$POOL" --symvers "$SYMVERS" \
      --stage1-list "$STAGE1_LIST" --deny-list "$DENY_LIST" \
      --outdir "$LAYERS" $strict | sed 's/^/   /'
}

do_verify() {
  hdr "2) 符号闭包自检（护栏：任何 shipped 模块符号不满足即中止）"
  if ! NM="$NM" python3 "$WS/kernel/xaga/scripts/layer-modules.py" --verify \
        --pool "$POOL" --symvers "$SYMVERS" --outdir "$LAYERS" | sed 's/^/   /'; then
    die "符号闭包自检未通过，拒绝打包"
  fi
  # Validate the union: stage 2 may import real exports from stage 1.
  python3 "$WS/kernel/xaga/scripts/audit-modules.py" "$POOL" "$SYMVERS" \
      --manifest "$LAYERS/stage1.files" --manifest "$LAYERS/stage2.files" \
      --report "$LAYERS/module-abi-audit.json"
}

# ========================= 镜像 1: boot ====================================
do_boot() {
  hdr "3) boot.img"
  [ -f "$KERNEL_IMAGE" ] || die "缺内核镜像: $KERNEL_IMAGE"
  mkdir -p "$WORK/boot"
  local imgz=$WORK/boot/Image.gz
  "$GZIP" -9 -n -c "$KERNEL_IMAGE" > "$imgz"   # -n: 不写文件名/时间戳（MTK 要求）
  log "  kernel: $(basename "$KERNEL_IMAGE") $(bytes "$KERNEL_IMAGE") → gzip -9 -n $(bytes "$imgz") 字节"
  local -a args=(--header_version 4 --kernel "$imgz"
                 --cmdline "$CMDLINE" --board "$BOARD"
                 -o "$IMAGES_OUT/boot.img")
  if [ -n "$BOOT_RAMDISK" ] && [ -f "$BOOT_RAMDISK" ]; then
    args+=(--ramdisk "$BOOT_RAMDISK")
    log "  ramdisk: $(basename "$BOOT_RAMDISK") $(bytes "$BOOT_RAMDISK") 字节（GKI 第一阶段）"
  else
    warn "没有 GKI ramdisk（BOOT_RAMDISK 为空）→ boot.img 里 ramdisk_size=0"
  fi
  [ -n "$MKBOOTIMG" ] || die "缺少 mkbootimg"
  "$MKBOOTIMG" "${args[@]}"
  log "  -> $IMAGES_OUT/boot.img $(bytes "$IMAGES_OUT/boot.img") 字节"
}

# ========================= 镜像 2: vendor_boot =============================
do_vendor_boot() {
  hdr "4) vendor_boot.img（原厂骨架 + 第一阶段模块）"
  local script="$WS/kernel/xaga/scripts/pack-vendor-boot.sh"
  # pack-vendor-boot.sh 负责：骨架拷贝 → 换 lib/modules → gen-modules-load → lz4 legacy
  # → dt_table → mkbootimg(v4, 原厂参数) → vrt-check
  MODULES_LIST="$LAYERS/stage1.files" \
  MODSRC="$POOL" \
  STOCK_VBOOT="$STOCK_VBOOT" \
  WORK="$WORK/vboot" \
  DTB="$DTB" \
  OUTIMG="$IMAGES_OUT/vendor_boot.img" \
  KREL_KEEP=1 \
  NM="$NM" \
  MKBOOTIMG="$MKBOOTIMG" \
  LZ4="$LZ4" CPIO="$CPIO" \
  LZ4_LEVEL="$LZ4_LEVEL" LZ4_BLOCK="$LZ4_BLOCK" \
  DTB_PAGE="$RTYPE_DTB_PAGE" \
  PAGESIZE="$VBOOT_PAGESIZE" BASE="$VBOOT_BASE" \
  KERNEL_OFFSET="$VBOOT_KERNEL_OFFSET" RAMDISK_OFFSET="$VBOOT_RAMDISK_OFFSET" \
  TAGS_OFFSET="$VBOOT_TAGS_OFFSET" DTB_OFFSET="$VBOOT_DTB_OFFSET" \
  VENDOR_CMDLINE="$VENDOR_CMDLINE" BOARD="$BOARD" \
  bash "$script"
}

# ========================= 镜像 3: vendor_dlkm =============================
do_vendor_dlkm() {
  hdr "5) vendor_dlkm.img（第二阶段模块，$FS_TYPE）"
  local root=$WORK/vendor_dlkm mdir=$WORK/vendor_dlkm/lib/modules
  rm -rf "$root"; mkdir -p "$mdir"
  local n=0 f
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    [ -f "$f" ] || die "清单里的模块不存在: $f"
    cp -f "$f" "$mdir/"; n=$((n + 1))
  done < "$LAYERS/stage2.files"
  log "  拷入 $n 个 .ko（$(du -sb "$mdir" | cut -f1) 字节）"
  # modules.load / modules.dep / modules.alias / modules.softdep（依赖图法，避开厂商循环依赖）
  NM="$NM" python3 "$WS/kernel/xaga/scripts/gen-modules-load.py" "$mdir" "$mdir/modules.load" | sed 's/^/   /'
  local img=$IMAGES_OUT/vendor_dlkm.img
  case "$FS_TYPE" in
    erofs)
      [ -n "$MKFS_EROFS" ] || die "缺少 mkfs.erofs"
      rm -f "$img"
      log "  mkfs.erofs -z$EROFS_COMPRESS -b4096"
      "$MKFS_EROFS" -z "$EROFS_COMPRESS" -b 4096 -T 0 --mount-point=/vendor_dlkm "$img" "$root" >/dev/null
      ;;
    ext4)
      local bytes mib_need blocks
      bytes=$(du -sb "$root" | cut -f1)
      blocks=$(( (bytes + 8*1024*1024) / 4096 + (bytes/4096)/20 ))
      rm -f "$img"
      mke2fs -q -F -t ext4 -b 4096 -m 0 -L vendor_dlkm -d "$root" "$img" "$blocks"
      ;;
    *) die "FS_TYPE 只支持 erofs/ext4" ;;
  esac
  log "  -> $img $(bytes "$img") 字节（模块 $n 个）"
}

# ========================= 镜像 4: dtbo ====================================
do_dtbo() {
  hdr "6) dtbo.img"
  [ -f "$DTBO" ] || die "缺 dtbo: $DTBO"
  rm -f "$IMAGES_OUT/dtbo.img"
  if command -v mkdtimg >/dev/null 2>&1; then
    mkdtimg create "$IMAGES_OUT/dtbo.img" --page_size="$RTYPE_DTB_PAGE" "$DTBO"
  else
    log "  用 scripts/mkdtimg.py（与 AOSP mkdtboimg.py 输出逐字节一致）"
    python3 "$WS/kernel/xaga/scripts/mkdtimg.py" create -o "$IMAGES_OUT/dtbo.img" \
        --page_size "$RTYPE_DTB_PAGE" "$DTBO" >/dev/null
  fi
  log "  <- $(basename "$DTBO") $(bytes "$DTBO") 字节 -> dtbo.img $(bytes "$IMAGES_OUT/dtbo.img") 字节"
}

# ========================= 分区容量对照 ====================================
report() {
  hdr "7) 产物与分区上限对照"
  printf '  %-18s %14s %14s %10s  %s\n' 镜像 大小 分区上限 余量 状态
  local fail=0
  local only=" $* "
  check() { # $1=file $2=cap $3=label
    local f=$IMAGES_OUT/$1 s c left status
    [ -f "$f" ] || {
      printf '  %-18s %14s %14s %10s  %s\n' "$1" - - - "未生成"
      # 单镜像子命令只对自己负责；all（无参数）要求四镜像齐全。
      if [ "$only" = "  " ] || [[ "$only" == *" $1 "* ]]; then fail=1; fi
      return
    }
    s=$(bytes "$f"); c=$2; left=$((c - s))
    if [ "$left" -lt 0 ]; then
      status="超限 $(( -left ))B"
      if [ "$ALLOW_OVERSIZE" = "1" ]; then status="$status(已放行)"; else fail=1; fi
    else
      status="OK（用 $(awk -v s="$s" -v c="$c" 'BEGIN{printf "%.1f", s*100/c}')%）"
    fi
    printf '  %-18s %14s %14s %10s  %s\n' "$1" "$s" "$c" "$left" "$status"
  }
  check boot.img        "$CAP_BOOT"
  check vendor_boot.img "$CAP_VBOOT"
  check dtbo.img        "$CAP_DTBO"
  check vendor_dlkm.img "$CAP_VDLKM"
  echo
  printf '  第一阶段模块: %s 个 / 第二阶段: %s 个 / 不发布: %s 个\n' \
    "$(wc -l < "$LAYERS/stage1.names" 2>/dev/null || echo '?')" \
    "$(wc -l < "$LAYERS/stage2.names" 2>/dev/null || echo '?')" \
    "$(wc -l < "$LAYERS/excluded.txt" 2>/dev/null || echo '?')"
  [ -f "$LAYERS/report.txt" ] && sed 's/^/  /' "$LAYERS/report.txt"
  if [ "$fail" -ne 0 ]; then
    echo
    die "有镜像超过分区上限（或未生成）；调小发布集或改 FS_TYPE/压缩级别后重跑"
  fi
}

case "${1:-all}" in
  env)
    hdr "解析后的变量"
    cat <<EOF
  WS/OUT            $WS / $OUT
  IMAGES_OUT        $IMAGES_OUT
  WORK / LAYERS     $WORK / $LAYERS
  POOL              $POOL
  SYMVERS           $SYMVERS
  KERNEL_IMAGE      $KERNEL_IMAGE
  BOOT_RAMDISK      ${BOOT_RAMDISK:-(空)}
  STOCK_VBOOT       $STOCK_VBOOT
  DTB / DTBO        $DTB / $DTBO
  VBOOT header      page=$VBOOT_PAGESIZE base=$VBOOT_BASE koff=$VBOOT_KERNEL_OFFSET roff=$VBOOT_RAMDISK_OFFSET tags=$VBOOT_TAGS_OFFSET dtb=$VBOOT_DTB_OFFSET
  VENDOR_CMDLINE    $VENDOR_CMDLINE
  CMDLINE           $CMDLINE
  LZ4               level=$LZ4_LEVEL block=$LZ4_BLOCK
  FS_TYPE           $FS_TYPE ($EROFS_COMPRESS)
  CAPS              boot=$CAP_BOOT vboot=$CAP_VBOOT dtbo=$CAP_DTBO vdlkm=$CAP_VDLKM
  TOOLS             mkbootimg=${MKBOOTIMG:-(缺)} mkfs.erofs=${MKFS_EROFS:-(缺)} lz4=${LZ4:-(缺)} nm=$NM
EOF
    ;;
  layers)
    mkdir -p "$IMAGES_OUT" "$LAYERS" "$WORK"
    do_layers
    ;;
  verify)
    do_verify
    ;;
  all)
    mkdir -p "$IMAGES_OUT" "$LAYERS" "$WORK"
    do_layers
    do_verify
    do_boot
    do_vendor_boot
    do_vendor_dlkm
    do_dtbo
    report
    ;;
  boot)        mkdir -p "$IMAGES_OUT" "$WORK"; do_boot; report boot.img ;;
  vendor_boot) mkdir -p "$IMAGES_OUT" "$WORK"; do_vendor_boot; report vendor_boot.img ;;
  vendor_dlkm) mkdir -p "$IMAGES_OUT" "$WORK"; [ -f "$LAYERS/stage2.files" ] || die "缺分层清单，先跑 $0 layers"; do_verify; do_vendor_dlkm; report vendor_dlkm.img ;;
  dtbo)        mkdir -p "$IMAGES_OUT"; do_dtbo; report dtbo.img ;;
  *)
    sed -n '3,50p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 1 ;;
esac
