# 刷机说明（xaga / Redmi Note 11T Pro）

数据来源：原机固件 `xaga_images_OS2.0.12.0.ULOCNXM_14.0`（Android 12，MT6895 工程）。

## 1. 实测分区表（来自 `MT6895_Android_scatter.txt`）

| 分区 | 大小 | 说明 |
|---|---|---|
| `boot_a` / `boot_b` | 64 MiB | **物理分区**，放 GKI 内核 + GKI ramdisk |
| `vendor_boot_a` / `vendor_boot_b` | 64 MiB | **物理分区**，放厂商 ramdisk（第一阶段模块）+ dtb |
| `dtbo_a` / `dtbo_b` | 32 MiB | **物理分区**，放设备树覆盖层 |
| `vbmeta_a` / `vbmeta_b` | 8 MiB | AVB 校验 |
| `super` | 9,126,805,504 B（8.5 GiB） | **动态分区**，`virtual_ab_device`（metadata 10.2） |
| └ `vendor_dlkm_a` | **37,960 扇区 = 19,435,520 B（18.5 MiB）** | 第二阶段模块，**在 super 里** |
| └ `vendor_a` | 3,941,840 扇区 ≈ 1.88 GiB | |
| └ `system_a` / `product_a` / `system_ext_a` | 约 0.75 / 4.15 / 0.62 GiB | |
| └ `odm_a` / `odm_dlkm_a` / `mi_ext_a` | 17 / 0.33 / 0.14 MiB | |
| `expdb` | 128 MiB | **LK 日志恢复区（本移植的抓日志落点）** |
| `md1img_a/b` | 200 MiB ×2 | modem |
| `userdata` / `cust` | 3 GiB / 2 GiB | |

其它可用镜像（原厂）：`super.img`（sparse）、`boot.img`、`dtbo.img`、`vbmeta.img`、`vbmeta_system.img`、`lk.img`、`preloader_xaga.bin`、`md1img.img`、`tee/gz/scp/sspm/mcupm/mvpu` 等。

## 2. 我们产出的镜像与容量对照（实测）

| 镜像 | 大小 | 分区 | 余量 |
|---|---|---|---|
| `boot.img`（v4，Image.gz 13.5 MB + 原厂 GKI ramdisk 1.38 MB） | 14,925,824 B | 64 MiB | OK |
| `vendor_boot.img`（v4，厂商 ramdisk 776 KB + dtb 336 KB） | 1,122,304 B | 64 MiB | OK |
| `vendor_dlkm.img`（**erofs lz4hc**，111 个模块） | 9,179,136 B | 18.5 MiB | OK |
| `dtbo.img`（1 个 dt entry，`xaga.dtbo`） | 86,519 B | 32 MiB | OK |

> `vendor_dlkm` 用 **erofs**（ext4 版 26 MB 会超 18.5 MiB 上限），`pack.sh` 里 `FS_TYPE=erofs`。

## 3. 重新打包命令（可复现）

```bash
cd xaga_kernel_6.12
gzip -9 -c out/arch/arm64/boot/Image > out/arch/arm64/boot/Image.gz   # 与原厂一致：gzip

KERNEL_IMAGE=$PWD/out/arch/arm64/boot/Image.gz \
BOOT_RAMDISK=<原厂 GKI ramdisk，从 stock boot.img 解出> \
FS_TYPE=erofs \
CMDLINE="" \
VENDOR_CMDLINE="bootopt=64S3,32N2,64N2 androidboot.hardware=mt6895 \
  earlycon=uart8250,mmio32,0x11001000 console=ttyS0,921600n8" \
./scripts/pack.sh all
```

原厂 GKI ramdisk 提取（已做一次，存于 `../stock/gki_ramdisk.lz4`，1,380,091 B，LZ4）：
```bash
unpack_bootimg --boot_img boot.img --out stock/boot    # ramdisk 即 GKI 第一阶段 ramdisk
```

## 4. 刷入（fastbootd）

```bash
adb reboot fastboot        # 或关机后 音量- + 电源 进 bootloader
fastboot devices

# AVB 未签名 → 必须关闭校验（unlocked 前提）
fastboot --disable-verification --disable-verity flash vbmeta  stock/vbmeta.img

fastboot flash boot          out/images/boot.img
fastboot flash vendor_boot    out/images/vendor_boot.img
fastboot flash dtbo          out/images/dtbo.img

# vendor_dlkm 在 super 里 → 必须在 fastbootd 里刷
fastboot reboot fastboot
fastboot flash vendor_dlkm   out/images/vendor_dlkm.img
fastboot reboot
```

## 5. 抓日志（无需串口）

本移植已集成 **LK 抓日志链路**（`docs/lk-log-patches/`）：内核把 printk 镜像进 DRAM `log_store` 保留区（`0x7ffbf000`，256 KB），
LK 每次启动把它恢复到 **expdb** 分区。挂死/WDT 重启后的日志尾部也能拿到。

读取：
```bash
adb shell su -c 'dd if=/dev/block/by-name/expdb of=/sdcard/expdb.bin'   # 或在 LK/TWRP 里 dump expdb
strings expdb.bin | grep -A200 "XAGR ring armed"
# 健康检查：环内有周期性 MIRROR:n 心跳
```
串口（如果有）：`VENDOR_CMDLINE` 已带 `earlycon=uart8250,mmio32,0x11001000 console=ttyS0,921600n8`。

## 6. 已知限制

1. **系统镜像仍是 Android 12**：更换 6.12 内核后，vendor/lib/modules 与 HAL 均不匹配，能进 adb 但大概率起不到 UI；要完整可用需配套 Android 16 GKI 用户空间。
2. **AVB 未签名**：必须 `--disable-verification`；正式发布需自签 vbmeta 或走 AVB 流程。
3. **vendor_dlkm 上限 18.5 MiB**：后续模块增多需修剪（当前 erofs 9.2 MiB 有余量）。
4. `boot.img` 的 `signature_size = 0`（原厂是 4096）；MTK LK 在 unlocked 下可接受。
