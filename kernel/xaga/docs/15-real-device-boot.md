# 2026-12-02：真机开机验证通过（Clang 22.1.8）

本文记录 xaga 6.12 内核第一次在真机（Redmi Note 11T Pro / MT6895）上完整启动到
Android 桌面的过程、三个卡点的根因与修复，以及一条可复现的打包流程。

## 结果

| 项 | 实测 |
|---|---|
| 内核 | `Linux version 6.12.38-4k (bkaneko@baka) (Debian clang version 22.1.8 (4), Debian LLD 22.1.8) #2 SMP PREEMPT` |
| 启动 | `sys.boot_completed=1`（约 30.6 s），`init first stage` 0.87 s，`second stage` 9.1 s |
| 模块 | 317 个 `.ko` 全部加载（来自 vendor_boot ramdisk） |
| 显示 | `drm_dev_register ret=0`，背光可调 |
| 触摸 | `NVTCapacitiveTouchScreen` 注册 |
| 基带 | `gsm.sim.state=LOADED`，已驻网 |
| Wi-Fi | `wlan0` 存在 |
| 内核异常 | 0 BUG / 0 Oops / 0 panic |

遗留：`/proc/asound/cards` 为空（音频栈未起，见 `v8-audio` 系列记录）。

## 工具链

Debian clang 22.1.8（`/usr/lib/llvm-22`），rustc 1.99.1。`build-all.sh` 与 `build.sh`
均通过 `CLANG=/usr/lib/llvm-22` 覆盖。

## 三个卡点（按发现顺序）

### 1. LK 在加载 boot 镜像时断言失败，内核从未被调用

**现象**：expdb 中 LK 日志每次启动都停在

```
[PROFILE] ::: load boot image takes 20 ms
panic (caller 0xffff000050f0e6d4): ASSERT FAILED at (app/mt_boot/boot_info.c:155): g_boot_info.hdr_loaded
HALT: action = 0, reason = 9
```

`rst from: lk` × 8，`rst from: kernel` × 1——复位是 LK 自己触发的。

**根因**：用 `mkbootimg` 从零打包的 `boot.img`（自定义 50 MB initramfs、`os_version=0`）
不满足 LK `boot_post_processing()` 对 `hdr_loaded` 的置位条件。`HANDOVER.md §5.3`
早已记录：**LK 只接受原厂 `boot_a.img` 的布局**。

**修复**：以原厂 `boot_a.img` 为壳，只替换 kernel slot（gzip 内核），补零到 slot 长度；
header / ramdisk / `os_version` 与原厂逐字节相同。

### 2. 内核被 LK 跳转后约 1 秒失联，WDT 复位

**现象**：LK 成功打印 `lk finished --> jump to linux kernel 64Bit`，但：

- ATF（BL31）的 `[CC] lcs` 心跳在 **1.15 s** 后停止
- **10.9 s** WDT 咬人，三次复位 ATF dump 的 `pc` 全部停在 `0xffff000050f1c9a0`
- expdb 中 **没有任何本内核的 XAGR 环输出**（连 `XAGR ring armed` 都没有）

反汇编 LK（`lk_a.img` 剥掉 512 字节 mkimg 头，基址 `0x50f00000`）可知该地址在
`platform_halt()` 的 shutdown 回调循环里，即 CPU 最终回到了 LK 的 HALT 路径。
XAGR 环在 `setup_arch()` 开头武装，环里一个字节都没有，说明内核死在此之前。

**根因**：`CONFIG_RUST=y`（GKI defconfig 默认）给内核带来了 `-Zsanitizer=kcfi`、
`CONFIG_CFI_ICALL_NORMALIZE_INTEGERS=y`、`CONFIG_EXTENDED_MODVERSIONS=y`。
把两个内核内嵌的 `.config`（`IKCFG_ST`）直接 diff，这三项是**唯一的实质差异**；
能启动的 v8 内核没有 Rust。

**修复**：`xaga_bringup.config` 末尾追加

```
# CONFIG_RUST is not set
# CONFIG_CFI_ICALL_NORMALIZE_INTEGERS is not set
# CONFIG_EXTENDED_MODVERSIONS is not set
```

重编后 Image 为 **39,131,648 B，与 v8 字节数完全相同**；vmlinux 中 0 个 Rust 符号。

**未解**：Rust 内核为什么会在 `setup_arch` 之前死，没有定位到具体指令。如果以后
需要保留 GKI 的 Rust 支持，需要单独调查（怀疑 MTK ATF/LK 对 KCFI 或
`EXTENDED_MODVERSIONS` 符号表有要求）。

### 3. init 第一阶段 panic：`Attempted to kill init`

**现象**：内核完整启动到 `Run /init`，随后

```
init: Unable to open /lib/modules, skipping module loading.
init: [libfs_mgr]ReadFstabFromDt(): failed to read fstab from dt
init: [libfs_mgr]ReadDefaultFstab(): failed to find device default fstab
init: Failed to mount required partitions early ...
Kernel panic - not syncing: Attempted to kill init! exitcode=0x00007f00
```

**根因**：我错把 `v8-audio/vendor_boot.img` 的 ramdisk 当成"完整骨架"来重打
vendor_boot。解包对比：

| | v8-audio ramdisk | v9（驱动补齐）ramdisk |
|---|---|---|
| 顶层项 | 19 个 | 47 个 |
| 根目录 `/init` | **没有** | `init -> /system/bin/init` |
| `/bin` `/etc` 链接 | 没有 | 有 |
| `.ko` | 211 | 319 |

v8-audio 那个 ramdisk 依赖**带 KernelSU 的旧内核**（内核内置 `ksuinit`，再
`exec init.real`），不是独立完整的。换到无 KSU 的内核后 ramdisk 里找不到 `/init`，
init 起不来。

**修复**：直接使用 v9（`xaga-驱动补齐-成品/vendor_boot.img`）的 vendor_boot。
它的 DTB 与本次新编的 `xiaomi_mt6895_common.dtb` **逐字节相同**，不需要改动。

## 日志读取方法（无需串口）

- **expdb 分区**（128 MiB）：LK 的 PL_LOG_STORE 把 preloader/LK 日志按 64 KiB 槽位
  存在 `0x07e00000`–`0x08000000`，每个槽位**整 64 KiB 都有数据**（不要只读前 4 KiB）。
  ATF（BL31）日志嵌在 LK 日志末尾，`watch dog timeout` / `cpu(0) pc:` 在那里。
- **XAGR 环**：头在 expdb `0x07e9c000`（magic `XAGR`），文本在 `+0x2000`。
  LK 只恢复 DRAM `log_store`（`0x7ffbf000`）最后一次 WDT 前的内容，所以
  **环里的内核日志可能是上一次启动的**，先核对 `Linux version` / 编译时间再下结论。
- **ramoops**：`console-ramoops-0`，256 KiB ring，只能覆盖关机前几秒；内核
  `pstore: backend (ramoops) writing error (-28)` 说明写满了。
- **`fastboot flash` 记录**：LK 会把 `fastboot:[cmd:flash:]-[arg:boot_a]` 和
  `download_size` 写进 expdb，可以据此确认设备上实际刷入了什么。

## 可复现的打包流程

```bash
export CLANG=/usr/lib/llvm-22 PATH=/usr/lib/llvm-22/bin:$PATH

# 1) 内核 + 厂商模块
./scripts/build.sh defconfig
./scripts/build.sh kernel
./scripts/build.sh vendor

# 2) boot.img：stock 壳 + 只换 kernel slot
gzip -9 -n -c out/arch/arm64/boot/Image > /tmp/Image.gz
python3 - <<'PY'
import struct
s = bytearray(open('/home/bkaneko/6.12/stock/boot_a.img', 'rb').read())
k = open('/tmp/Image.gz', 'rb').read()
pg, ks = 4096, struct.unpack_from('<I', s, 8)[0]
assert len(k) <= ks
s[pg:pg+ks] = k + b'\0' * (ks - len(k))
open('/tmp/boot_splice.img', 'wb').write(s)
PY

# 3) vendor_boot.img：以 v9 ramdisk 为骨架，只换 lib/modules
./scripts/refresh-pool.sh && ./scripts/pack-all.sh layers
MODULES_LIST=out/images/layers/stage1.files ./scripts/pack-vendor-boot.sh

# 4) 刷机（AVB 未签名）
fastboot --disable-verification --disable-verity flash vbmeta <stock vbmeta.img>
fastboot flash boot /tmp/boot_splice.img
fastboot flash vendor_boot out/images/vendor_boot.img
fastboot flash dtbo out/images/dtbo.img
```

`../stock/vboot/stock_rd` 是 v9 vendor_boot 的解包目录（1019 个文件，319 个 `.ko`），
`../stock/vboot/README-来源.md` 记录了它的来历。`pack-vendor-boot.sh` 默认从那里取骨架。

## 硬规则

1. **`boot.img` 必须用 stock 壳**，不能 mkbootimg 从零打包（卡点 1）。
2. **`CONFIG_RUST` 保持关闭**，直到 Rust 内核早期失联的原因被定位（卡点 2）。
3. **`vendor_boot` 骨架必须是独立完整的 ramdisk**（有 `/init` 链接），不要从
   依赖 KernelSU 内核的镜像里取（卡点 3）。
4. 读 expdb 时，先确认日志属于哪次启动、哪个内核。
