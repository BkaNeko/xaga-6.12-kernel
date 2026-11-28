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
# 再编 GPU 栈（自动 clone cixtech/cix_opensource__gpu_kernel@fb5839a 到 ../mali-r54-source）
CLANG=<llvm-22 根> bash scripts/build-gpu.sh
```

产出进 `out/vb-modules/`：`ged.ko mtk_mdpm.ko mtk_qos.ko mali_kbase.ko mali_mgm.ko mali_prot_alloc.ko`。
其余依赖（`mtk_gpueb mtk_gpufreq_* mtk_pbm sspm_v3 thermal_interface mtk_gpu_hal mtk_gpu_qos …`）
由常规 vendor 构建产出。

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

### 已知的两个构建缺口

1. **`mali_kbase.ko` 缺 5 个平台 glue 符号**：`kbase_gpu_device_create/destroy`、
   `kbase_install_interrupts`、`kbase_release_interrupts`、`kbase_synchronize_irqs`。
   它们定义在 Mali 源码树里（`backend/gpu/mali_kbase_model_linux.c`、
   `mali_kbase_irq_linux.c`、`platform/mtk_platform_common`），但 cixtech 的
   Kbuild 按 `devicetree` 平台编，不含这些 MTK 专有文件。
   5.10 移植记录 `mali-r54-port/xaga/patches/mali/01-kbuild-mtk-custom-env.diff`
   + `02-Makefile.diff` + `platform/`/`backend/`/`csf/` 补丁解决了同一问题，
   需要移植到 6.12 的 cixtech 树上。**Mali 不 probe 这是最可能的原因。**
2. **`mtk_qos.ko` 对 `sspm_v3` 符号的 modversion CRC 为空**：上一轮在 vendor
   第一遍构建中途编译，`sspm_v3` 的 `Module.symvers` 还没生成。
   `build-gpu.sh` 现在在完整 symvers 下编译，import 表完整，但
   `work/xaga-gpu-stage.py` 的 CRC 校验会因此报 `import None`；
   需要让 `build-vendor-one.sh` 对 `sspm_v3` 也可见（KBUILD_EXTRA_SYMBOLS）。

### GED 的 probe 门槛

GED `probe()` 第一道门是 `ged_gpufreq_get_gpufreq_ready()`；
`mtk_gpufreq_mt6895.ko` 已加载但需确认是否 `probe` 完成。
设备树里 Mali 依赖 GED，所以先查 GED，再看 Mali。
