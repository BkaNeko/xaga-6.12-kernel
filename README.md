# xaga Kernel 6.12 (Redmi Note 11T Pro / MT6895)

小米 Redmi Note 11T Pro（代号 **xaga**，SoC **MT6895 / 天玑8100**）的 Linux **6.12** 内核移植。

- 内核主体：Linux 6.12.38，基线与参考源为小米 K90 Max（prague / MT6993）开源 6.12 树
  （`MiCode/Xiaomi_Kernel_OpenSource`、`MiCode/MTK_kernel_device_modules`、`MiCode/MTK_kernel_modules` 的 `bsp-prague-w-oss` 分支）
- 迁移来源：xaga 的 5.10.269 基线（`XagaForge/android_kernel_xiaomi_mt6895`）
- 目标形态：Android GKI + vendor_dlkm 模块化，可刷 boot/dtbo

## 仓库结构

| 目录 | 内容 |
|---|---|
| `kernel-6.12/` | 内核主体（GKI core，来自 prague 6.12.38） |
| `kernel_device_modules-6.12/` | MTK 厂商设备模块；**xaga 设备树在此** `arch/arm64/boot/dts/mediatek/` |
| `vendor/mediatek/kernel_modules/` | 外部内核模块（connectivity / gpu / mtkcam / fpsgo 等） |
| `scripts/` | 构建脚本与移植补丁 |
| `docs/` | 移植记录 |

## 构建

依赖 AOSP clang `r536225`（`prebuilts/clang/host/linux-x86/clang-r536225`），可用 `CLANG=<path>` 覆盖。

```bash
./scripts/build.sh defconfig     # gki_defconfig + mgk_64_k612_defconfig + overlay 合成
./scripts/build.sh build         # Image + modules
./scripts/dtb.sh all             # 基座 dtb + xaga.dtbo（6.12 的 vendor dts 未接入 kbuild）
./scripts/check-dtb.sh           # 设备树符号/fixup 校验 + fdtoverlay 试叠加
```

产物在 `<repo>/../out`（内核）与 `<repo>/../out/dtb`（设备树）。

## 端口状态

见 `docs/`。当前阶段：设备树移植。
