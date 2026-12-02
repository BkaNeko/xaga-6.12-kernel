# 2026-11-22：MT6895 真机启动修复

参考基线为同工作区 `android_kernel_xiaomi_mt6895` 的正常运行 5.10 源码。
本轮修改仅位于 `xaga-mt6895-k6.12`，没有修改参考内核、QEMU 或写入设备分区。
旧 `HANDOVER.md` 的 QEMU 成功记录不能作为真机运行结论。

## 日志证据与判断边界

输入日志是 `console-ramoops-0`，内核 `6.12.38-4k #11`。

- 0.927 秒已识别 UFS 的三个 LUN 和用户盘 87 个分区。
- 0.827 秒 `power-controller` 仍无驱动，重试返回 `-517`。
- PMIF 报三个非 VLP 时钟查找失败，却仍返回模块加载成功。
- 1.104 秒在 `mipi_tx_genpd_event_notifier register fail!` 之后，没有出现
  DSI probe 内第一条 `DSI_STATE_DGB6-9` 打印。
- 11.305 秒 `univpll` 超时，`ufs_fde_ck` 返回 `-16`；22.081 秒 CPU5 RCU stall。
  日志没有提供 CPU5 的调用栈，不能据此精确断言 stall 的 PC。

源码显示 DSI 首条打印的参数在 PM runtime、PHY、engine/digital 时钟获取前执行
多次 `readl()`；两次中断寄存器写入和共享 IRQ 注册也在上电前。
这是真机可挂死的访问顺序，日志与此路径吻合，但仍需新日志验证。

`univpll` 超时不能仅凭这份日志归因于单一代码行。本轮恢复其外围电源依赖，
保留 HW voter 的真实状态校验和超时，不通过假报成功绕过 PLL 错误。

## 修改内容

上游文件改动由以下幂等补丁重放；`scripts/build.sh wire-check` 检查其标记。

| 补丁 | 行为 |
|---|---|
| `10-dsi-probe-power.sh` | 删除上电前 DSI 调试读取；中断清理、IRQ 注册移到 LK 时钟交接后；传播 PM/PHY/clock 错误；失败时先释放 IRQ，再释放时钟、PHY 和 PM 引用。 |
| `11-pmif-mt6895-clocks.sh` | MT6895 从 DT 成组获取并管理实际时钟，传播 defer/enable 错误；兼容 5.10 `irq_event_en`；预检必需 IRQ，不向不存在的可选 IRQ 注册处理器。 |
| `12-ufs-hardware-suppliers.sh` | 保留 main 已恢复的 UFS 电源域、三路供电和 XAGA_EMU_DT 分支；恢复 reset supplier 的 defer；删除直接调用 probe 的调试入口。 |
| `13-tinysys-scmi-provider.sh` | 启用实际协议与设备驱动，限定 SCMI 私有头路径，替换默认 QEMU stub；补充尚无 provider 时的错误返回和协议注册失败清理。 |
| `14-tinysys-mailbox.sh` | 恢复 `mtk-mbox-mailbox.ko` 构建及配置依赖，修复负 IRQ 判断，补全模块注销和 OF alias。 |

板级 DSI 节点显式引用 `MT6895_POWER_DOMAIN_DISP`，供应者未就绪时由 driver core
延迟 probe。第一阶段清单增加实际 SCMI/mailbox，黑名单排除旧 `xaga-scmi-stub.ko`，
避免模块池残留旧提供者造成重复导出。

构建辅助修复：头文件索引解析到当前 checkout，更新旧符号链接；厂商头优先于内核
同名头，避免 UFS trace 首次包含和重入包含使用不同 ABI。`build-vendor.sh` 支持
`CLANG` 覆盖；DT 校验工具缺少内核构建版本时使用系统版本。

## 复现

在仓库根目录执行，工具链路径按本机调整：

```bash
for p in scripts/patches/{10,11,12,13,14}-*.sh; do bash "$p"; done
CLANG=/usr/lib/llvm-18 ./scripts/build.sh defconfig
CLANG=/usr/lib/llvm-18 JOBS=12 ./scripts/build.sh kernel
CLANG=/usr/lib/llvm-18 PAR=4 JOBS=2 ./scripts/build-vendor.sh
CLANG=/usr/lib/llvm-18 OUT="$PWD/out/dtb" ./scripts/dtb.sh all
OUT="$PWD/out/dtb" ./scripts/check-dtb.sh
CLANG=/usr/lib/llvm-18 ./scripts/build.sh wire-check
```

变更模块集后先刷新模块池再打包，不能沿用含旧 stub 的发布清单。打包依赖原厂
ramdisk/boot header 等输入；不要以仅更新 `boot.img` 替代同步发布新模块与 DT。

## 验证记录

- 补丁由修改前 HEAD 重放到临时树，并与工作树逐字节比对；二次执行不改变内容。
- 设备树编译成功，746 个基座符号、73 个覆盖层引用、未解析 0 个；覆盖层叠加成功。
- PMIF、PMIC MFD、UFS、DSI、实际 SCMI 协议、设备驱动和 tinysys mailbox 已通过目标文件编译。
- 按用户要求停止本轮构建并提交当前补丁。完整内核编译已中止，未完成完整厂商模块
  构建和符号闭包验证；用户另有 GKI 6.12 后台构建，本轮未停止该任务。

## 合并主线

合并时保留 main 的 `full_dsi_init` 默认值、EoT/pixclk 修复和 UFS 的真机/模拟器
供电分支。补丁 10、12 已适配主线结构；合并在独立工作树中进行，原构建目录未切换。
合并后重新验证补丁重放与两种 DT 构建；未启动新的完整 GKI 构建。

## 真机复测

需要确认 PMIC 子设备和 regulator 实际注册、SCPSYS 绑定、tinysys mailbox/SCMI
完成 probe，UFS 持续可读，随后 DSI/面板绑定和 DRM 注册。观察至少跨过原日志的
22 秒 RCU stall，检查 `univpll`/`ufs_fde_ck` 是否仍超时。

本地编译、符号校验和 QEMU 启动都不能替代刷入后真机验证；当前不声明可正常开机。
