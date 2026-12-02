# 已移植模块的驱动侧修正（2026-11-29）

本轮按“保持原内核 ABI，在驱动内适配”的约束修正
`feature/driver-coverage` 的移植产物。工作放在独立分支
`fix/driver-coverage-no-core-changes`。

## 内核边界

撤销该批移植给 `kernel/` 引入的 12 个文件改动，包括：

- `media_device` 私有字段、V4L2/media trace hooks 和 pipeline 新导出。
- `close_fd_if_file()` 新增核心实现及声明。

修正后的 `kernel/` 与已用基线
`3c31a43268688b6f3621b9e331095d31386dfb48` 完全相同。
编译该基线仅用于获得匹配的符号表，没有替换手机内核。

## 驱动修正

- 相机：把旧 HAL 的 request tail、sensor control ID 和格式说明转换放在
  ISP 自己的 ioctl 前端。其余操作保留原生 V4L2/media 流程；pipeline
  使用既有导出 API 重建并处理失败回滚。
- CCD：驱动保留分配引用，导出 FD 归用户态持有；put 只结束导出记账，
  不关闭可能已被其他文件复用的 FD。
- 指纹：FPC 独立取得 DT 中的 SPI 设备及供电，不再依赖 Goodix 交接全局量。
  亮屏通知使用 input `KEY_WAKEUP`。ISEE 提供驱动内 UUID 接口，传输使用
  UUID 快照；查询 UUID 不等待正在运行的 TEE RPC。
- FHCTL：补齐 PLL/debug/MCUPM 等实际对象。
- VOW：恢复 ver02 构建规则并使用匹配头文件。
- VMM：去掉 regulator 核心私有结构访问，在驱动调压入口记录汇总请求。
- RPMB：拆出 Trustonic DCI 配置，xaga 显式关闭该服务，保留既有 ISEE/RPMB 路径。
- 加载组合：排除 Goodix、GT9886/GT9896S、MCUPM v1、Trustonic RPMB 和
  不匹配的 legacy EMI hook；SWPM debug 仍受既有 debug 排除规则限制。

## 构建与校验

使用 Clang 22.1.8。验证集包含原镜像的 186 个基线模块，以及新增模块和
依赖，总计 308 个。部分基线模块由此次重建版本替代。

实际 ELF 校验结果：

- 缺失提供者、CRC 不匹配、重复导出、命名空间/许可证错误：均为 0。
- 未解析弱符号：0。
- 308 个模块的加载顺序满足 524 条依赖边，无环。
- 从 ELF 生成并校验 2181 条模块别名。

`audit-modules.py` 只认可实际 `EXPORT_SYMBOL`，不会把普通全局定义或
`Module.symvers` 中尚未加载的内核模块当成内建接口。打包入口调用同一校验，
发现错误时中止；不完整的真实 FPC 模块集已用于反向验证拒绝逻辑。
加载顺序生成器也拒绝重复导出和依赖环。

独立配置检查确认 FPC=m、Goodix=n、Trustonic RPMB=n、MT6895 ISP=m，
没有改写用于构建 ABI 基线的配置。脚本语法及 diff 空白检查通过。

ASan/UBSan 主机测试覆盖：

- 相机旧 request tail、非法 pad/which、回调错误、sensor control ID。
- Pipeline 引用转移、启动失败回滚、已分配对象生命周期与忙状态。
- CCD FD 重用、引用计数、重复 put、内存/FD 分配失败。
- 指纹传输期间的 UUID 查询/切换、快照、上下文复用及错误清理。

另有 8 项模块校验回归测试。

## 仍需真机验证

目前 ADB 没有在线设备，本轮没有刷写或修改手机数据。上述结果证明构建和
模块 ABI 自洽；声音、基带、指纹、相机 probe/出流仍需真机验证。

尤其需要检查 CCD 用户态是否按所有权约定关闭导出的 FD，并观察反复开关
相机后的 FD 数量。相机动态切换目前支持 ISP 自带 pipeline；不同活动
pipeline 或核心分配的 pipeline 会返回错误，避免破坏核心状态。

相机实现和复现命令见该驱动目录的 `STATUS.md`。实际校验报告、模块加载
顺序和别名留在本工作树 `out/driver-review-stage/` 及
`out/driver-review-final-audit.json`，不把构建产物写入源码仓库。
