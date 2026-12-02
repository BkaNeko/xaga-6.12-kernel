# 厂商模块构建模型（关键：为什么不能整树一次编）

## 根因

`kernel/kernel_device_modules-6.12/Makefile.include.ddk` 会把**各子目录的 `Module.symvers` 聚合**成
`EXTRA_SYMBOLS`，再由 `make -C $KERNEL M=$M KBUILD_EXTRA_SYMBOLS="$(EXTRA_SYMBOLS)"` 传入。

用 `make M=$DM modules`（整棵树一次编）时，同一次 modpost 里：
- 既有**正在链接**的那些模块（来自 `modules.order`），
- 又导入了**它们自己的符号表**（来自 `EXTRA_SYMBOLS`），

于是每个导出符号都被看到两份 → `ERROR: modpost: 'xxx' exported twice` → **硬错误**（`KBUILD_MODPOST_WARN` 也不能救，它在写 `Module.symvers` 这个目标上就 fail 了）。

**MTK 原生的构建粒度不是整棵树，而是「一次一个模块目录」**（Bazel `define_mgk_ddk_ko` / ddk 的语义）。所以正确的做法是逐目录构建。

## 正确做法（`scripts/build-vendor.sh`）

1. 按 `out/.config` 精确挑选目录：Makefile 里有 `obj-m` 或 `obj-$(CONFIG_X)` 且 `CONFIG_X=m`；
2. **去掉子目录、保留父目录**：父目录的 Makefile 用 `obj-y += sub/` 包含子目录，两者都编会重复产出符号表；
3. 每个目录单独 `make M=<dir>`，`KBUILD_EXTRA_SYMBOLS` **只取本次清单内其它目录**的 `Module.symvers` + 内核树产物；
   - 不能用 `find` 全树扫：父目录遗留、聚合文件（`$DM/Module.symvers`、`sum.Module.symvers.*`）都会造成重复；
4. 两轮都置 `KBUILD_MODPOST_WARN=1`：**strict 轮在 modpost 失败时 kbuild 会删掉已产出的 `.ko`**，必须避免；
5. 未解析符号单独汇总（`logs/vendor/*.log` 里 grep `undefined!`），不阻塞产物。

## 结果（当前）

- 159 个厂商 `.ko`；82 个目录成功 / 22 个失败
- 失败集中在**非开机关键**子系统：`sensor/1.0/*`（hub 家族）、`ccu/src/isp*`、`scp/cm4`、`mcupm/v1`、
  `gpu/mediatek/gpufreq*`、`media/platform/mtk-isp/imgsys`、`dummy_drm`（测试）、`GTP1151`（非 xaga 触摸）
- 开机关键集合全部就位：`clk-mt6895*`(15) / `pinctrl-mt6895` / `ufs-mediatek` / `phy-mtk-ufs` /
  `spmi-mtk-pmif` / `mtk-pmic-wrap` / `i2c-mt65xx` / `spi-mt65xx` / `mtk-charger-framework` / `bq28z610` /
  `mediatek-drm` / `nt36672c` / `leds-mtk-disp`

## 另一类坑：OSS 删空的构建规则

`clk/mediatek/Makefile` 里 **MT6895 的全部规则被删了**（其它平台都在），源文件与 Kconfig 符号都齐全。
按 MT6877 的同构模式补了 17 条（`XAGA-PORT: mt6895 clk` 标记）。同类问题还有 `memory/mediatek`（`dramc.c` 被写成不存在的 `mtk_dramc.o`）、
`typec/tcpc`（整个 Makefile 缺失）、`vcp`（两层 Makefile 缺失）、`mmp/src`、`power/supply/ufs` 等，均已在各自位置加 `XAGA-PORT` 注释。
