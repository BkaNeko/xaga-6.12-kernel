# xaga GPU 栈（Mali-G610 MC6 / MT6895）接入

## 为什么需要这一层

手机 `vendor` 里的 `libGLES_mali.so` 与 `mali_csffw.bin` 是 **Mali r54p1（UK 1.38）**。
OSS 树里只有 r32p1 的 Mali，UK 对不上，SurfaceFlinger 会因 `no suitable EGLConfig`
反复重启。本目录把 **cixtech 开源的 r54p1-11eac0 内核驱动**接到 6.12，
配合树内的 GED / GPUEB / GPUFREQ，让 `/dev/mali0` 出现。

三件套版本必须严格配对：

```
libGLES_mali.so（用户态，手机原厂）  ─┐
mali_kbase.ko  （本脚本构建）        ─┼─ r54p1 / UK 1.38
mali_csffw.bin（固件，手机原厂）     ─┘
```

## 构建

```bash
# 先有内核（Module.symvers）
CLANG=<llvm-22 根> bash scripts/build.sh kernel
# 再编 GPU 栈
CLANG=<llvm-22 根> bash scripts/build-gpu.sh
```

Mali r54 源码在 `vendor/mediatek/kernel_modules/gpu/mali-r54/`
（来自 `cixtech/cix_opensource__gpu_kernel@fb5839a`，GPL-2.0，只搬了
`drivers/gpu/arm/midgard` 与它需要的 `include/linux` / `include/uapi/gpu`，共 6.4 MB）。

产出进 `out/vb-modules/`：`ged.ko mtk_mdpm.ko mtk_qos.ko mali_kbase.ko mali_mgm.ko mali_prot_alloc.ko`。
其余依赖（`mtk_gpueb mtk_gpufreq_* mtk_pbm sspm_v3 thermal_interface mtk_gpu_hal mtk_gpu_qos …`）
由常规 vendor 构建产出。

### Mali 的 CONFIG 必须用 `-D` 传

Mali 源码里大量 `IS_ENABLED(CONFIG_MALI_*)`。kbuild **不会**把 `make CONFIG_X=y` 变成 `-D`
（那只对 `obj-$(CONFIG_X)` 起作用）。必须像 ARM 官方 `Makefile` 那样用 `EXTRA_CFLAGS`
显式 `-DCONFIG_MALI_X=1` 传入，否则 `CONFIG_MALI_REAL_HW` 为假，
`kbase_install/release/synchronize_irqs` 被 `#if` 掉，模块加载时缺符号。
**这是第一版 GPU 测试镜像里 Mali 不 probe 的根因之一。** `build-gpu.sh` 已处理。

## 分层加载顺序

`xaga-gpu-stage.names` 是 16 个模块在 **Android 正常启动**时追加到 `modules.load` 的顺序，
已按符号提供者排好（由 `work/xaga-gpu-stage.py` 生成并校验过 CRC）。
recovery 不加载 GPU（保持已验证的 ISEE 解密顺序）。

## 真机现状（2026-11-29）—— 半成品，未绑定

- 内核 **Clang/LLD 22.1.8**，16 个模块全部 `insmod` 成功，vermagic 匹配。
- **GED 和 Mali 没有绑定到设备**：`/sys/bus/platform/devices/ged` 与 `13000000.mali`
  都是 `driver: none`；`mtk_gpueb / mtk_gpufreq_* / mali_prot_alloc` 已绑定。
  SurfaceFlinger 仍因 `no suitable EGLConfig found` 反复重启。
- 现在已有 adb root，可以直接读 `dmesg` 定位（之前 shell 读不到内核日志）。

### 已知缺口

1. ~~`mali_kbase.ko` 缺 5 个平台 glue 符号~~ —— 已解决。根因是 `CONFIG_MALI_REAL_HW`
   没以 `-D` 传入（见上），不是缺 MTK 平台文件；`kbase_gpu_device_create/destroy`
   只在 `!REAL_HW` 时被引用。现在 16 个模块符号闭包全部通过。
2. **`mtk_qos.ko` 对 `sspm_v3` 符号的 modversion CRC 为空**：上一轮在 vendor
   第一遍构建中途编译，`sspm_v3` 的 `Module.symvers` 还没生成。
   `build-gpu.sh` 现在在完整 symvers 下编译，import 表完整；
   若 `xaga-gpu-stage.py` 仍报 `import None`，需让 `build-vendor-one.sh` 的
   `KBUILD_EXTRA_SYMBOLS` 覆盖 `sspm_v3`。

### GED 的 probe 门槛

GED `probe()` 第一道门是 `ged_gpufreq_get_gpufreq_ready()`；
`mtk_gpufreq_mt6895.ko` 已加载但需确认是否 `probe` 完成。
设备树里 Mali 依赖 GED，所以先查 GED，再看 Mali。
