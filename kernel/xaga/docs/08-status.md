# 项目状态总览（xaga 6.12 移植）

更新时间：2026-12-02。

> **真机已开机**：`sys.boot_completed=1`，317 个模块加载，显示 / 触摸 / 基带 / Wi-Fi 均可用。
> 过程、三个卡点与可复现流程见 [`15-real-device-boot.md`](15-real-device-boot.md)。

## 1. 已完成（有产物/有验证）

| 模块 | 状态 | 证据 |
|---|---|---|
| 仓库与工作区 | 完成 | `xaga_kernel_6.12/`，3 个提交，内核+模块同仓不同顶层目录 |
| 基线导入 | 完成 | 内核 6.12.38（prague）+ device_modules + kernel_modules，共 3.0G |
| 构建接线 | 完成 | `scripts/build.sh`（env/wire-check/defconfig/kernel/vendor/install/dtb/clean），`wire-check` 全绿 |
| 配置合成 | 完成 | gki_defconfig → mgk_64_k612 + mt6895_overlay + xaga + sign + bringup → olddefconfig → **syncconfig**（关键：auto.conf 必须同步） |
| 内核 Image | 完成 | Clang 22.1.8，`out/arch/arm64/boot/Image` 39,131,648 B（无 Rust），内核模块 164 个 `.ko`，0 错误 |
| 设备树 | 完成 | 基座 `xiaomi_mt6895_common.dtb` + 覆盖层 `xaga.dtbo`；72 个引用/0 未解析；fdtoverlay 叠加成功 |
| 触摸驱动 | 完成 | Novatek NT36672E SPI 移植，`nt36672c.ko` 954KB，0 error/0 warning |
| 配置审计 | 完成 | 25 个符号关闭（DP 6 / USB3-XHCI 10 / LPM 9），45 项开机能力核对，见 `docs/04-config-audit.md` |
| 外部模块接线 | 部分 | `scripts/build-extmodules.sh`；connfem / wlan_page_pool / hbt 已出 `.ko`；其余等 DM 侧符号 |
| KMI 审计 | 完成 | `docs/07-kmi-audit.md` + `scripts/kmi-check.py`；仅 2 条建议追加符号 |
| 打包管线 | 完成 | `scripts/pack.sh`：boot(v4) / vendor_boot(v4) / vendor_dlkm(ext4|erofs) / dtbo；**boot.img 须用 stock 壳 splice，vendor_boot 须以 v9 ramdisk 为骨架**（`../stock/vboot/stock_rd`） |
| **真机启动** | **完成** | 2026-12-02 开机到 Android 桌面，详见 `docs/15-real-device-boot.md` |

## 2. 进行中

| 事项 | 负责人 | 说明 |
|---|---|---|
| 显示模块 `mediatek-drm.ko` | display-port | OSS 把显示构建规则整段注释，已恢复（补丁 08）；剩余 `mtk_drm_drv.c` 等 5.10→6.12 API 适配 |
| 设备树↔驱动矩阵 | dts-matrix | 逐节点核对驱动齐备度，输出必移植清单 |

## 3. 已知缺口（阻塞开机或功能）

| # | 缺口 | 影响 | 处理方向 |
|---|---|---|---|
| 1 | 显示模块未编完（内部符号 `mi_disp_*` 未导出） | 触摸/LCM 面板模块 modpost 不过；无显示 | display-port 进行中 |
| 2 | eMMC/SD 驱动：`common-mmc-v2` 仅被注释掉的 `mtk-mmc.o` 支持 | SD 卡不可用（不阻塞 UFS 启动） | 恢复 `drivers/mmc/host/Makefile` 的 obj 行 |
| 3 | typec mux 框架缺失（OSS 没发 `drivers/usb/typec/mux`） | typec_mux_switch 节点无驱动 | 从 5.10 移植或放弃该节点 |
| 4 | ~~GKI 第一阶段 ramdisk 缺失~~ | 已解决：`boot.img` 用 stock `boot_a.img` 做壳，ramdisk 保持原厂 | 见 `15-real-device-boot.md` 卡点 1 |
| 5 | AVB/vbmeta 未接 | 需 `fastboot --disable-verification --disable-verity` | 待分区表/签名方案 |
| 6 | stock xaga 是 Android 12，无 vendor_dlkm 分区 | 需重分区才能放 vendor_dlkm | 决策项 |
| 7 | connectivity/GPU/mtkcam 模块未全编 | 本仓库产物不含 wlan/bt/mali；真机目前用 v9 vendor_boot ramdisk 里已编好的 319 个 `.ko` | 接入 `vendor/mediatek/kernel_modules/` 外部模块树 |
| 8 | `CONFIG_RUST=y` 的内核在真机上 `setup_arch` 前失联 | 无法保留 GKI Rust 支持 | 已关闭 Rust；根因待查，见 `15-real-device-boot.md` 卡点 2 |
| 9 | 音频栈未起 | `/proc/asound/cards` 为空 | 见 v8-audio 系列记录 |

## 4. 刷机前置条件（需用户准备/确认）

1. **GKI ramdisk**：需要一份含 `/init` 的 GKI 通用 ramdisk（Android 16 / KMI gen5），用于 `boot.img`。
2. **vendor_boot / vendor_dlkm cmdsline 与分区信息**：从 stock 固件解析（`unpack_bootimg`、分区表）。
3. **解锁 BL + 关闭 AVB 校验**。
4. **调试通道**：建议 LK 侧加 `earlycon=uart8250,mmio32,0x11001000 console=ttyS0,921600n8`；同时确认 `pstore/ramoops`（6.12 dts 无 ramoops 节点，需补或走 mrdump）。

## 5. 复现命令

```bash
cd xaga_kernel_6.12
./scripts/build.sh wire-check          # 接线自检
./scripts/build.sh defconfig           # 生成配置（内含 syncconfig）
./scripts/build.sh kernel              # Image + 内核模块
./scripts/build.sh vendor              # 厂商模块（内部两遍）
./scripts/build.sh install             # 模块分拣到 staging
./scripts/dtb.sh all                   # 基座 dtb + xaga.dtbo
./scripts/check-dtb.sh                 # 设备树符号校验
./scripts/pack.sh all                  # 打 4 个镜像
./scripts/build-extmodules.sh          # 外部模块（connectivity 等）
python3 scripts/kmi-check.py --symvers out/Module.symvers \
  --ko-dir kernel/kernel_device_modules-6.12 --kmi-list kernel/gki/aarch64/symbols/mtk
```
