# 打包：GKI 可刷机镜像（boot / vendor_boot / vendor_dlkm / dtbo）

对应脚本：`scripts/pack.sh`（入口）、`scripts/mkdtimg.py`（dtbo 打包兜底）、
`scripts/modules-first-stage.txt` / `scripts/modules-second-stage.txt`（模块分拣名单）。

产物目录：`out/images/`（`$KERNEL_OUT/images`，可用 `IMAGES_OUT` 覆盖）。

| 镜像 | 内容 | header |
|---|---|---|
| `boot.img` | **只有 GKI 内核 `Image`**（可选 `BOOT_RAMDISK` 注入 GKI 第一阶段 ramdisk） | v4 |
| `vendor_boot.img` | vendor ramdisk（gzip cpio，第一阶段模块 + `modules.load` + `modules.dep`）+ `dtb` 段（基座 `xiaomi_mt6895_common.dtb`） | v4 |
| `vendor_dlkm.img` | 第二阶段模块 + `modules.load` + `modules.dep`（ext4 / erofs 可配） | — |
| `dtbo.img` | `mkdtimg` 打包 `xaga.dtbo` | DTBO v0 |

## 用法

```bash
./scripts/dtb.sh all            # 前置：先出基座 dtb + xaga.dtbo（pack.sh 不会替你编 dtb）
./scripts/pack.sh all           # 打全部 4 个镜像 + 打印结构与大小
./scripts/pack.sh boot | vendor_boot | vendor_dlkm | dtbo   # 单独打
./scripts/pack.sh classify      # 只做模块分拣，打印统计（不打包）
./scripts/pack.sh env           # 打印解析后的全部变量与工具探测结果
./scripts/pack.sh info          # 解析已生成镜像的结构（unpack_bootimg / dumpe2fs / mkdtimg.py dump）
./scripts/pack.sh clean         # 只删 out/images（不动 out/ 其他产物）
```

脚本 `set -euo pipefail`、不写 `kernel-6.12/` 与 `kernel_device_modules-6.12/`（只读它们）、
可重复执行（每次重建 `out/images/staging/`，`out/images/*.img` 覆盖写）。

## 关键参数（全部可用环境变量覆盖）

| 变量 | 默认 | 说明 |
|---|---|---|
| `KERNEL_OUT` | 自动探测 `<repo>/out` → `<repo>/../out` | 内核产物目录（含 `arch/arm64/boot/Image`） |
| `KERNEL_IMAGE` | `$KERNEL_OUT/arch/arm64/boot/Image` | GKI 内核 |
| `DTB_DIR` | 自动探测 `<out>/dtb`、`<repo>/out/dtb`、`<repo>/../out/dtb` | dtb/dtbo 来源 |
| `IMAGES_OUT` | `$KERNEL_OUT/images` | 镜像产出目录 |
| `BOOT_HEADER_VERSION` | `4` | boot.img header 版本 |
| `VENDOR_BOOT_HEADER_VERSION` | `4` | vendor_boot header 版本（目标 lk 只认 v3 时设 3） |
| `PAGESIZE` | `2048` | vendor_boot 的 page size；v3+ boot header 已无该字段 |
| `BASE` / `KERNEL_OFFSET` / `RAMDISK_OFFSET` / `TAGS_OFFSET` / `DTB_OFFSET` | `0x40000000` / `0x8000` / `0x1000000` / `0x100` / `0x1f00000` | MTK 通用载入地址（写在 vendor_boot header 里） |
| `BOARD` | `mt6895` | mkbootimg `--board`（16 字节 asciiz） |
| `CMDLINE` | 见脚本头部 | boot.img cmdline（与 `mt6895.dts` 的 `chosen/bootargs` 对齐） |
| `VENDOR_CMDLINE` | `bootopt=64S3,32N2,64N2 androidboot.hardware=mt6895` | vendor_boot cmdline（与 `xiaomi-mt6895-common.dtsi` 的 `bootargs_ext` 对齐） |
| `OS_VERSION` / `OS_PATCH_LEVEL` | 空（header 里写 0） | 需要时设成 `12.0.0` / `2022-01` |
| `BOOT_RAMDISK` | 空 | GKI 第一阶段 ramdisk（含 `/init`）；见「已知缺口」 |
| `VENDOR_BOOTCONFIG` | 空 | vendor_boot v4 的 bootconfig 文本文件 |
| `FS_TYPE` | `ext4` | `ext4` 或 `erofs` |
| `EROFS_COMPRESS` | `lz4hc` | erofs 压缩算法 |
| `VENDOR_DLKM_SIZE` | `auto`（内容 + 8MB + 5%） | 也可写 `64M` 或字节数 |
| `DLKM_LAYOUT` | `flat` | `flat`=`lib/modules/*.ko`；`kver`=`lib/modules/<kver>/*.ko` |
| `STRIP_MODULES` | `1` | 用 `llvm-strip --strip-debug` 剥 staging 里的副本（等同 AOSP `INSTALL_MOD_STRIP=1`） |
| `SOURCE_DATE_EPOCH` | `0` | ramdisk/rootfs 内文件 mtime 归一化；配合 `gzip -n` 让 `vendor_boot.img` 字节级可重复 |
| `EXT4_UUID` | 空 | 固定 ext4 UUID（想连 `vendor_dlkm.img` 也字节级可重复时用） |
| `PACK_EXCLUDE_RE` | 测试/验证模块 | 置空则全部打包 |
| `FIRST_STAGE_RE` | 见脚本 | 内置早期子系统规则（备选层） |
| `MKBOOTIMG` / `UNPACK_BOOTIMG` / `MKDTIMG` / `DEPMOD` / `MODPROBE` / `LLVM_STRIP` | 自动探测 | 可指定路径 |

## boot header 版本依据

- 默认 **boot = v4**。依据：MT6895/xaga 是 **Android 12（GKI 2.0，kernel 5.10）** 起的设备，
  AOSP 对「带 vendor_boot 分区的 GKI 设备」要求 boot header v4（v4 = v3 + `signature_size`
  字段，供 GKI boot signature 用）；MTK 平台同代机型（mt6893/mt6895/mt6983）实测均为 v4。
  5.10 基线仓库本身是 kernel-only（`build.config.xiaomi.xaga` / `build.config.xiaomi.common`，
  `MAKE_GOALS` 里是 `Image.gz` + `vendor/mediatek/*.dtb/dtbo`），不含 `boot header version` 常量，
  所以脚本里做成可配（`BOOT_HEADER_VERSION`）。
- **vendor_boot = v4**（Android 13+ 的「多 ramdisk 片段 + dlkm 片段」规范）。若目标 lk 只认
  v3，设 `VENDOR_BOOT_HEADER_VERSION=3`（此时不支持 ramdisk 片段与 bootconfig）。
- **核对方法**（拿到 stock 镜像后应回填本表）：
  ```bash
  unpack_bootimg --boot_img stock_boot.img | grep -i "header version"
  unpack_bootimg --boot_img stock_vendor_boot.img | grep -iE "header version|page size"
  ```
  同时可从 stock 读出真实 `page size` 与各 load address，覆盖脚本默认值。

## 模块分拣（确定性 + 可解释）

`.ko` 目前分散在 3 处，脚本一次性收集、按文件名去重（优先级：内核树 > 厂商设备模块树 >
`vendor/mediatek/kernel_modules` > `MODULE_EXTRA_DIRS`），同名冲突会打印告警：

- `out/**/*.ko`（内核树编出的 164+ 个）
- `kernel_device_modules-6.12/**/*.ko`（厂商模块，生成在源码树内）
- `vendor/mediatek/kernel_modules/**/*.ko`（connectivity/gpu/mtkcam 等外部模块，编好后自动纳入）

判定顺序（第一个命中即生效）：

1. `PACK_EXCLUDE_RE` 命中 → **不打包**（kunit 测试、`*-test.ko`、`*_test.ko`、`exynos-hvm`、`ptp_kvm`）
2. `scripts/modules-first-stage.txt` 命中（文件名 glob，或带 `/` 的相对路径后缀 glob）→ **第一阶段**
3. `scripts/modules-second-stage.txt` 命中 → **第二阶段**（优先级高于规则，用来钉死规则误判，
   例如 `usbserial.ko`/`ftdi_sio.ko` 路径里有 `serial` 会被规则抓走）
4. `FIRST_STAGE_RE` 命中 → **第一阶段**
5. 其余 → **第二阶段**

`FIRST_STAGE_RE`（早期子系统，子串匹配，注意厂商驱动普遍带 `mtk-`/`mediatek-` 前缀）：

```
ufs|scsi|mmc|cqhci|sdhci|drm|panel|backlight|display|mmsys|mutex|cmdq|smi|iommu|
dma-buf|pwm-mtk|touch|input|pinctrl|pinconf|i2c|spi|spmi|gpio|regulator|pmic|
charger|power|mfd|typec|battery|gauge|mca|phy|serial|8250|uart|tty|dma|adc|
auxadc|thermal|wdt|watchdog
```

每个模块的判定结果与原因写入 `out/images/modules-manifest.txt`
（`stage / 模块名 / 来源树 / 原因`），可随时 review；`pack.sh classify` 打印统计。

### 加载顺序（modules.load）

不用文件名排序硬编，而是用 `depmod` 生成 `modules.dep`，再用
`modprobe -d <rootfs> -S <kver> --show-depends <mod>` 逐个求解依赖，得到一个**满足依赖的
确定性顺序**（去重保序），写入 `modules.load`；`modprobe` 不可用时退化为字母序兜底，
两者都会打印实际条目数。

## 各镜像内部结构

```
boot.img (v4)
  header(4096) | Image(39.5MB, 4K 对齐) | [ramdisk] | [boot signature(0)]
  注：v4 无 pagesize/kernel_addr 字段；signature_size=0 表示未做 GKI boot 签名

vendor_boot.img (v4, pagesize=2048)
  header(2128→4096) | vendor_ramdisk00(gzip cpio, 4K? 页对齐) | dtb | ramdisk table | bootconfig(空)
  vendor ramdisk 内（扁平，AOSP 风格）：
    lib/modules/*.ko                     44 个第一阶段模块（已 strip-debug）
    lib/modules/modules.load             加载清单（含依赖序）
    lib/modules/vendor_boot.modules.load 同名清单（AOSP 命名的 manifest，方便 init 侧识别）
    lib/modules/modules.dep(.bin) modules.alias(.bin) modules.softdep modules.symbols ...
  dtb 段：xiaomi_mt6895_common.dtb（与 out/dtb/ 下产物逐字节一致）

vendor_dlkm.img (ext4 或 erofs)
  /lib/modules/*.ko               第二阶段模块（DLKM_LAYOUT=flat 时）
  /lib/modules/modules.load | modules.dep(.bin) | modules.alias(.bin) | modules.softdep | modules.symbols
  ext4: label=vendor_dlkm, 4096 块大小, 大小 = 内容 + 8MB + 5%（mke2fs -d 直接灌目录）
  erofs: mkfs.erofs -z lz4hc（体积约为 ext4 的 1/3）

dtbo.img (dt_table v0, magic 0xd7b7ab1e, page_size=2048)
  header(32) | dt_table_entry(32×N) | dtb 拼接；字段大端（fdt32_t），无页对齐
```

## 工具依赖（本机实测）

| 工具 | 状态 | 兜底策略 |
|---|---|---|
| `mkbootimg` / `unpack_bootimg` | ✅ 系统 `/usr/bin`（AOSP python 版，支持 `--vendor_boot` + v4 片段） | 无 mkbootimg 时报错并提示（也可 `python3 -c "import mkbootimg"` 用 pip 包） |
| `depmod` / `modprobe` | ✅ 系统 kmod 34.2 | 无 depmod 直接报错（必须）；无 modprobe 则 modules.load 退化为字母序 |
| `mke2fs` | ✅ e2fsprogs 1.47.4 | — |
| `mkfs.erofs` | ✅ erofs-utils 1.9 | — |
| `llvm-strip` | ✅ clang-r536225 自带 | `STRIP_MODULES=0` 可关 |
| `mkdtimg` | ❌ **本机没有** | **自动退化到 `scripts/mkdtimg.py`**（本仓库自实现，输出与 AOSP `mkdtboimg.py` 逐字节一致，已交叉验证）。要用真 `mkdtimg`：从 AOSP `system/libufdt`（`utils/src/mkdtimg.c`）编，或 `MKDTIMG=<path>` 指定。参考实现也在工作区：`/home/zhaoqing412/pt/lk/lk-source/app/droidboot_gui/lib/libufdt/utils/src/mkdtboimg.py` |
| `avbtool` | ✅ `/usr/bin/avbtool` | 目前**未接入** AVB 签名/vbmeta（见缺口） |

## 实测结果（本次跑通，`./scripts/pack.sh all`）

模块源：内核树 164 + 厂商设备模块树 9（`mca_*`、`wl2868*`、`fan53870`、`nt36672c`）+
`vendor/mediatek/kernel_modules` 3（`connfem`、`hbt*` 等，同批次还在陆续编出）
→ 收集 176 个（去重 1 个），排除 21（测试/验证），第一阶段 45 / 第二阶段 110。

> 数字会随其它模块任务编出新的 `.ko` 自动变化（脚本不需要改），上报时请以实际运行输出为准。

| 镜像 | ext4（默认） | erofs（`FS_TYPE=erofs`） | 说明 |
|---|---|---|---|
| `boot.img` | 39,567,360 B | 39,567,360 B | header 4096 + Image 39,561,728（同 `out/arch/arm64/boot/Image`），ramdisk 0 |
| `vendor_boot.img` | 890,880 B | 890,880 B | ramdisk 545,383 B（45 模块, strip 后, gzip -9）+ dtb 336,537 B |
| `vendor_dlkm.img` | 26,177,536 B | ≈ 9.1 MB | 110 模块；ext4 6391×4096 |
| `dtbo.img` | 86,240 B | 86,240 B | 32 + 32 + 86,176(=xaga.dtbo) |

已做的完整性校验：

- `boot.img` 内 kernel 与 `out/arch/arm64/boot/Image` **逐字节一致**
- `vendor_boot.img` 的 `dtb` 段与 `out/dtb/xiaomi_mt6895_common.dtb` **逐字节一致**
- vendor ramdisk：gzip 完整性 OK，59 条目 / 44~45 个 `.ko`，`modules.dep` 里所有路径都能在
  ramdisk 内解析（扁平化后依赖表依然有效），`vendor_boot.modules.load == modules.load`
- `vendor_dlkm.img`：`e2fsck -fn` 干净（ext4）/ `fsck.erofs` 干净（erofs），108 个 `.ko` +
  `modules.load`/`modules.dep` 齐全
- `dtbo.img`：与 AOSP `mkdtboimg.py` 输出 **逐字节一致**，`mkdtimg.py dump` 解析回来 magic/总长/`dt_offset` 全部自洽
- 连续两次 `pack.sh all` 均成功；`boot.img` / `vendor_boot.img` / `dtbo.img` 两次 **md5 完全相同**
  （ramdisk mtime 已由 `SOURCE_DATE_EPOCH` 归一 + `gzip -n`）；`vendor_dlkm.img` 因 ext4 的
  UUID/超级块时间戳非字节级一致（设 `EXT4_UUID` 可进一步固定）

## 已知缺口 / 下一步

1. **GKI 第一阶段 ramdisk 缺失**：GKI 规范里 `boot.img` 只放内核，`/init` 来自 GKI 的
   first-stage ramdisk（AOSP `gki_ramdisk.img`）。本仓库目前没有该 ramdisk，所以打的
   `boot.img` 里 `ramdisk_size = 0`，**单独刷 boot.img 起不来**。补齐方式：拿到/编出含 `/init`、
   `init_first_stage`、`/lib/modules`（GKI core 模块）的 ramdisk，然后
   `BOOT_RAMDISK=path/to/gki_ramdisk.img ./scripts/pack.sh boot`。
2. **AVB/vbmeta 未接**：镜像未做 `avbtool` 签名，也没生成 `vbmeta.img`。unlocked 且
   `fastboot --disable-verification --disable-verity` 刷入可用；要在 locked/严格 AVB 下启动，
   需要 `avbtool add_hash_footer`（含 `--partition_size` —— 分区大小未知，需从 stock
   `partition table` 或 `ls -l /dev/block/by-name` 读）并重做 `vbmeta`。
3. **分区大小未知**：xaga 是 Android 12 机型，stock 没有 `vendor_dlkm` 分区；要落
   Android 13+ 形态需先 re-partition（或把第二阶段模块塞回 vendor 分区）。脚本里
   `VENDOR_DLKM_SIZE` 默认 auto，知道实际分区后设死可避免超界。
4. **模块尚不全**：厂商模块只编出 9 个（`mca_*`/`wl2868*`/`fan53870`/`nt36672c`），
   connectivity/GPU/mtkcam/fpsgo（`vendor/mediatek/kernel_modules`）尚未编出 `.ko`，
   等它们编好后本脚本会自动纳入（不需要改脚本）。
5. **跨阶段依赖**：第一/第二阶段各自独立跑 `depmod`，若某二阶段模块依赖一阶段模块的符号，
   `depmod` 会报 `unknown symbol`（脚本会把前 10 条打到 stderr、完整日志在
   `out/images/staging/depmod.log`）。真出现时把被依赖模块提到第一阶段即可。
6. **boot.img 参数回填**：`BASE`/各种 offset/`PAGESIZE` 目前用 MTK 通用值，建议拿 stock
   镜像 `unpack_bootimg` 结果回填（见「header 版本依据」里的核对命令）。
