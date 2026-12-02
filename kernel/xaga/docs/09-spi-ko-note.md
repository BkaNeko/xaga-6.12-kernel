# SPI（MT6983 IPM 控制器）实现说明

本文说明 xaga 上 SPI 控制器支持的实际实现方式，以及 commit `66be60b`
（`fix(spi): support MT6983 IPM controllers with selectable pads`）为何
对运行中的系统不生效。留档以免后人误判。

## 结论

**SPI 支持是 vendor 侧 KO 实现，不是靠修改 kernel 树。**

- 内核配置：vendor 驱动为 `CONFIG_DEVICE_MODULES_SPI_MT65XX=m`；
  内核树内的副本 `CONFIG_SPI_MT65XX` 已在 `kernel/configs/xaga_bringup.config`
  关闭（`# CONFIG_SPI_MT65XX is not set`，覆盖 `mt6895_overlay.config` 里的
  `=m`），使 GKI 内核树可以还原为原版，无需替代驱动
- 运行时加载的 `spi-mt65xx.ko` 编译自
  `kernel/kernel_device_modules-6.12/drivers/spi/spi-mt65xx.c`
- 设备上 8 个 SPI 控制器全部绑定，`fpc1022_tee`（指纹）与 `p73`
  （马达）正常使用该驱动

## MT6983 compatible 的两处定义

vendor 副本（`kernel/kernel_device_modules-6.12/drivers/spi/spi-mt65xx.c:344`）：

```c
static const struct mtk_spi_compatible mt6983_compat = {
	.need_pad_sel = true,
	.must_rx = false,
	.must_tx = false,
	.enhance_timing = true,
	.dma_ext = true,
	.ipm_design = true,
	.support_quad = true,
};
```

kernel 副本（commit `66be60b` 新增于
`kernel/drivers/spi/spi-mt65xx.c:190`）：

```c
static const struct mtk_spi_compatible mt6983_compat = {
	.need_pad_sel = true,
	.enhance_timing = true,
	.dma_ext = true,
	.ipm_design = true,
};
```

vendor 版本是 kernel 版本的超集（额外显式关闭 `must_rx`/`must_tx`，
并开启 `support_quad`）。

## 为什么 66be60b 不生效

`CONFIG_SPI_MT65XX=m` 会把 kernel 树里的源文件编成
`out/drivers/spi/spi-mt65xx.ko`，但打包进 vendor_boot 的
`lib/modules/spi-mt65xx.ko` 来自 vendor 副本。两者是不同产物：

| 产物 | MD5 |
|---|---|
| ramdisk 中实际加载 | `c33d20eb5b2450d55333fc0ea7651e3c` |
| `out/drivers/spi/`（kernel 源码） | `1abe48c924a4a0152a250bae3e4b3423` |
| `out/vb-modules/` | `40e952a7e003be68683d9f2660ff304c` |
| `kernel/kernel_device_modules-6.12/drivers/spi/` | `5981164e52198057c76f176645b013d3` |

ramdisk 中的模块既非 kernel 源码所编，也非当前 vendor 源码所编（是更早
一次 vendor 构建的产物），但已包含 `mt6983-spi` OF alias，功能正常。

因此 `66be60b` 修改的 kernel 源码从未进入运行镜像，属于死代码。

## 为什么不 revert

该提交已存在于 `main`、`feature/driver-coverage`、
`fix/driver-coverage-no-core-changes` 三条分支，revert 会在 kernel 树
产生新的改动提交，与「只改 vendor、不改 kernel」的约束相冲突，收益仅为
清理注释性代码。故保留并以此文说明。

## 后续注意

- 若要调整 SPI 行为，改 `kernel/kernel_device_modules-6.12/drivers/spi/spi-mt65xx.c`
  并重新打包 vendor_boot，不要改 `kernel/drivers/spi/spi-mt65xx.c`。
- 若将来切换为 built-in（`CONFIG_SPI_MT65XX=y`），需同时移除 ramdisk
  中的 `spi-mt65xx.ko` 与 `modules.load` 条目，否则会出现两份驱动。
- `spi-mt65xx` 依赖 `irq-dbg`，而 `modules.load` 中 `irq-dbg` 位置（约
  第 149 位）晚于 `spi-mt65xx`（第 15 位）。当前依赖 `insmod` 的符号
  解析在模块加载时才需要，实际可工作，但顺序上属于隐患，调整加载顺序时
  留意。
