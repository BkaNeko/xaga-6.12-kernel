# 构建接线（一次编好，不反复重编）

## 目录与产物

| 路径 | 内容 |
|---|---|
| `out/` | 内核构建输出：`.config`、`Image`、`Module.symvers`、内核 `.ko` |
| `kernel/kernel_device_modules-6.12/**/*.ko` | 厂商模块产物（与 MTK 官方一致，生成在源码树内） |
| `out/staging/vendor_boot/` | 第一阶段模块（关键驱动，进 vendor_boot ramdisk） |
| `out/staging/vendor_dlkm/` | 第二阶段模块（其余，进 vendor_dlkm 分区） |

## 目标（`scripts/build.sh`）

```bash
./scripts/build.sh wire-check   # 只校验接线，不编译（每次改动后先跑这个）
./scripts/build.sh env          # 打印全部接线变量
./scripts/build.sh defconfig    # 生成 .config（不清空 out，避免全量重编）
./scripts/build.sh kernel       # Image + 内核模块
./scripts/build.sh vendor       # 厂商设备模块（内部两遍：第二遍解析厂商内部符号）
./scripts/build.sh all          # kernel + vendor
./scripts/build.sh install      # 分拣模块到 staging（vendor_boot / vendor_dlkm）
./scripts/build.sh dtb          # 基座 dtb + xaga.dtbo
./scripts/build.sh clean        # 清 out 与两棵树中间产物
```

## 关键接线点（都是踩过的坑）

1. **`KCONFIG_EXT_PREFIX=<dm>/`**：内核 `Kconfig` 第 35 行靠它挂载厂商 `Kconfig.ext`；不设则厂商符号全部不可见。
2. **`DEVICE_MODULES_REL_DIR=../kernel/kernel_device_modules-6.12`**：`CONFIG_MODULE_SIG_KEY` 用它解析签名密钥路径（相对 srctree）。
3. **`DEVICE_MODULES_PATH=$(srctree)/../kernel/kernel_device_modules-6.12`**：厂商 Makefile 的 `ccflags -I$(DEVICE_MODULES_PATH)/...` 全部依赖它。
4. **`MTK_PLATFORM=mt6895`**：6.12 已无 `CONFIG_MTK_PLATFORM`，但大量厂商 Makefile 仍用 `$(MTK_PLATFORM)` 拼 include 路径，必须显式导出。
5. **vendor include 路径**：模块模式下没有 `Makefile.ext` 的 `LINUXINCLUDE` 注入，需用 `KCFLAGS` 补
   `-I<dm>/include -I<dm>/include/uapi -I<dm> -I<dm>/drivers/misc/mediatek/include
    -I<dm>/drivers/gpu/drm/mediatek/mediatek_v2 -I<dm>/drivers/tee/teei/520/common/include`。
6. **`OUT` 放在工作区根**：`Makefile.include.ddk` 用 `$(OUT_DIR)/$(DEVICE_MODULES_REL_DIR)` 推符号表路径。
7. **厂商符号表两遍**：`sum.Module.symvers` 汇总依赖上一遍产物；且首次构建 wildcard 为空，
   已打补丁 `scripts/patches/04-ddk-symvers.sh` 保证文件存在。
8. **DRM 符号表**：触摸模块依赖 `mtk_disp_notifier_*`，已打补丁 `05-ddk-symvers-drm.sh` 加入显示子系统。
9. **全局 `-Wno-error`**：clang 19 对厂商历史代码误报多，且 `-Werror` 散落在 `KBUILD_CFLAGS`/`ccflags-y`/
   驱动 Makefile，`KCFLAGS` 压不住 → 补丁 `06-global-nowerror.sh` 在 `scripts/Makefile.lib` 的 `_c_flags`
   末尾追加 `-Wno-error`。
10. **不内建**：严格 GKI，不使用 `CONFIG_DEVICE_MODULES_ALLOW_BUILTIN`，所有厂商驱动走 `.ko`。

## 当前编译状态（基线）

- 内核：`Image` 39.5 MB，内核模块 164 个 `.ko`，0 错误
- 厂商：`mca_*`、`wl28681c*`、`regulator/*` 等已出 `.ko`
- 显示模块 `mediatek-drm.ko`：构建规则已恢复（补丁 07），尚待解决 3 处挑选问题（见下）

## 显示模块剩余问题（代码/规则层面）

| 问题 | 说明 | 处理方向 |
|---|---|---|
| `mtk_cmdq_dummy.o` | 与真 cmdq 驱动符号冲突 | 已排除（原 OSS 亦注释） |
| `mtk_drm_debugfs.o` | 依赖内部符号 `S_ENABLED` / `mtkdrm_dbgfs` | 已排除，待补内部头 |
| `mtk_dp_intf.o` vs `mtk_drm_dp/mtk_drm_dp_intf.o` | 新旧两套 DP 实现重复定义 `mtk_dp_intf_driver` 等 | 需按 mt6895 实际选一套 |
| `v1/` 子树 | 父 Makefile 另挂了 `mediatek_v2/v1/`，可能与 v2 冲突 | 需确认 mt6895 用 v2 |
