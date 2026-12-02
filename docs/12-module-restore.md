# 12 - 模块补齐：把「开机必需但没编出来」的支撑子系统恢复构建规则

> 目标：按参考实现（`zhaoqing412/android_kernel_modules_xiaomi_mt6895-6.12`，真机跑到
> `Loaded 197 kernel modules` / 0 undefined）补齐我们缺的模块，让「白名单 ∩ 符号闭包」
> 有足够多的提供者可选；每个 `.ko` 都用 `llvm-nm -u` 核对符号闭合。
> 方法：以**本树 `BUILD.bazel` 的 ko 目标为权威依据**，参考树只用来对照 MTK 官方
> 平台的接线写法（`obj-m` 无条件挂载 vs `obj-$(CONFIG_...)` 门控）。
> 本轮**只改 Makefile/Kbuild**（外加 0 个 `.c`），未删产物、未动 `out/`、未跑 `build.sh`。

---

## 0. 结论摘要

| 项目 | 数值 |
|---|---|
| 本轮恢复规则的目录 | **14 个**（其中 6 个目录原来**连 Makefile 都没有**） |
| 新编出 `.ko` | **33 个**（分散在 `soc/mediatek`、`misc/mediatek/{iommu,extcon,mm_monitor,dvfsrc,cm_mgr,mmqos,mcupm,sspm,mmdebug}`、`cache-auditor`、`thermal`、`performance` 等） |
| 符号完全闭合 | **29 个**（`llvm-nm -u` 对 `out/Module.symvers` ∪ 全部 dm `.ko` 导出符号求差集 = 0） |
| 尚有缺口 | **4 个**（`touch_boost` 1、`powerhal_cpu_ctrl` 12、`mtk_pelt_hint` 2、`mtk_fpsgo_v3` 49 —— 全卡在 `perf_ioctl` 家族，见 §5） |
| 另 2 个已恢复规则但因源码问题暂缓 | `perf_ioctl`（头版本不一致）、`apusys`（缺 MODULE_LICENSE）、`md_cooling`（缺 CCCI） |
| 已恢复但**编译不过**的目录数 | 0（暂缓项都显式注释掉，不会污染构建） |

**为什么之前"模块发太少"**：除了规则被注释，还有一个机制性问题 ——
`scripts/build-vendor.sh` 的做法是"扫描目录 → 目录里有 `.c` 且有匹配 `=m` 的 `obj-` 规则才编"。
于是**两类目录被系统性漏掉**：

1. **纯父级目录**（自己只有 `obj-$(CONFIG_x) += subdir/`，没有 `.c`）→ 子模块永远不编；
   例：`cache-auditor/`（→`cpuqos_v3.ko`）、`misc/mediatek/sspm/`、`misc/mediatek/mcupm/`。
2. **目录里没有 Makefile**（OSS 把整份删了）→ 正则扫不到任何规则；
   例：`iommu/`、`extcon/`、`mm_monitor/`、`performance/{perf_ioctl,powerhal_cpu_ctrl,touch_boost,pelt_hint}/`。

本轮把这两类都补上后，`M=$DM/<子目录>` 单目录编译即可稳定产出。

---

## 1. 参考仓库有、我们缺的模块清单（模块名 → 目录 → 规则 → 是否编出）

### 1.1 本轮已恢复并编出（33 个）

| 模块 | 路径 | 大小 | und | 闭合 |
|---|---|---|---|---|
| `extcon-mtk-usb` | `drivers/misc/mediatek/extcon` | 412K | 68 | ✓ |
| `mtk-iommu-util` | `drivers/misc/mediatek/iommu` | 264K | 9 | ✓ |
| `iommu-secure` | `drivers/misc/mediatek/iommu` | 284K | 5 | ✓ |
| `iommu_debug` | `drivers/misc/mediatek/iommu` | 1.3M | 66 | ✓ |
| `iommu_test` | `drivers/misc/mediatek/iommu` | 104K | 0 | ✓ |
| `mtk_smmu_qos` | `drivers/misc/mediatek/iommu` | 620K | 55 | ✓ |
| `mtk-mm-monitor-controller` | `drivers/misc/mediatek/mm_monitor` | 504K | 70 | ✓ |
| `mm-monitor-platform-mt6895` | `drivers/misc/mediatek/mm_monitor` | 108K | 1 | ✓ |
| `mtk-dvfsrc-helper` | `drivers/misc/mediatek/dvfsrc` | 1.4M | 75 | ✓ |
| `mtk_cm_mgr` | `drivers/misc/mediatek/cm_mgr` | 368K | 32 | ✓ |
| `mtk_cm_ipi` | `drivers/misc/mediatek/cm_mgr` | 196K | 6 | ✓ |
| `mmqos_wrapper` | `drivers/misc/mediatek/mmqos` | 224K | 16 | ✓ |
| `mtk-scpsys` | `drivers/soc/mediatek` | 420K | 51 | ✓ |
| `mtk-scpsys-bringup` | `drivers/soc/mediatek` | 196K | 10 | ✓ |
| `mtk-scpsys-mt6895` | `drivers/soc/mediatek` | 264K | 7 | ✓ |
| `mtk-pm-domain-disable-unused` | `drivers/soc/mediatek` | 192K | 3 | ✓ |
| `mtk-socinfo` | `drivers/soc/mediatek` | 196K | 9 | ✓ |
| `mtk-mmdvfs-v3` | `drivers/soc/mediatek` | 500K | 93 | ✓ |
| `mtk-pmic-wrap` | `drivers/soc/mediatek` | 412K | 34 | ✓ |
| `mcupm_v3` | `drivers/misc/mediatek/mcupm/v3` | 544K | 41 | ✓ |
| `sspm_v3` | `drivers/misc/mediatek/sspm/v3` | 748K | 50 | ✓ |
| `tinysys-scmi` | `drivers/misc/mediatek/tinysys_scmi` | 304K | 12 | ✓ |
| `device-apc-common` | `drivers/soc/mediatek/devapc` | 336K | 38 | ✓ |
| `device-apc-mt6895` | `drivers/soc/mediatek/devapc` | 332K | 10 | ✓ |
| `soc_temp_lvts` | `drivers/thermal/mediatek` | 440K | 46 | ✓ |
| `thermal_interface` | `drivers/thermal/mediatek` | 552K | 89 | ✓ |
| `thermal_trace` | `drivers/thermal/mediatek` | 460K | 55 | ✓ |
| `cpuqos_v3` | `drivers/misc/mediatek/cache-auditor/cpuqos_v3` | 604K | 73 | ✓ |
| `touch_boost` | `drivers/misc/mediatek/performance/touch_boost` | 380K | 70 | ✗ 1 未闭合 |
| `powerhal_cpu_ctrl` | `drivers/misc/mediatek/performance/powerhal_cpu_ctrl` | 380K | 67 | ✗ 12 未闭合 |
| `mtk_pelt_hint` | `drivers/misc/mediatek/performance/pelt_hint` | 368K | 43 | ✗ 2 未闭合 |
| `mtk_fpsgo_v3` | `drivers/misc/mediatek/performance/fpsgo_v3` | 4.0M | 181 | ✗ 49 未闭合 |
| `mtk-mmdebug-vcp-stub` | `drivers/misc/mediatek/mmdebug` | 104K | 0 | ✓ |


> 说明：`und` 列是该 `.ko` 的未定义符号个数（都要靠内核或别的模块提供），
> `闭合` 列 = 这些未定义符号在本树 `out/Module.symvers` ∪ 全部 dm `.ko` 导出集合里**全部找得到**。

### 1.2 已恢复规则但暂缓产出（4 个，源码级原因）

| 模块 | 目录 | 规则状态 | 暂缓原因 |
|---|---|---|---|
| `mtk_perf_ioctl` / `mtk_ioctl_powerhal` / `mtk_ioctl_touch_boost` / `mtk_sbe_ioctl` / `mtk_perf_ioctl_magt` | `misc/mediatek/performance/perf_ioctl/` | Makefile **新建**，模块规则以注释保留 | `perf_ioctl.h` 用到 `struct render_fw_info` / `render_fps_info`，本树只有 `fpsgo_v8/base/include/fpsgo_frame_info.h` 有定义，`fpsgo_v3` 的同名头没有 → `array has incomplete element type`；`magt2fpsgo_get_fpsgo_frame_info` 原型与 v8 头不一致 → `redefinition` |
| `apusys` | `misc/mediatek/apusys/` | 规则已恢复（后又注释） | 编译通过但 `modpost: missing MODULE_LICENSE() in apusys.o` —— 复合模块的 `apusys-objs` 列表里没有任何带 MODULE_LICENSE 的目标（`core/apusys_core.c` 有但没被列入） |
| `md_cooling`（真实名字应是复合模块 `md_cooling_all`） | `thermal/mediatek/` | 规则以注释保留 | `md_cooling.c` 调 `exec_ccci_kern_func()`（CCCI/modem 侧导出），本树没编 ccci 模块 → 留 1 个未定义符号 |

### 1.3 参考有、我们仍缺（不在本轮授权范围 / 他人负责）

| 类别 | 目录 | 说明 |
|---|---|---|
| 被占用的目录（他人已改，未触碰） | `drivers/misc/mediatek/{smi,slbc,mmp,hwccf,aee,blocktag,tinysys_scmi,vcp}`、`drivers/soc/mediatek`（只追加缺失项） | 按 Lead 指示先看 `git status`：这些目录已有 `XAGA-PORT` 改动或已提交，本轮**只做未占用部分** |
| 显示链 | `drivers/gpu/drm/mediatek/mediatek_v2`、`mml`、`panel` | 约束禁止改 `drivers/gpu/`；`mediatek-drm` 仍缺内部符号（他人负责） |
| 相机链 | `misc/mediatek/cameraisp/*`、`media/platform/mtk-{isp,jpeg,vcodec}` | 同上，非开机路径 |
| 音频链 | `sound/soc/mediatek/{mt6895,common,audio_dsp}`、`codecs` | 同上 |
| 充电链余项 | `power/supply` 的 `MTK_PUMP_EXPRESS_*` 等 | 约束禁止改 `drivers/power/` |

---

## 2. 已恢复/新增的 Makefile-Kbuild（文件 + 行 + 原因）

> 全部改动都带 `XAGA-PORT:` 注释。行号指**改动落点**（注释块所在位置）。

| # | 文件 | 类型 | 原因（一句话） |
|---|---|---|---|
| 1 | `drivers/misc/mediatek/iommu/Makefile` | **新建** | OSS 删了整份 Makefile；补 `mtk-iommu-util` / `iommu-secure`(+dummy 二选一) / `iommu_debug`(复合) / `iommu_test` / `mtk_smmu_qos`；`mtk_smmu_qos.c` 走 trace 事件需 `-I$(src)` + `-DTRACE_INCLUDE_PATH=.` |
| 2 | `drivers/misc/mediatek/extcon/Makefile` | **新建** | 同上；`extcon-mtk-usb.c` include `mtk_charger.h` → 补 `-I.../drivers/power/supply`（父级约束禁止改 power 树，但加 `-I` 属于本目录 Makefile） |
| 3 | `drivers/misc/mediatek/mm_monitor/Makefile` | **新建** | 同上；`mtk-mm-monitor-controller.c` include `mtk-smmu-v3.h` → 补 `-I.../drivers/iommu/arm/arm-smmu-v3` |
| 4 | `drivers/misc/mediatek/Makefile` | 改 4 处 | ① 恢复 `mmqos/`、`mm_monitor/`（OSS 注释）；② 补挂 `iommu/`、`extcon/`（OSS 漏挂）；③ 恢复 `dvfsrc/`（helper） |
| 5 | `drivers/misc/mediatek/dvfsrc/Makefile` | 改 1 处 | 恢复 `mtk-dvfsrc-helper` 整段（`obj-` + `-objs` + 条件源）；补 `-I.../mediatek/mmdvfs/`（`<mtk-mmdvfs-debug.h>`）；**补 `dvfsrc-vsmr.o`**（否则留 `mtk_dvfsrc_vsmr_init/exit` 2 个未定义） |
| 6 | `drivers/misc/mediatek/cm_mgr/Makefile` | 改 1 处 | 恢复 `mtk_cm_mgr`（`-y := mtk_cm_mgr_common.o`）+ `mtk_cm_ipi` |
| 7 | `drivers/misc/mediatek/mmqos/Makefile` | 改 1 处 | 整份文件只有注释头 → 补 `mmqos_wrapper.o` + mtk-interconnect 头路径 |
| 8 | `drivers/misc/mediatek/mcupm/Makefile` | 改 1 处 | OSS 只挂 `v1/`（`CONFIG_MTK_PLAT_POWER_6893` 门控）；补 `v3/` |
| 9 | `drivers/misc/mediatek/mcupm/v3/Makefile` | 改 | 恢复 `mcupm_v3.ko` 复合规则（`common/mcupm_{helper,timesync,sysfs}.o` + `mcupm_{driver,plt,ipi}.o`）；**不能用注释里残留的 `../v2_1/*.o`**（与 v3 同名文件重复 → duplicate symbol） |
| 10 | `drivers/misc/mediatek/sspm/v3/Makefile` | 改 1 处 | 恢复 `sspm_v3.o`（`-y` 列表本身是完整的，只有 `obj-` 被注释） |
| 11 | `drivers/misc/mediatek/mmdebug/Makefile` | 改 | 整份只有 `-I` → 补 `mtk-mmdebug-vcp-stub.o`；**只编 stub 不编真实现**（两者导出同一组符号，同载会 `exports duplicate symbol`） |
| 12 | `drivers/soc/mediatek/Makefile` | 改 | ① `-I$(srctree)/drivers/soc/mediatek/` → `-I$(DEVICE_MODULES_PATH)/...`（主树没这目录）；② 取消 `mtk-pmic-wrap.o` 注释；③ 补 `mtk-scpsys.o` + `mtk-scpsys-bringup.o` + `mtk-scpsys-mt6895.o`、`mtk-pm-domain-disable-unused.o`、`mtk-socinfo.o`、`mtk-mmdvfs-v3.o` |
| 13 | `drivers/soc/mediatek/devapc/Makefile` | 改 | 9..111 行全是注释 → 恢复 `device-apc-common`（`devapc-mtk-multi-ao.c`）+ `device-apc-mt6895`（`devapc-mt6895.c`），并补 Kbuild 需要的 `-y` 复合声明；**只留 multi 一支**（legacy 版重复导出 `register_devapc_vio_callback`） |
| 14 | `drivers/thermal/mediatek/Makefile` | 改 | 恢复 `soc_temp_lvts.o`（LVTS 是 MT6895 的片上温度源）、`thermal_interface.o`、`thermal_trace.o`；补 `-I.../gpufreq/v2/include`（`thermal_interface.c` include `gpufreq_v2.h`）；`md_cooling` 暂缓（见 §1.2）。**注意**：注释不能插在 `ccflags-y += \` 续行中间，否则 make 报"配方在第一个目标前开始" |
| 15 | `drivers/misc/mediatek/performance/Makefile` | 改 | 恢复 `fpsgo_v3/` 挂载；补挂 `perf_ioctl/`、`powerhal_cpu_ctrl/`、`touch_boost/`、`pelt_hint/`（OSS 全部漏挂） |
| 16 | `.../performance/fpsgo_v3/Makefile` | 改 | 恢复 `mtk_fpsgo_v3.o`，并按 `BUILD.bazel` 的 `srcs` glob 用 `$(wildcard ...)` 展开 `-y` 列表（原来的 build.mk include 也被注释了）；补 `perf_ioctl/`、`$(srctree)/kernel`、`mediatek/` 头路径 |
| 17 | `.../performance/powerhal_cpu_ctrl/Makefile` | **新建** | 规则只在 `../BUILD.bazel`；补 `powerhal_cpu_ctrl.o` + `perf_ioctl/` 头路径 |
| 18 | `.../performance/touch_boost/Makefile` | **新建** | 同上；`-I$(src)`（trace events） |
| 19 | `.../performance/pelt_hint/Makefile` | **新建** | 同上；`mtk_pelt_hint-y := src/pelt_hint_main.o src/pelt_hint_sysfs.o`；补 `$(srctree)/kernel`（`sched/sched.h`） |
| 20 | `.../performance/perf_ioctl/Makefile` | **新建** | 规则只在 `../BUILD.bazel`（5 个 ko）；本轮以注释保留（§1.2），头路径已写全（`$(srctree)/kernel`、`mediatek/`（`sched/eas/eas_plus.h`）、`fpsgo_v3/base/include`） |

**修改的 `.c`：0 个**（约束要求尽量少动源码；本轮所有问题都在 Makefile 层解决，除 §1.2 的三个暂缓项需要源码工单）。

---

## 3. 产物 `.ko` 列表（路径 + 大小 + 符号验证）

见 §1.1 表格（33 个，合计约 **13 MB**；`mtk_fpsgo_v3.ko` 单个体积最大 4.0 MB）。
验证脚本（可复现）：

```bash
cd /home/zhaoqing412/pt/xaga6-12/xaga_kernel_6.12
NM=../prebuilts/clang/host/linux-x86/clang-r536225/bin/llvm-nm
# 提供者集合 = 内核导出 ∪ 全部厂商 .ko 导出
awk -F'\t' '{print $2}' out/Module.symvers | sort -u > /tmp/prov_kernel.txt
find kernel/kernel_device_modules-6.12 -name '*.ko' -print0 \
  | xargs -0 -n1 -P8 sh -c "$NM --defined-only -g \"\$0\" | awk '{print \$3}'" | sort -u > /tmp/prov_dm.txt
cat /tmp/prov_kernel.txt /tmp/prov_dm.txt | sort -u > /tmp/prov_all.txt
# 逐个核对
for f in kernel/kernel_device_modules-6.12/drivers/misc/mediatek/iommu/*.ko; do
  $NM -u "$f" | awk '{print $2}' | sort -u | comm -23 - /tmp/prov_all.txt | grep -v '^\.L' && echo "^ $f 有缺口"
done
```

本轮 29 个闭合模块的输出均为空（0 缺口）；4 个有缺口的模块已在表中标 ✗，并且**没有被任何白名单收进去之前不应发布**
（Android init 对任何一次 insmod 失败都会 `Attempted to kill init`）。

---

## 4. 空转配置项清单（`=m` 但没有任何 Makefile 会产出 `.ko`）

统计口径：`out/.config` 里 `=m` **且** 符号定义在 dm 树 Kconfig 里的符号（791 个），
逐个去 dm 树的 `Makefile`/`Kbuild` 里找引用：

| 分类 | 数量 | 含义 |
|---|---|---|
| 有生效规则 | 236 | 正常 |
| **只有注释掉的规则**（源码在、规则被注释） | **217** | 需要逐个恢复（本轮修掉其中 20 余个） |
| **完全无任何引用** | **338** | 多为其它平台的符号、或目录连 Makefile 都没有 |

### 4.1 「源码在 / 规则被注释」受影响目录 Top（按 `=m` 符号数）

| 目录 | `=m` 但规则被注释的符号数 | 备注 |
|---|---|---|
| `drivers/clk/mediatek/` | 88 | 绝大多数是其它平台（MT6886/6897/6983/6989/6993…）的 clk 变体，**不需要修** |
| `drivers/soc/mediatek/devapc/` | 17 | 本轮修掉 MT6895 需要的 2 个，其余是别的 SoC |
| `drivers/misc/mediatek/Makefile`（父级） | 17 | 本轮修掉 `mmqos/mm_monitor/dvfsrc`；剩余是 `MTK_AUDIO_IPI`、`MTK_ENABLE_GENIEZONE`、`MTK_CG_PEAK_POWER_THROTTLING` 等（他人/音频链） |
| `drivers/misc/mediatek/cm_mgr/` | 7 | 本轮修掉 `MTK_CM_MGR/MTK_CM_IPI`，其余是别的 SoC 变体 |
| `drivers/misc/mediatek/sched/` | 4 | `MTK_SCHEDULER`/`MTK_CPUFREQ_SUGOV_EXT`/`MTK_CORE_CTL`/`MTK_SCHED_GROUP_AWARE` → **建议下一批**（fpsgo 的 ko_deps） |
| `drivers/misc/mediatek/ise_trusty/`、`adsp/` | 4 + 4 | TEE/音频链，非开机路径 |
| `drivers/media/platform/mtk-dpe/` | 4 | 相机链 |
| `drivers/leds/` | 3 | `LEDS_MTK_PWM`/`LEDS_REGULATOR_VIBRATOR` → 振动/背光，建议下一批 |
| `drivers/misc/mediatek/performance/perf_ioctl/` | 3 | 本轮新建 Makefile，注释保留（§1.2） |
| `sound/soc/mediatek/common/` | 3 | 音频链 |
| 全树合计 | **139 个目录 / 318 个符号** | 其中**真正与 MT6895 相关**的约 40 个，已在本轮/待办清单里标出 |

### 4.2 「目录里连 Makefile 都没有」（本轮修掉 6 个）

| 目录 | 应有模块（来源：BUILD.bazel） | 本轮 |
|---|---|---|
| `drivers/misc/mediatek/iommu/` | mtk_iommu_util / iommu_secure / iommu_debug / iommu_engine / iommu_test / smmu_secure / mtk_smmu_qos / iommu_gz | ✅ 已建（5 个产出，其余按 Kconfig 门控） |
| `drivers/misc/mediatek/extcon/` | extcon-mtk-usb | ✅ 已建 |
| `drivers/misc/mediatek/mm_monitor/` | mtk-mm-monitor-controller / mm-monitor-platform-{8 平台} | ✅ 已建（只挂 mt6895） |
| `drivers/misc/mediatek/performance/{perf_ioctl,powerhal_cpu_ctrl,touch_boost,pelt_hint}/` | 8 个 ko | ✅ 已建（3 个产出，perf_ioctl 暂缓） |
| `drivers/misc/mediatek/devapc/` | （本树不存在该目录；devapc 在 `soc/mediatek/devapc/`） | — 目标已在 `soc/` 侧修好 |

### 4.3 其它类型的"空转"

| 现象 | 例子 | 说明 |
|---|---|---|
| 目录存在、`=m` 开、但 Makefile 里没有规则 | `drivers/misc/mediatek/mmdebug/`（仅 `-I`） | 本轮修好（stub） |
| 符号在 5.10 有、6.12 Kconfig 已删 | `CONFIG_MTK_LPM_MT6895`（在 `mt6895_overlay.config` 里） | 空转，`defconfig` 会报 `not in final .config`，属正常 |
| 父级只有 `obj-$(CONFIG_x) += subdir/` | `cache-auditor/`、`sspm/`、`mcupm/`、`mmauth/` | **build-vendor 的目录扫描会漏掉**，见 §0 的机制说明；建议后续给 `scripts/build-vendor.sh` 加"父级 descend 也要跟进"的处理，或统一改成 `make M=$DM modules` + 解决 duplicate-export 后一次构建 |

---

## 5. 未闭合的 4 个模块：缺口明细与后续工单

| 模块 | 缺失符号（示例） | 由谁提供 | 工单 |
|---|---|---|---|
| `mtk_fpsgo_v3` | 49 个：`fpsgo_get_cmd_fp`、`__cpu_pause_mask`、`flt_ctrl_force_set`、`change_dpt_support_driver_hook` … | `perf_ioctl` 家族、`ged`、`mediatek_v2/v1`、sched 内核补丁 | 先把 `perf_ioctl` 编译问题修好（§1.2），再逐个补 `ged`/`mediatek_v2` 导出 |
| `powerhal_cpu_ctrl` | 12 个：`cpufreq_set_cci_mode`、`powerhal_adpf_*` … | `sched`（`MTK_SCHEDULER` 等）、`perf_ioctl` | 恢复 `drivers/misc/mediatek/sched/Makefile` 的 4 条规则 |
| `mtk_pelt_hint` | 2 个：`magt2pelt_notify_pelt_hint_boost_fp`（perf_ioctl）、`__set_task_uest_weight_shift`（**内核 GKI 未导出**） | 前者 perf_ioctl；后者需要内核侧补导出 | 后者要进 KMI 白名单或改调用方式 |
| `touch_boost` | 1 个：`touch_boost_get_cmd_fp` | `perf_ioctl`（`mtk_perf_ioctl`） | 同 perf_ioctl 工单 |

> 结论：**这 4 个暂时不能进发布集**（会 Unknown symbol → init kill）。
> 它们都属于性能/调度域，不在"点亮"关键路径上；先把 `perf_ioctl` 修通，这 4 个会一起闭合。

---

## 6. 复现命令（单目录编译验证）

```bash
cd /home/zhaoqing412/pt/xaga6-12/xaga_kernel_6.12
DM=$PWD/kernel/kernel_device_modules-6.12
PATH=/home/zhaoqing412/pt/xaga6-12/prebuilts/clang/host/linux-x86/clang-r536225/bin:$PATH \
ARCH=arm64 LLVM=1 LLVM_IAS=1 MTK_PLATFORM=mt6895 KCONFIG_EXT_PREFIX=$DM/ \
DEVICE_MODULES_REL_DIR=../kernel/kernel_device_modules-6.12 \
DEVICE_MODULES_PATH='$(srctree)/../kernel/kernel_device_modules-6.12' \
make -C kernel O=$PWD/out M=$DM/drivers/misc/mediatek/iommu KBUILD_MODPOST_WARN=1 -j16 \
 KCFLAGS="-I$DM/include -I$DM/drivers/misc/mediatek/include -I$PWD/out/vendor-inc" modules
```

---

## 7. 待决 / 建议

1. **`build-vendor.sh` 的目录扫描要跟进父级 descend**：否则 `cache-auditor/cpuqos_v3`、`sspm/v3`、`mcupm/v3`、
   `mmdebug` 这类"父级目录才有规则"的模块会一直漏编（本轮是靠单目录 `M=` 手工补验证的）。
2. **`mtk-scpsys` 与内核 mainline `mtk-scpsys`**：主树的 `CONFIG_MTK_SCPSYS=y` 不含 mt6895 的 compatible，
   不与厂商模块抢；但若以后内核升级把 mt6895 加进 mainline，就要二选一（同名兼容性）。
3. **`mmdebug` 只编 stub**：真实现 `mtk-mmdebug-vcp.ko` 与 stub 重复导出同组符号，二者只能留一个（官方 alps 也只引 stub）。
4. **`perf_ioctl` 的头版本不一致**是 OSS 快照自身的版本错配（perf_ioctl 期望 v8 的 `struct render_fw_info`，
   旁边只有 v3 的 fpsgo）。建议要么把 perf_ioctl 对齐 fpsgo_v3，要么整体切到 fpsgo_v8 —— 需要一次源码评估。

---

## 8. 踩坑记录（两个会让"编过了又挂"的陷阱）

1. **`$(wildcard $(src)/*.c)` 会吃到 Kbuild 自己生成的 `*.mod.c`**
   现象：`fpsgo_v3` 第一次编成功，第二次编报 `ld.lld: error: duplicate symbol: __this_module`。
   原因：第一次编译会在同目录生成 `mtk_fpsgo_v3.mod.c`（里面定义 `__this_module`），
   而我用 `$(wildcard $(src)/*.c)` 展开源列表 —— 第二次就把它也编进了模块。
   修法：`mtk_fpsgo_v3-y := $(patsubst $(src)/%.c,%.o,$(filter-out %.mod.c,$(FPSGO_V3_SRC)))`。
   **凡是按 glob 拼 `-y` 列表的地方都要加 `filter-out %.mod.c`。**

2. **`out/vendor-inc/`（`scripts/make-vendor-incdir.py` 生成的合并头目录）会被优先命中**
   现象：`tinysys_scmi` 单独编译报 `out/vendor-inc/common.h:466: call to undeclared function 'cpu_of'`。
   原因：`KCFLAGS` 里 `-I$OUT/vendor-inc` 排在内核/厂商 include 之前，
   生成的 `common.h` 覆盖了 `drivers/misc/mediatek/include/mt-plat/common.h`，
   而生成件缺 `cpu_of` / `sched_feat` 的声明。
   结论：**单目录验证时不要把 `out/vendor-inc` 放在最前面**；正式构建（`scripts/build-vendor.sh`）
   把它放在末位才安全。这条也解释了为什么同一个模块"手工编能过、批量编报错"。

3. **注释不能插在 `ccflags-y += \` 续行中间**（`thermal/mediatek/Makefile` 踩过）：
   `#` 会截断续行，make 报 `*** 配方在第一个目标前开始`。注释要么写在整块上方，要么写在整个语句之后。
