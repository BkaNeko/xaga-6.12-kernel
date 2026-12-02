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
5. **ramdisk 尾部 `TRAILER!!!` 后面那 4 字节不是 MTK 字段**：官方 `00 01 00 b7` 是 LZ4 block 的
   `offset(01 00)+matchlen扩展(b7)`（`00` 是 TRAILER 的 NUL，被并入字面量）；我们重打后的
   `36 53 ff 35` 同样是 LZ4 语法（offset=0x5336 + matchlen 扩展 `ff 35`）。解压结果等价，
   **不用抄、也不要"修"**。取证过程见 `docs/04-packaging.md` §3。
6. **「patch vrt 偏移 43,077,632 处 4 字节 = 42,741,855」= vendor_boot v4 的
   `vendor_ramdisk_table_entry[0].size`**。该偏移＝`round_up(header)+round_up(ramdisk)+round_up(dtb)`
   （用当时尺寸复算：4096 + 42,745,856 + 327,680 = 43,077,632）；字段必须写**实测 LZ4 帧长**
   （42,741,855），不能写页对齐长度或旧值，否则 LK 按错长度解压。现在由
   `scripts/vrt-check.py` 按公式复算并在打包后自动核对（`--fix` 可修正），见 `docs/04-packaging.md` §4。

## 当前状态

- 打包已换成统一入口 `./scripts/pack-all.sh`（两层模块 + 符号闭包护栏 + vrt 自检 + 容量对照）
- 镜像（最近一次实跑）：`boot.img` 14,925,824 B（22.2% of 64MiB）/ `vendor_boot.img` 30,875,648 B
  （46.0%，第一阶段 **62** 个模块）/ `vendor_dlkm.img` 10,108,928 B（52.0% of 18.5MiB，第二阶段
  **161** 个模块，EROFS）/ `dtbo.img` 86,519 B
- 模块池 315 → 发布 223，不发布 92（黑名单 24 / 测试 12 / 符号不闭合 57，逐条见
  `out/images/layers/excluded.txt`）
- 最近一次上机：**已无 panic**，`Freeing unused kernel image` 出现（内核已交棒 init），但 adb 未起
- 待确认：设备当前屏幕/指示灯状态；需要新 expdb 判断卡在哪个驱动 probe

## 待办（按优先级）

1. UFS 块设备始终未出现（`scsi host` 未见）→ 若 init 仍等不到分区，需查 `ufs-mediatek` 模块加载结果与 UFS PHY 时钟
2. `arm-scmi: failed to setup channel for protocol:0x10`（tinysys SCMI 通道）
3. 显示链：`mediatek-drm` 缺 105 个符号（cmdq/mml/mminfra 链）、`nt36672c` 缺 `mi_disp_register_client`
   → 两者当前都不在任何镜像里；补齐 cmdq/mml/mminfra 的符号导出后会自动进闭包

## 迭代记录（上机实测）

| 轮次 | 现象 | 根因 | 处置 |
|---|---|---|---|
| A | expdb 无内核日志 | vendor_boot header 参数与原厂不符 | 以原厂 vendor_boot 为骨架重打包 |
| B | LK panic `[VCP] Invalid size from dts` | DT 缺 `vcp_sramSize`/`vcp_dramSize` | DT 补属性 |
| C | LK 解析 dtb 失败 | dtb 槽位需 dt_table 而非裸 FDT | `mkdtimg create` 包一层 |
| D | `LoadWithAliases was unable to load netfs` | 打包时删了 `modules.dep`/`modules.alias` | 自研依赖图生成 dep/alias |
| E | `Attempted to kill init`（`mtk_smi_dbg` 缺 `mtk_emidbg_dump`） | init 对任何 insmod 失败都致命 | `select-modules.py` 求符号闭包 |
| F | `SError Interrupt … [bus_tracer_v1]` | 调试追踪模块访问本机不存在的寄存器 | 黑名单剔除 bus_tracer/wla/met 等 |
| G | `Attempted to kill init`（`cam_qos_4` init 失败） | 其它平台的相机 QoS 模块 | 黑名单剔除其它平台模块 |
| H | `mtk_mminfra_util: Unknown symbol vcp_cmd_ex` | 白名单把依赖的 `vcp_status` 滤掉，但依赖方还在 | **先白名单、再对筛选后集合重算闭包** |
| I | `pinctrl-mt6895` 被闭包剔除 | 它依赖公共模块 `pinctrl-mtk-v2`（paris/common-v2），白名单漏了 | 白名单补 `pinctrl-mtk-v2` |

### 两条硬规则（后续加模块必须遵守）

1. **`modules.load` 里每一个模块都必须能成功加载**：Android init 对任意一次 insmod 失败都会退出，
   直接导致 `Kernel panic - Attempted to kill init`。所以发布集 = 白名单 ∩ 符号可加载闭包。
2. **白名单与闭包必须按顺序算**：先按白名单选候选，再在候选集内求闭包；否则会出现
   "依赖被白名单滤掉、依赖方还在" → Unknown symbol（第 H 轮）。

### 当前发布集（两层，`./scripts/pack-all.sh layers` 自动算）

- **第一阶段 62 个**（进 vendor_boot ramdisk）：clk-*(11 子域 + clk-common/fmeter) + hwccf、
  pinctrl-mt6895 + pinctrl-mtk-v2、ufs-mediatek-mod + phy-mtk-ufs + cqhci + blocktag + rpmb(+core)、
  spmi-mtk-pmif + mtk-pmic-wrap + mtk-pmic-keys、i2c/spi-mt65xx、8250_mtk + mtk-uart-apdma、
  mtk_dramc / mtk-dvfsrc / mtk-emi / mtk-emibus-icc / mtk-icc-core / mtk_iommu / mtk-smi、
  mtk_tinysys_ipi / mtk-mbox / mtk_rpmsg_mbox、aee_aed/aee_rs、mtk_wdt/mtk-socinfo、
  mtu3 + phy-mtk-tphy/xsphy/generic + usbserial/usbnet/mii、tcpc_*/tcpci/charger_class/
  mtk_charger_algorithm_class/pd_dbg/ufcs、mt6315-regulator/rt6160-regulator
- **第二阶段 161 个**（进 vendor_dlkm，EROFS）：display/touch/camera/sensor/audio/video/
  connectivity/trusty/zram 等其余全部（闭包可用「内核 + 第一阶段导出符号 + 自身」）
- 白名单见 `scripts/modules-stage1.txt`，黑名单 `scripts/modules-deny.txt`，
  未发布原因逐条在 `out/images/layers/excluded.txt`

## UFS 专项（关键）

**现象**：内核起来了、模块全加载成功，但 `scsi host` 从未出现 → init 等不到分区 → 退出 → panic。

**根因**：我们最初发的是**内核树 mainline 版** `ufs-mediatek.ko`。mainline 驱动不处理
"LK 已初始化 UFS" 的交接流程，probe 静默失败。**MT6895 必须用厂商版**（与 baseline 同一份实现：
`ufs-mediatek.c` + btag/rpmb/mimic/sysfs）。

**处理**（dm 树 `drivers/ufs/Makefile` 的规则被 OSS 注释）：
```
obj-$(CONFIG_DEVICE_MODULES_SCSI_UFS_MEDIATEK) += ufs-mediatek-mod.o
ufs-mediatek-mod-y := ufs-mediatek.o ufs-mediatek-sysfs.o ufs-mediatek-mimic.o ufs-mediatek-mbrain.o
ufs-mediatek-mod-y += ufs-mediatek-dbg.o          # dbg 直接并入主模块，避免跨模块符号依赖
ufs-mediatek-mod-$(CONFIG_MTK_BLOCK_IO_TRACER) += ufs-mediatek-btag.o
ufs-mediatek-mod-$(CONFIG_MTK_RPMB) += ufs-mediatek-rpmb.o ufs-mediatek-ise-dummy.o
```
依赖链同时补齐：`blocktag`（`mtk_btag_ufs_*`，含 blocktag-fuse-trace.o）、`rpmb`（`core.c`→`rpmb.ko`，
导出 `rpmb_mtk_dev_register`）。并**禁用 mainline 版**（同名 compatible 会抢占）。

源码级最小改动（均带 `XAGA-PORT` 注释）：
- `ufs-mediatek.c` / `ufs-mediatek-dbg.c`：去掉 `mt_irq_dump_status()`、`mrdump_mini_add_extra_file()`、
  `mrdump_set_extra_dump()`（这些符号在本内核未导出，且仅用于崩溃转储/中断调试打印）
- `ufs-mediatek-dbg.c`：去掉独立 `module_init/module_exit`（并入主模块后重复定义）
- `blocktag-core.c`：同样去掉 `mrdump_set_extra_dump()` 两处

## 发布集演进

312 → 258（符号闭包）→ 253（剔调试模块）→ 237（剔其它平台）→ 66（白名单）→ 61 → **64**
（白名单 ∩ 闭包，含厂商 UFS 链）
