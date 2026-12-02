# GKI 边界规则

本仓库的目标是 Android GKI 形态的内核：`kernel/kernel-6.12/`（ACK `android16-6.12`）
必须保持与 AOSP 发布一致，**不得修改内核源码或内核 ABI**。所有移植工作只在
`kernel/kernel_device_modules-6.12/`（厂商设备模块）和 `vendor/mediatek/kernel_modules/`
（外部模块）中进行。

## 当前内核树相对 AOSP 的全部差异（2026-12-02 审计）

对照原始导入提交 `b4a1e9715`（ACK `android16-6.12`），`kernel/kernel-6.12/` 下仅 9 个文件
不同，另加 2 个新增文件，全部属于下列允许类别：

| 类别 | 文件 | 说明 |
|---|---|---|
| XAGR 环（bring-up 日志） | `arch/arm64/kernel/setup.c`、`kernel/printk/printk.c`、`drivers/misc/Kconfig`、`drivers/misc/Makefile`、新增 `drivers/misc/xaga-marker-writer.c`、`include/linux/xaga_marker.h` | 由 `CONFIG_XAGA_MARKER_WRITER` 控制；关闭时不编译。它 hook `setup_arch` 与 `vprintk_emit`，没有 vendor hook 可替代。发布版应设为 `n`。 |
| 构建辅助 | `Makefile`（外部模块构建时前置厂商 `-I`）、`scripts/Makefile.lib`（全局 `-Wno-error`） | 不进内核镜像，不影响 ABI。 |
| 上游修复 | `scripts/gendwarfksyms/{gendwarfksyms.c,.h,symbols.c}` | host 端工具，上游 `fdf302e6bea1`。 |

以上均通过 `kernel/xaga/scripts/patches/` 中的幂等脚本或 git 提交落地。

## 已从内核树移出的改动

| 原改动 | 现状 |
|---|---|
| `drivers/usb/mtu3/*`、`drivers/phy/mediatek/phy-mtk-xsphy.c` 的 XAGA-PORT 改动 | 内核树已还原；带改动的 upstream 副本放在 `kernel_device_modules-6.12/drivers/usb/mtu3_xaga/` 与 `drivers/phy/mediatek/xsphy_xaga/`，编为 `mtu3_xaga.ko` / `phy-mtk-xsphy_xaga.ko`。 |
| `drivers/spi/spi-mt65xx.c` 的 `mediatek,mt6983-spi` 条目 | 内核树已还原；vendor 自带的 `spi-mt65xx.ko`（`DEVICE_MODULES_SPI_MT65XX`）已含该 compatible，in-tree 副本已关闭。 |
| `XAGA_ADBROOT`（`fs/exec.c`、`security/selinux/*`、`kernel/xaga_adbroot.c`） | 整个功能已删除（`patches/31-remove-xaga-adbroot.sh`）。 |
| `kernel/bpf/syscall.c` 的 `XAGA-BPF` 调试打印 | 已删除。 |
| `drivers/firmware/smccc/smccc.c` 跳过 TRNG/SOC_ID 探测 | 已还原为 AOSP 原版。该改动针对 5.10 时代 ATF 的挂死问题，当前 ATF（BL31 v2.4，2025-10）已能正确返回 NOT_SUPPORTED；如真机复现挂死，需另找合规方案。 |

## 允许触及 `kernel/kernel-6.12/` 的改动

仅限不改变内核代码、ABI 和 KMI 的情况，且必须通过 `kernel/xaga/scripts/patches/`
的幂等补丁脚本完成，带 `XAGA-PORT` 标记。上表"构建辅助"与"上游修复"两类符合此条件；
XAGR 环是唯一例外，必须保持默认关闭。

## 不允许的改动

- 修改 `kernel/kernel-6.12/` 下任何 `.c` / `.h` 以适配厂商模块（典型：导出符号、
  放宽 ABI、增加 `#include`）。
- 修改内核 Kconfig 默认值以绕过厂商模块的依赖。
- 在内核树内增加厂商专用头文件副本。
- 为绕过固件缺陷而修改内核驱动（如 `smccc.c`）；这类问题应通过 DT 属性或厂商模块解决。

## 配置来源

`CONFIG_RUST` 在 `kernel/xaga/scripts/../kernel/kernel_device_modules-6.12/kernel/configs/xaga_bringup.config`
中关闭（见 `docs/15-real-device-boot.md` 卡点 2）。这是 defconfig 片段，不是内核源码
修改；GKI 本身对 Rust 的支持不受影响。
