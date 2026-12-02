# GKI 边界规则

本仓库的目标是 Android GKI 形态的内核：`kernel/kernel-6.12/`（ACK `android16-6.12`）
必须保持与 AOSP 发布一致，**不得修改内核源码或内核 ABI**。所有移植工作只在
`kernel/kernel_device_modules-6.12/`（厂商设备模块）和 `vendor/mediatek/kernel_modules/`
（外部模块）中进行。

## 允许触及 `kernel/kernel-6.12/` 的改动

仅限不改变内核代码、ABI 和 KMI 的情况，且必须通过 `kernel/xaga/scripts/patches/`
的幂等补丁脚本完成，带 `XAGA-PORT` 标记：

| 补丁 | 文件 | 性质 | 对 GKI 的影响 |
|---|---|---|---|
| `02-libbpf-const.sh` | `tools/lib/bpf/libbpf.c` | 用户态工具的 `const` 强转 | 无（不进内核） |
| `06-global-nowerror.sh` | `scripts/Makefile.lib` | 全局 `-Wno-error` | 无（构建标志，不改代码） |
| `09-vendor-include-precedence.sh` | `Makefile` | 仅 `KBUILD_EXTMOD` 非空时前置厂商 `-I` | 无（内核本体编译不触发） |

构建工具 `scripts/gendwarfksyms/` 的上游修复（`fdf302e6bea1`，rustc ≥ 1.91 兼容）
已随提交 `66a85ef29` 合入；它是 host 端工具，不进内核镜像。该修复仅在上游
`android16-6.12` 合并前需要。

## 不允许的改动

- 修改 `kernel/kernel-6.12/` 下任何 `.c` / `.h` 以适配厂商模块（典型：导出符号、
  放宽 ABI、增加 `#include`）。
- 修改内核 Kconfig 默认值以绕过厂商模块的依赖。
- 在内核树内增加厂商专用头文件副本。

历史提交 `94c8cefc7`（media request-tail ABI）与 `45e2ebc48`（导出 `close_fd_if_file`）
早于本规则，属于已知欠账；如需保留，应改为在厂商模块侧实现等价逻辑。

## 配置来源

`CONFIG_RUST` 在 `kernel/xaga/scripts/../kernel/kernel_device_modules-6.12/kernel/configs/xaga_bringup.config`
中关闭（见 `docs/15-real-device-boot.md` 卡点 2）。这是 defconfig 片段，不是内核源码
修改；GKI 本身对 Rust 的支持不受影响。
