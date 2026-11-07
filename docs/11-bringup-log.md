# Bring-up 实录（上机迭代）

## 已定位并修复的 5 个真实卡点（每个都曾在真机复现）

| # | 现象 | 根因 | 修复 |
|---|---|---|---|
| 1 | expdb 无任何内核日志，设备停在 fastboot | vendor_boot 的 **header 参数与原厂不一致**（page 4096 / kernel 0x40000000 / ramdisk 0x66f00000 / tags+dtb 0x47c80000） | `scripts/pack-vendor-boot.sh` 以**原厂 vendor_boot 为骨架**重打包，参数逐项对齐 |
| 2 | LK panic: `[VCP] Invalid size from dts sram_size=0, resv_dram_size=0` | 我们的 DTB 缺 `vcp_sramSize`/`vcp_dramSize`（LK 用它们做 VCP 内存预留） | DT 补 `vcp_sramSize=<0x40000>`、`vcp_dramSize=<0x800000>`（取自原厂 DTB） |
| 3 | LK 解析 dtb 失败 | 原厂 vendor_boot 的 dtb 槽位是 **dt_table（`d7b7ab1e`）**，不是裸 FDT | `mkdtimg.py create` 先包成 dt_table 再放进去 |
| 4 | `init: LoadWithAliases was unable to load netfs` → 后续模块全不加载 | 打包时删掉了 `modules.dep` / `modules.alias`（depmod 因厂商栈循环依赖直接退出） | 自研 `gen-modules-load.py`：从 .ko 的导出/未定义符号建依赖图，生成 load/dep/alias |
| 5 | `Kernel panic - Attempted to kill init`（exitcode 0x7f00） | **init 加载任意一个模块失败就会退出 → 内核 panic**（`mtk_smi_dbg` 缺 `mtk_emidbg_dump` 就触发） | `select-modules.py` 求**符号可加载闭包**（254→258/314），ramdisk 只放闭合子集 |

## 关键认知

1. **console=ttynull + 无串口** 时，唯一可用的观测通道是 `docs/lk-log-patches/` 的 XAGR 环（printk → log_store → LK 恢复到 expdb）。已确认可用：能读到 `XAGR ring armed`、`Machine model: MT6895Z/TCZA`、`6.12.38-4k`。
2. **真机 LK 是二进制**，它从 DTB 读的私有属性名与我们 5.10 DT 不完全一致 —— 这类问题只能靠 expdb 里的 LK/内核日志定位。
3. **模块发布必须是符号闭合子集**：因为 Android init 对任何一次 insmod 失败都是致命的。
4. 原厂 ramdisk（88MB 解开 / 42.7MB lz4 legacy）里除模块外还有 48MB 的 init 环境（`first_stage_ramdisk/fstab.mt6895`、`init*.rc`、`bin/` 等），**不能丢**；我们只替换 `lib/modules`。

## 当前状态

- 镜像：`boot.img` 14.9MB / `vendor_boot.img` 37.3MB（258 个自洽模块）/ `dtbo.img` 86.5KB / `vendor_dlkm.img` 11.3MB
- 最近一次上机：**已无 panic**，`Freeing unused kernel image` 出现（内核已交棒 init），但 adb 未起
- 待确认：设备当前屏幕/指示灯状态；需要新 expdb 判断卡在哪个驱动 probe

## 待办（按优先级）

1. UFS 块设备始终未出现（`scsi host` 未见）→ 若 init 仍等不到分区，需查 `ufs-mediatek` 模块加载结果与 UFS PHY 时钟
2. `arm-scmi: failed to setup channel for protocol:0x10`（tinysys SCMI 通道）
3. 显示链（`mediatek-drm` 仍缺 `get_scmi_tinysys_info` 等 20 个符号，未进闭包）
