# 原厂固件参照（xaga_images_OS2.0.12.0.ULOCNXM_14.0）

| 文件 | 内容 |
|---|---|
| `vendor_dlkm-modules.txt` | 原厂 `vendor_dlkm_a`（EROFS，19,435,520 B）里的 222 个 `.ko` 清单 |
| `partition-table.txt` | 关键分区与尺寸（见 `docs/09-flashing.md` 表） |

要点（实测）：
- `vendor_dlkm` 在 **super** 里（`virtual_ab_device`），容量 **18.5 MiB**，文件系统 **EROFS**
- `boot_a/b`、`vendor_boot_a/b` 各 64 MiB；`dtbo_a/b` 32 MiB；均为物理分区
- 原厂 `boot.img`：header v4，kernel **gzip**，ramdisk 1,380,091 B（GKI 第一阶段），signature 4096
- 原厂厂商模块目录结构：扁平 `lib/modules/*.ko` + `modules.load/.dep/.alias/.softdep`（与本仓 `pack.sh` 一致）
- 原厂清单里有 `nvt36672c.ko`（与我们的触摸驱动同名 ✓）、`haptic.ko`、`xiaomi_touch.ko`、`mtk-lpm*.ko` 等
