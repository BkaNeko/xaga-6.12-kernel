# docs 文档索引

本目录记录 xaga（Redmi Note 11T Pro / MT6895）内核 5.10 → 6.12 的移植过程、结论与坑位。
文档按编号顺序演进：**编号即阅读顺序**，每条结论都尽量带可复现的验证方式。

返回：[`README.md`](../README.md) · [`CONTRIBUTING.md`](../CONTRIBUTING.md) · [`LICENSE`](../LICENSE) · [`NOTICE`](../NOTICE)

## 文档一览

| 编号 | 文档 | 一句话摘要 | 状态 |
|---|---|---|---|
| 13 | [`13-hardware-boot-fixes.md`](13-hardware-boot-fixes.md) | 依据真机 ramoops 修复 DSI/PMIF/UFS，并恢复真实 SCMI 传输。 | 代码与构建验证；真机待复测 |
| 15 | [`15-real-device-boot.md`](15-real-device-boot.md) | 真机开机通过：stock 壳 boot.img、关闭 Rust、v9 vendor_boot 骨架；expdb / XAGR 读法。 | **真机 boot_completed=1** |
| 01 | [`01-plan.md`](01-plan.md) | 迁移总体计划：范围划分（内核 / 厂商模块 / 设备树 / 配置）、阶段目标与验收标准、任务拆分与优先级。 | **待补充**（文件尚未提交） |
| 02 | [`02-dt-port.md`](02-dt-port.md) | 设备树移植记录：为什么用"基座 dtb + xaga.dtbo 覆盖层"、新增了哪些 dtsi、4 类关键问题（基座选择 / 覆盖层化 / 缺失节点补回 / include 顺序）以及驱动缺口清单。 | 已完成，随进展更新 |
| 03 | [`03-build.md`](03-build.md) | 构建接线：`scripts/build.sh` 各目标与产物布局、10 个关键接线点（`KCONFIG_EXT_PREFIX`、`DEVICE_MODULES_*`、`MTK_PLATFORM`、vendor include、符号表两遍等）、基线编译状态与显示模块遗留问题。 | 已完成，随进展更新 |
| 04 | [`04-config-audit.md`](04-config-audit.md) | 配置审计：5.10 → 6.12 符号映射结果、`unmapped.txt` 逐项决断（改名 / 待驱动 / 删除）、`=y` vs `=m` 的 GKI 合规性检查。 | 计划中（其他同事负责） |
| 05 | [`05-dts-matrix.md`](05-dts-matrix.md) | 设备树矩阵：每个 dtsi 覆盖哪块硬件、与 5.10 源文件的对应关系、节点 / 属性级别的一致性核对表。 | 计划中（其他同事负责） |
| 06 | [`06-external-modules.md`](06-external-modules.md) | 外部模块接入：`vendor/mediatek/kernel_modules/`（connectivity / connfem / gpu / mtkcam / fpsgo / met_drv 等）如何并入构建与 `vendor_dlkm`。 | 计划中（其他同事负责） |
| 07 | [`07-kmi.md`](07-kmi.md) | KMI gen5 与 GKI 合规：ABI 白名单 / 符号导出、模块签名、`vendor_boot` 与 `vendor_dlkm` 的分拣边界。 | 计划中（其他同事负责） |

> 04–07 目前只有约定编号与主题，文件由对应负责同事新增；编号与文件名请保持一致，
> 这样交叉引用（README、CONTRIBUTING、其它文档）不会失效。

## 阅读顺序建议

**第一次接触这个项目（想跑起来）**

1. [`../README.md`](../README.md)：硬件、来源、快速开始；
2. `03-build.md`：构建目标、顺序依赖与产物在哪；
3. `02-dt-port.md`：设备树怎么搭的、为什么是覆盖层（跑 `dtb` 目标前必读）。

**想做设备树 / 板级适配**

1. `02-dt-port.md`（分层模型与新增文件）→
2. `05-dts-matrix.md`（硬件 ↔ 文件对应，定位要改哪个 dtsi）→
3. `03-build.md`（`dtb` / `check-dtb.sh` 验证方式）。

**想接驱动 / 修模块编译**

1. `03-build.md`（接线点与符号表机制，先看第 2 节 10 条）→
2. `07-kmi.md`（KMI 与模块边界）→
3. `06-external-modules.md`（外部模块怎么并进来）→
4. `04-config-audit.md`（`Kconfig` 符号从哪来、为什么某些符号不存在）。

**想接手整体推进 / 排期**

1. `01-plan.md`（总计划与验收标准）→
2. `02-dt-port.md` 第 5 节 + `03-build.md` 末节（当前缺口清单）→
3. `04`–`07` 按当前优先级选读。

## 维护约定

- 一份文档一个主题，编号只增不改；新增文档请同步更新本索引的表与阅读顺序。
- 结论要写**依据**（命令、输出、文件路径），不要只写"已验证"。
- 未验证的内容请明确标注（例如"构建通过、未开机验证"），与 README 的状态声明保持一致。
- 上游文件的改动一律记到 `scripts/patches/`，文档只描述"为什么"和"怎么验证"，
  不复制补丁内容（详见 [`CONTRIBUTING.md`](../CONTRIBUTING.md) 第 2 节）。
