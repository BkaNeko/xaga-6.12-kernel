# 07 - KMI 审计：厂商模块符号缺口与 GKI 合规（xaga / MT6895 / Linux 6.12.38）

> 目标形态：**严格 Android GKI**（GKI 内核 + 厂商模块在 `vendor_boot` / `vendor_dlkm`）。
> 本文是**纯静态分析**结果（未编译内核、未运行 `scripts/build.sh`），所有结论都给了可复现命令与输出摘要。
> 配套：脚本 [`../scripts/kmi-check.py`](../scripts/kmi-check.py) · 建议追加内容 [`../out/kmi-append.txt`](../out/kmi-append.txt)
> · 机器可读报告 `out/kmi-report.json`。

> **数据时点**：审计期间厂商树正在被并行编译（`nt36672c.ko` 于 14:08 出现并纳入统计），
> 因此本文数字对应"当时 `.ko` 快照 = 9 个"。模块增多后**重跑同一条命令**即可刷新，无需改脚本。

编号说明：`docs/README.md` 里 07 号原预留给"KMI gen5 与 GKI 合规"（`07-kmi.md`，他人负责）。
本文按 Lead 指派命名为 `07-kmi-audit.md`，两者主题重叠，**建议合并**（见 §6）。

---

## 0. 结论摘要（TL;DR）

| 项目 | 数值 / 结论 |
|---|---|
| 受检厂商模块 | **9 个 `.ko`**：`mca_{charge_mievent,event,log,sysfs}`、`regulator/{fan53870,wl28681c,wl28681c2,wl2868c}`、`input/touchscreen/NT36672C/nt36672c`；vermagic 均 `6.12.38-4k SMP preempt mod_unload modversions aarch64`，`license` 全为 GPL 系 |
| 未定义符号（去重） | **174**；其中 19 个是**模块之间**互相导出（`mca_*` 的 `__ksymtab_*`），真正要"外部提供"的 **169** 个 |
| 内核未导出（不在 `out/Module.symvers`） | **3**，全部是**厂商模块之间**的符号（`mi_disp_*`、`get_lockdown_info_for_nvt`，由显示模块导出）→ **不是 KMI 问题** |
| 不在 mtk KMI 清单（`gki/aarch64/symbols/mtk`） | **5** = 2 个可追加（`mem_alloc_profiling_key`、`simple_strtol`）+ 3 个厂商自有符号（禁止写入 KMI） |
| 内核符号是否都在 GKI ABI（`abi.stg`） | **169 − 3 = 166 个内核符号 100% 命中 ABI**；`abi.stg` 唯一缺的就是那 3 个厂商自有符号 ✔ |
| 是否需要扩白名单 | **需要，且只有 2 条**：`mem_alloc_profiling_key`、`simple_strtol`（已写入 `out/kmi-append.txt`） |
| 平台专有符号（`mt6895*` / `mtk_*`） | KMI 清单与 `abi.stg` 里**各 0 条** —— 清单是跨平台通用符号集合 |
| 最大风险（非符号缺口） | 本地 `out/.config` 关掉了 `CONFIG_RUST` 与 `CONFIG_DEBUG_INFO_BTF`，导致 **7 个 GKI ABI 符号在本地产物中不存在**（§5.2）；本地产物**不等价于认证 GKI** |

---

## 1. 这套 6.12 树的 KMI 机制

### 1.1 实际文件布局（与任务描述里的路径不同，以本表为准）

任务给的 `kernel-6.12/android/abi_gki_aarch64*`、`kernel-6.12/android/gki_aarch64_modules` 在本树里**都不存在**：
`kernel-6.12/` 是 ACK `android16-6.12` 的 **kernel/common 侧**，6.12 起符号清单改成 Kleaf 的
"一平台一文件"布局（`gki/aarch64/symbols/<partner>`），ABI 快照改为单个 stg 文件。

| 用途 | 任务里写的路径 | **本树真实路径** | 规模 |
|---|---|---|---|
| GKI 基础 KMI 清单 | `kernel-6.12/android/abi_gki_aarch64` | `kernel-6.12/gki/aarch64/symbols/base` | 3 条 |
| **MTK 侧 KMI 清单（正式，唯一可信）** | `kernel-6.12/android/abi_gki_aarch64_mtk` | **`kernel-6.12/gki/aarch64/symbols/mtk`** | 3811 条 |
| 小米侧 KMI 清单 | — | `kernel-6.12/gki/aarch64/symbols/xiaomi` | 449 条 |
| GKI ABI 定义（含每个符号 CRC） | `kernel-6.12/android/abi_gki_aarch64.stg` | **`kernel-6.12/gki/aarch64/abi.stg`**（+ `abi.stg.allowed_breaks`） | 9595 个 `elf_symbol` |
| GKI 模块清单（原 `gki_aarch64_modules`） | `kernel-6.12/android/gki_aarch64_modules` | `kernel-6.12/modules.bzl`（`get_gki_modules_list()`，`BUILD.bazel:96` `write_file` 生成 `gki/aarch64/system_dlkm_modules`） | — |
| 受保护模块清单 | — | `kernel-6.12/modules.bzl:213 get_gki_protected_modules_list()` → `gki/aarch64/protected_module_names` | — |
| **MTK legacy 清单（旧流程，已过期）** | — | `kernel_device_modules-6.12/android/abi_gki_aarch64_mtk` | 2552 条 |
| MTK legacy ABI XML | — | `kernel_device_modules-6.12/android/abi_gki_aarch64.xml` | 12.6 MB |
| MTK 额外放行清单 | — | `kernel_device_modules-6.12/KMI_white_list` | 31 条 |

`KMI_GENERATION=5`：`kernel-6.12/build.config.constants:2`。

### 1.2 机制要点（每条带 路径:行号）

1. **GKI 内核的实际导出集合 = `base` ∪ 32 个 partner 清单，并在构建时裁剪。**

   `kernel-6.12/BUILD.bazel:245` `common_kernel(name = "kernel_aarch64", ...)`：

   - `:262` `kmi_symbol_list = "gki/aarch64/symbols/base"`（仅 3 条：`module_layout`、`__put_task_struct`、`utf8_data_table`）
   - `:248` `additional_kmi_symbol_lists = [":aarch64_additional_kmi_symbol_lists"]`，该 filegroup 在 `:180-215`，
     逐个列出 partner 清单 32 条，**`:198` = `gki/aarch64/symbols/mtk`**
   - `:269` `trim_nonlisted_kmi = True`；`:261` `kmi_enforced = True`；`:263` `kmi_symbol_list_strict_mode = True`
   - `:247` `abi_definition_stg = "gki/aarch64/abi.stg"`
   - 布局口径见 `kernel-6.12/gki/README.md:24-33`（`base` 是 ABI 安全所需最小集合；`symbols/$partner` 由 partner 维护；`abi.stg` 是被跟踪的 ABI）

   ⇒ 实测：`gki/aarch64/symbols/*` 的并集 = **9595**，与 `abi.stg` 的 `elf_symbol` 数 **9595 完全一致**（§2.5）。

2. **`abi_gki_aarch64_mtk`（现 `gki/aarch64/symbols/mtk`）= MTK 这一方的"我要从内核拿这些符号"清单，
   它是 partner 清单而非独立 ABI；它只干两件事：**

   - 被并进 GKI 的 KMI 参与裁剪：`kernel-6.12/BUILD.bazel:198`
   - 作为**厂商模块构建**时的 KMI 白名单：`kernel_device_modules-6.12/BUILD.bazel:19`
     `mgk_kmi_symbol_list = "//kernel-6.12:gki/aarch64/symbols/mtk"` → `:110` `symbol_list = ...` → `:81` `define_mgk(...)`

   与 `abi_gki_aarch64` 的关系：**6.12 把单一 `abi_gki_aarch64` 拆成 `symbols/base` + `symbols/<partner>`**；
   旧的 `kernel_device_modules-6.12/android/abi_gki_aarch64` 现在只剩 2 条（`module_layout`、`__put_task_struct`），
   是 legacy 壳子。**唯一可信清单就是 `symbols/mtk`。**

3. **模块符号校验发生在 `modpost` 那一步，形式是"裁剪 + 违规检查"；编译 `.ko` 时不会因缺符号报错。**

   - 裁剪开关：`kernel-6.12/Makefile:1209-1212`（`CONFIG_TRIM_UNUSED_KSYMS` ⇒ 强制 `KBUILD_MODULES := 1`，要先编模块才知道保留哪些导出）
   - 白名单入口（ACK 给 modpost 打的补丁）：`kernel-6.12/scripts/mod/modpost.c:2318` `case 'u': unused_exports_white_list = optarg;`，
     处理函数 `modpost.c:1746 handle_white_list_exports()`，输出 `modpost.c:2252 write_permitted_imports_c_file()`，
     由 `modpost.c:2376-2381` 的 `if (trim_unused_exports)` 触发，产出 `.vmlinux.permitted-imports.c`（`Makefile:1553` 见 CLEAN_FILES）
   - 违规检查：Kleaf 的 `kmi_symbol_list_violations_check`。本树直接证据是厂商 `build.sh` 需要**显式关掉**它：
     `kernel_device_modules-6.12/build.sh:40` `--nokmi_symbol_list_violations_check`
   - 因此"漏符号"的后果是 **运行时 `Unknown symbol ... (err -2)` 加载失败**，或 Kleaf 侧检查失败；
     **不是编译错误** —— 这正是本次静态审计的意义。

4. **`KMI_white_list`（`kernel_device_modules-6.12/KMI_white_list`，31 条）是 MTK 自己的"额外放行"清单**：
   语义为"这些符号即使不在 KMI 清单里也允许厂商模块引用"（内容如 `cfg80211_*`、`drm_dp_*`、`usb_phy_generic_*`、`v4l2_flash_*`）。
   接线：`kernel_device_modules-6.12/BUILD.bazel:21` → `:112` `KMI_white_list = ...` 传入 `define_mgk`。

   ⚠️ 两点必须说明：
   - `define_mgk` 的实现（`//build/bazel_mgk_rules:mgk.bzl`）与 Kleaf 本体（`build/`、`tools/bazel`）**不在本仓库**，
     本树只能看到"传参"看不到"消费"；
   - 因此在**当前项目实际使用的 legacy `make` 流程（`scripts/build.sh`）里，`KMI_white_list` 完全不生效**，
     它只影响 Kleaf/Soong 侧 mgk 构建。**不要把符号只加到 `KMI_white_list` 就以为解决了 KMI 问题。**

5. **ABI 的"真值"在 `abi.stg`（带 CRC），不在 `Module.symvers`。**
   `abi.stg` 每条 `elf_symbol` 形如：
   ```
   elf_symbol { id: 0x53620815  name: "mem_alloc_profiling_key"  is_defined: true
                symbol_type: OBJECT  crc: 0x8ee1928d  type_id: 0x8e47c273
                full_name: "mem_alloc_profiling_key" }
   ```
   与本地 `out/Module.symvers` 同名 CRC `0x8ee1928d` 一致 ⇒ 本地构建与 GKI ABI **版本对齐**，
   `CONFIG_MODVERSIONS=y` 下 CRC 必须逐条匹配，否则**加载报 CRC mismatch（vermagic 相同也救不了）**。
   ABI 更新流程：`kernel_device_modules-6.12/build_abi.sh:29-30`
   （`...:mgk_64_k612.user_<scope>_abi_update_symbol_list` + `//kernel-6.12:kernel_aarch64_abi_update`）。

### 1.3 一句话回答"模块符号校验在哪一步"

> 编 `.ko` 时的 `modpost` **不做 KMI 判定**。KMI 判定 = 内核侧 `modpost -t -u <white_list>` 裁剪导出
> （`modpost.c:2318/1746/2252`）+ 厂商侧 Kleaf `kmi_symbol_list_violations_check`（本树 `build.sh:40` 把它关掉了）。
> 所以"漏符号"会在**加载时**才炸。

---

## 2. 实测：现有厂商 `.ko` 的符号缺口

### 2.1 环境与关键前提

```bash
NM=/home/zhaoqing412/pt/xaga6-12/prebuilts/clang/host/linux-x86/clang-r536225/bin/llvm-nm
$NM --version | head -2                      # LLVM version 19.0.1
wc -l out/Module.symvers                     # 17704  (10799 GPL + 6905 普通)
grep -n 'TRIM_UNUSED_KSYMS' out/.config      # 876: # CONFIG_TRIM_UNUSED_KSYMS is not set
grep -c '^CONFIG_MODVERSIONS=y' out/.config  # 1
strings kernel_device_modules-6.12/drivers/power/mca/mca_event.ko | grep -E '^(vermagic|license)='
```

> ⚠️ **关键前提**：`out/Module.symvers` 是**本地全配置、未裁剪**构建（17704 个导出），
> 而认证 GKI 只导出 `abi.stg` 的 **9595** 个。二者相差 8116 条"本地有、GKI 没有"的符号。
> ⇒ `Module.symvers` 只能回答"这棵树能不能编过"，**不能回答"认证 GKI 上能不能加载"**。
> 本文因此做**三组对照**：`Module.symvers` / MTK KMI 清单 / `abi.stg`。

### 2.2 逐模块结果（`scripts/kmi-check.py` 实际输出）

```bash
python3 scripts/kmi-check.py \
  --symvers out/Module.symvers \
  --ko-dir kernel_device_modules-6.12 \
  --kmi-list kernel-6.12/gki/aarch64/symbols/mtk \
  --check-platform-symbols --vendor-src kernel_device_modules-6.12 \
  --json-out out/kmi-report.json --append-out out/kmi-append.txt
```

| 模块 | 未定义符号 | 需外部提供 | 内核未导出 | 不在 mtk KMI | vermagic |
|---|---:|---:|---:|---:|---|
| `nt36672c.ko`（触摸屏 NVT36672C） | 116 | 116 | 3 | 5 | 6.12.38-4k … aarch64 |
| `mca_charge_mievent.ko` | 0 | 0 | 0 | 0 | 同上 |
| `mca_event.ko` | 20 | 16 | 0 | 1 | 同上 |
| `mca_log.ko` | 23 | 18 | 0 | 1 | 同上 |
| `mca_sysfs.ko` | 32 | 32 | 0 | 1 | 同上 |
| `fan53870.ko` | 24 | 24 | 0 | 0 | 同上 |
| `wl28681c.ko` | 33 | 33 | 0 | 0 | 同上 |
| `wl28681c2.ko` | 35 | 35 | 0 | 0 | 同上 |
| `wl2868c.ko` | 43 | 43 | 0 | 0 | 同上 |
| **合计（去重）** | **174** | **169** | **3** | **5** | — |

说明：
- `mca_charge_mievent.ko` 是纯导出模块（`__ksymtab_mca_charge_mievent_{report,set_state}`），0 个未定义符号；
- "174 → 169" 的差额 19 = 4 个 `mca_*` 模块**互相导出**的符号（`mca_event_block_notify*`、`mca_log_*`、`mca_sysfs_*` 等），
  与内核 ABI 无关，脚本已自动扣除；交叉验证：`wc -l kernel_device_modules-6.12/Module.symvers` = **19**。

### 2.3 "内核未导出" 的 3 个符号：全是**厂商自有符号**，不是 KMI 问题

```
二、内核未导出的符号（Module.symvers 里没有）
------------------------------------------------------------------
  get_lockdown_info_for_nvt        <- nt36672c
  mi_disp_register_client          <- nt36672c
  mi_disp_unregister_client        <- nt36672c

三之二 内核未导出（MUST NOT 写进 KMI 清单，需由厂商模块/内核源码提供）: 3 个
  get_lockdown_info_for_nvt   MISSING  <- nt36672c
      provider: kernel_device_modules-6.12/drivers/gpu/drm/mediatek/mediatek_v2/mi_disp/mi_dsi_panel.c:1262
                .../mediatek_v2/v1/mi_disp/mi_dsi_panel.c:1152
  mi_disp_register_client     MISSING  <- nt36672c
      provider: .../mediatek_v2/mi_disp/mi_disp_notifier.c:22
  mi_disp_unregister_client   MISSING  <- nt36672c
      provider: .../mediatek_v2/mi_disp/mi_disp_notifier.c:35
```

（`--vendor-src` 自动定位到的 `EXPORT_SYMBOL` 出处，已核对源码）

判定：这 3 个符号由**显示模块 `mediatek_v2`（`mi_disp`）** 导出，而显示模块目前**还没编出 `.ko`**
（见 `03-build.md` 的"显示模块遗留问题"）。因此：
- **绝不能**把它们加进 KMI 清单（内核里没有这个符号，加了也没用）；
- 正确解法是**把 `nt36672c.ko` 与显示模块放进同一分区**（并保证加载顺序：显示模块先加载），
  或让触摸屏驱动在拿不到符号时降级；如果显示模块被判为"内核模块"（进 `vendor_dlkm`）而触摸屏要进 `vendor_boot`，
  则会构成**跨分区依赖**，加载顺序无法保证 —— 这是 `vendor_boot` / `vendor_dlkm` 分拣时**必须检查**的点。

### 2.4 需要追加进 KMI 清单的符号 = **2 个**

```
三之一 内核已导出、但清单里没有（可追加进 KMI 清单）: 2 个
  mem_alloc_profiling_key   EXPORT_SYMBOL   <- mca_event, mca_log, mca_sysfs, nt36672c
  simple_strtol             EXPORT_SYMBOL   <- nt36672c

四、建议追加到 KMI 符号清单的条目
[abi_symbol_list]
  mem_alloc_profiling_key
  simple_strtol
```

依据（`out/Module.symvers`）：
```
0x8ee1928d  mem_alloc_profiling_key  vmlinux  EXPORT_SYMBOL
0x2ee3d255  simple_strtol            vmlinux  EXPORT_SYMBOL
```
- `mem_alloc_profiling_key`：来自 `kernel-6.12/include/linux/alloc_tag.h`（`CONFIG_MEM_ALLOC_PROFILING=y`，`out/.config:8024`），
  是 **GKI 核心符号**，已在 `abi.stg`（`abi.stg:481443`，CRC 与本地一致）；
  `symbols/mtk` 漏登，但 `amlogic/pixel/exynos/imx/mtktv/rockchip/trusty/virtual_device/db845c/fips140/pixel_watch/rtkstb/exynosauto` 等 partner 清单都有它。
  **任何用到内存分配的模块都会引用它** → 只要内核按"只有 mtk 清单"裁剪，`mca_event/mca_log/mca_sysfs/nt36672c` 全部加载失败。
- `simple_strtol`：6.12 里同样是 `EXPORT_SYMBOL`，`symbols/mtk` 里只登了 `simple_strtoul`，漏了 `simple_strtol`（触摸屏驱动用）。

落盘文件（**未改动 `kernel-6.12/` 任何文件**）：
```
$ cat out/kmi-append.txt
# kmi-check.py 生成的建议追加条目
# symvers=out/Module.symvers
# kmi-list=kernel-6.12/gki/aarch64/symbols/mtk
# ko-dirs=kernel_device_modules-6.12
# 可追加符号数（内核已导出）=2
# 注意: 下列符号内核未导出，禁止写入 KMI 清单，须由厂商模块提供:
#   - get_lockdown_info_for_nvt
#   - mi_disp_register_client
#   - mi_disp_unregister_client
[abi_symbol_list]
  mem_alloc_profiling_key
  simple_strtol
```

正确落法：把两行按**字典序 + 两空格缩进**插进 `kernel-6.12/gki/aarch64/symbols/mtk`
（`kmi_symbol_list_strict_mode` 校验格式），再走 `abi_update_symbol_list` / `kernel_aarch64_abi_update` 更新 `abi.stg`（本次不执行）。

### 2.5 三套清单对照（说明"选错清单"的代价）

| 清单 | 条数 | 其中内核实际导出 | 需追加的符号数 | 备注 |
|---|---:|---:|---:|---|
| `out/Module.symvers` | 17704 | —（即全集） | **2**（缺口在此不可见，它总有符号） | 本地全配置未裁剪；含 8116 条非 GKI ABI 符号 |
| `gki/aarch64/symbols/base` | 3 | 3 | **169** | 只用 base ⇒ 169 全缺，证明"base 不是给厂商模块用的" |
| **`gki/aarch64/symbols/mtk`（正式）** | **3811** | 3811（100%） | **2** | 全部命中本地导出，且 **100% ⊆ `abi.stg`** |
| `kernel_device_modules-6.12/android/abi_gki_aarch64_mtk`（legacy） | 2552 | 2398（154 条已不存在） | **19** | **5.15 时代清单，已过期** |
| `gki/aarch64/symbols/xiaomi` | 449 | — | 169 | 小米清单只覆盖自家需求 |
| **`gki/aarch64/abi.stg`（GKI ABI）** | **9595** | — | **3**（且这 3 个是厂商自有符号） | ← 真正决定"认证 GKI 上能否加载"的集合 |

- 内核提供的 166 个符号 **100% 在 `abi.stg` 内**（`169 − 3 = 166`）⇒ 认证 GKI 上不存在"内核侧符号缺失"。
- legacy 清单的 16 条内核侧缺口（若继续走 legacy `KMI_SYMBOL_LIST` 路径必须补）：
  `__copy_overflow, __flush_workqueue, __fortify_panic, __kmalloc_cache_noprof, __kmalloc_large_noprof,
  __kmalloc_noprof, __list_add_valid_or_report, __list_del_entry_valid_or_report, alt_cb_patch_nops,
  class_create, device_wakeup_disable, device_wakeup_enable, mem_alloc_profiling_key, of_get_named_gpio,
  simple_strtol, simple_strtoul`
- 两张 mtk 清单差集：`A∩B = 2237`、`A-only = 315`、`B-only = 1574`；`A-only` 里 **154 条内核根本不导出**
  （如 `__alloc_pages`→`__alloc_pages_noprof`、`__class_create`→`class_create` 这类改名），`A` 相对 `abi.stg` 共 **174 条**不在 ABI 内。
  ⇒ **废弃 legacy 清单，统一以 `kernel-6.12/gki/aarch64/symbols/mtk` 为准。**

---

## 3. 复现命令（全部只读，不编译）

```bash
cd /home/zhaoqing412/pt/xaga6-12/xaga_kernel_6.12
NM=/home/zhaoqing412/pt/xaga6-12/prebuilts/clang/host/linux-x86/clang-r536225/bin/llvm-nm

# ① 单模块未定义符号
$NM -u --format=posix kernel_device_modules-6.12/drivers/regulator/wl28681c.ko | head

# ② 模块之间互相导出的符号（验证 19 条内部符号）
$NM --format=posix kernel_device_modules-6.12/drivers/power/mca/mca_sysfs.ko | grep '^__ksymtab_'

# ③ 一键全量报告（本文所有表格来源；返回码 1 = 有缺口）
python3 scripts/kmi-check.py \
  --symvers out/Module.symvers --ko-dir kernel_device_modules-6.12 \
  --kmi-list kernel-6.12/gki/aarch64/symbols/mtk \
  --check-platform-symbols --vendor-src kernel_device_modules-6.12 \
  --json-out out/kmi-report.json --append-out out/kmi-append.txt

# ④ 换清单对照（§2.5）
python3 scripts/kmi-check.py --symvers out/Module.symvers --ko-dir kernel_device_modules-6.12 \
  --kmi-list kernel-6.12/gki/aarch64/symbols/base --no-fail                          # 169 缺
python3 scripts/kmi-check.py --symvers out/Module.symvers --ko-dir kernel_device_modules-6.12 \
  --kmi-list kernel_device_modules-6.12/android/abi_gki_aarch64_mtk --no-fail         # 19 缺（legacy）
# 想看"内核未导出"的符号该由谁导出，加定位：
#   --vendor-src kernel_device_modules-6.12

# ⑤ 单个符号是否在 GKI ABI 内 / CRC 是否一致
grep -A6 'name: "mem_alloc_profiling_key"' kernel-6.12/gki/aarch64/abi.stg
grep -P '\tmem_alloc_profiling_key\t' out/Module.symvers

# ⑥ 模块版本/签名信息
strings kernel_device_modules-6.12/drivers/power/mca/mca_event.ko | grep -E '^(vermagic|license|depends)='
```

`kmi-check.py` 的判定口径（避免误读）：
1. 未定义 = `llvm-nm -u` 的 `U` 且是合法 C 标识符；
2. 外部符号 = 未定义 − 本批 `.ko` 自己导出的 `__ksymtab_<name>`；
3. 内核未导出 = 外部符号 − `Module.symvers`；
4. 不在 KMI = 外部符号 − KMI 清单并集，**再二分**为"可追加（内核已导出）"与"禁止追加（内核未导出）"。

---

## 4. 平台专有符号检查（`mt6895` / `mtk_`）与对 xaga 的影响

### 4.1 实测（全为 0）

```bash
grep -c 'mt6895' kernel-6.12/gki/aarch64/symbols/mtk                          # 0
grep -c 'mtk_'   kernel-6.12/gki/aarch64/symbols/mtk                          # 0
grep -oE 'mt6[0-9]{3}' kernel-6.12/gki/aarch64/symbols/mtk | sort -u | wc -l  # 0
grep -c 'mt6895' kernel_device_modules-6.12/android/abi_gki_aarch64_mtk       # 0
grep -c 'mt6895' kernel-6.12/gki/aarch64/abi.stg                              # 0
```

`--check-platform-symbols` 输出：
```
五、KMI 清单中的平台专有符号 (mtXXXX*) / mtk_ 前缀
  mtXXXX* 符号数: 0   mtk_* 符号数: 0   清单总数: 3811
    未发现任何 mtXXXX 平台专有符号 —— 清单为跨平台通用符号集合
```

### 4.2 判断：**GKI 侧本来就不覆盖平台专有符号，这对 xaga 是"正常且正确"的**

1. MTK 清单从来不是"新平台专属集合"，而是**所有 MTK 平台共用的内核符号需求集**（3811 条全是 `regmap_*`/`devm_*`/`i2c_*`/`drm_*`/`cfg80211_*` 之类通用符号）。平台差异不体现在符号名上。
2. MT6895 的平台代码**不在 GKI 里**：`kernel_device_modules-6.12/mt6895/`（本树 15 个平台目录之一：
   `mt6761/65/68/81/89/6833/6853/6855/6858/6877/6881/6893/6895/6991/6993`）全部编成**厂商模块**，
   它们之间互相引用的 `mtk_*` / `mt6895_*` 由厂商模块自己导出（本次实测：4 个 `mca_*` 模块互相提供 19 个符号就是实例），
   **不需要也不应该进 KMI**。
3. ⇒ 对 xaga 的影响：
   - 符号层面**不存在"平台专属符号缺失"风险**；
   - 真实风险只有两类：(a) 通用内核符号没登进 mtk 清单（本次仅 2 条，其中 1 条是 `mem_alloc_profiling_key` 这种全员通用符号）；
     (b) 平台驱动在 6.12 上依赖了被删除/改名的内核 API（属源码移植问题，见 `02-dt-port.md` / `04-config-audit.md`），与 KMI 机制无关。
4. ⚠️ **反向警告：不要为 xaga 往 `symbols/mtk` 里塞平台符号**。该文件被 `BUILD.bazel:180-215` 与其他 31 个 partner 清单一并进 GKI KMI，
   多登一条 = 给**所有 MTK 设备的认证 GKI ABI 多开放一个导出**（需 ABI review + `abi_update`）。
   加符号的门槛应是"GKI 核心导出 + 厂商模块确实需要"，§2.4 的两条正好满足。

---

## 5. GKI 认证层面的风险提示

### 5.1 认证判据 = KMI 集合 + CRC，不是"能编过"

- 判据：`abi.stg`（9595 符号 + 每个符号 CRC）+ `KMI_GENERATION=5`（`build.config.constants:2`）。
- 任何 `EXPORT_SYMBOL*` 增删改都会让 `kernel_aarch64_abi_update` 产生 diff，需要 ABI 评审（`abi.stg.allowed_breaks` 是有意破坏的登记处）。
- 厂商模块 `modversions` CRC 必须与认证 GKI 一致（`CONFIG_MODVERSIONS=y`，9 个模块 vermagic 都带 `modversions`）。

### 5.2 本地产物 ≠ 认证 GKI（**本次最重要的风险**）

`abi.stg` 里有 **7 个符号在本地产物 `out/Module.symvers` 中不存在**：

```
__scx_ops_enabled, __scx_switched_all, ext_sched_class,               # sched_ext
ashmem_area_name, ashmem_area_size, ashmem_area_vmfile, is_ashmem_file # ashmem rust exports
```

根因（`out/.config` vs `kernel-6.12/arch/arm64/configs/gki_defconfig`）：

| 特性 | gki_defconfig | out/.config（本地） | 后果 |
|---|---|---|---|
| `CONFIG_RUST` / `CONFIG_ASHMEM_RUST` | `=y`（`gki_defconfig:56,624`） | `# CONFIG_RUST_DETECTION is not set`（`out/.config:8645`）、`CONFIG_RUSTC_VERSION=0` | `drivers/staging/android/ashmem_rust_exports.c` 不编译 → 丢 4 个 ABI 符号；`CONFIG_ANDROID_BINDER_IPC_RUST` 同样失效 |
| `CONFIG_DEBUG_INFO_BTF` | `=y`（`gki_defconfig:788`） | `# CONFIG_DEBUG_INFO_BTF is not set`（`out/.config:7937`） | `CONFIG_SCHED_CLASS_EXT` 依赖 `BPF_SYSCALL && BPF_JIT && DEBUG_INFO_BTF`（`kernel-6.12/kernel/Kconfig.preempt:136-138`）→ 被 olddefconfig 关掉 → 丢 3 个 ABI 符号 |

⇒ 结论与动作：
- 本地 `make Image modules` 得到的内核**不是 ABI 完备的 GKI**：只有 9588/9595 个 ABI 符号，
  且多出 8116 个非 ABI 导出（`CONFIG_TRIM_UNUSED_KSYMS` 未开）。
- 要产出可认证 GKI，必须：补 Rust 工具链（`RUSTC_VERSION` 非 0）+ `pahole`/`DEBUG_INFO_BTF`，
  并按 `BUILD.bazel:245-270` 的 `kmi_symbol_list` + `trim_nonlisted_kmi=True` 语义构建
  （等价 Kleaf `//kernel-6.12:kernel_aarch64`；本仓库缺 `build/` 与 `tools/bazel`，**当前跑不了**）。
- 缓解：本次 9 个模块**不依赖**这 7 个符号（166 个内核符号全部在 ABI 内），所以现状可加载；
  但一旦引入依赖 Rust binder / sched_ext 的模块，本地验证会**漏报**。

### 5.3 其他风险

1. **KMI 违规检查事实上没在跑**：`build.sh:40` 显式 `--nokmi_symbol_list_violations_check`；legacy `make` 路径
   （`scripts/build.sh` 的 `kernel`/`vendor`，`:135`/`:139`）只有 `modpost` 的"符号未解析"检查，`CONFIG_TRIM_UNUSED_KSYMS` 未开
   ⇒ **符号缺口拦不住构建**。建议把 `scripts/kmi-check.py` 接进 `scripts/build.sh`（`wire-check` 或 `vendor` 之后），返回码即闸门。
2. **`vendor_boot` / `vendor_dlkm` 分拣**：`vendor_boot` 内模块只能依赖"内核 + vendor_boot 内同时存在的模块"。
   本次依赖链：`mca_log → mca_event → mca_sysfs`（同组同分区 OK）、`mca_charge_mievent` 独立、
   **`nt36672c → 显示模块（mi_disp_*）` 是新的跨模块依赖**，分拣时必须一起判定（见 §2.3）。
3. **清单维护协议**：`symbols/mtk` 是 partner 维护的共享文件，追加符号走
   `abi_update_symbol_list` + `kernel_aarch64_abi_update`（`build_abi.sh:29-30`），**不要手改 `abi.stg`**；
   也不要再往 legacy `android/abi_gki_aarch64_mtk` 加东西（已过期，154 条死符号）。
4. **覆盖范围**：当前只有 9 个 `.ko`（充电 `mca`、4 个 regulator、1 个触摸屏）。显示（`mediatek_v2`）、相机（`mtkcam`）、
   connectivity（wlan/bt/gps）、GPU、`fpsgo`、`met_drv`、`udc`、`hbt` 等模块**尚未产出 `.ko`，其缺口未被覆盖**。
   等 `./scripts/build.sh vendor` 出全量后重跑 §3③ 即得完整列表（脚本递归，不用改）。

---

## 6. 待决事项（需要 Lead 拍板）

1. **文档编号冲突**：本文 `07-kmi-audit.md` 与 `docs/README.md` 预留的 `07-kmi.md`（"KMI gen5 与 GKI 合规"）主题重叠，建议合并/改名并在索引登记。
2. **是否正式提交这 2 条符号**到 `kernel-6.12/gki/aarch64/symbols/mtk`
   （需 ABI 流程 + AOSP mtk partner 清单评审；本文只写了 `out/kmi-append.txt`，未改内核树任何文件）。
3. **`nt36672c` 与显示模块的分区方案**：两者是否都进 `vendor_dlkm`？若触摸屏必须在 `vendor_boot`，需要改代码解耦 `mi_disp_*` 依赖。
4. **是否把 `scripts/kmi-check.py` 接入 `scripts/build.sh`** 作为 GKI 合规闸门（建议在 `vendor` 目标之后调用）。
5. **Rust / DEBUG_INFO_BTF 工具链**是否在本项目内补齐（决定能否产出 ABI 完备的 GKI）。

---

## 附录 A：169 个"需外部提供"的符号全表（实测）

> 生成方式：`scripts/kmi-check.py --vendor-src ...`（表格由脚本数据渲染）。
> "在 `symbols/mtk` 中" 列的 `n/a` 表示该符号**内核根本没导出**（厂商自有符号，禁止写入 KMI 清单）。

| 符号 | 内核导出类型 | 在 `symbols/mtk` 中 | 使用该符号的模块 |
|---|---|---|---|
| `__arch_copy_from_user` | EXPORT_SYMBOL | yes | mca_sysfs, nt36672c |
| `__arch_copy_to_user` | EXPORT_SYMBOL | yes | nt36672c |
| `__check_object_size` | EXPORT_SYMBOL | yes | mca_sysfs, nt36672c |
| `__const_udelay` | EXPORT_SYMBOL | yes | nt36672c |
| `__copy_overflow` | EXPORT_SYMBOL | yes | nt36672c |
| `__devm_regmap_init_i2c` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `__flush_workqueue` | EXPORT_SYMBOL | yes | nt36672c |
| `__fortify_panic` | EXPORT_SYMBOL | yes | mca_event, nt36672c |
| `__init_rwsem` | EXPORT_SYMBOL | yes | mca_event |
| `__init_swait_queue_head` | EXPORT_SYMBOL | yes | nt36672c |
| `__init_waitqueue_head` | EXPORT_SYMBOL | yes | nt36672c |
| `__kmalloc_cache_noprof` | EXPORT_SYMBOL | yes | mca_event, mca_log, mca_sysfs, nt36672c |
| `__kmalloc_large_noprof` | EXPORT_SYMBOL | yes | nt36672c |
| `__kmalloc_noprof` | EXPORT_SYMBOL | yes | mca_sysfs, nt36672c |
| `__list_add_valid_or_report` | EXPORT_SYMBOL | yes | mca_sysfs |
| `__list_del_entry_valid_or_report` | EXPORT_SYMBOL | yes | mca_sysfs |
| `__mutex_init` | EXPORT_SYMBOL | yes | mca_event, nt36672c |
| `__spi_register_driver` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `__stack_chk_fail` | EXPORT_SYMBOL | yes | mca_event, mca_log, fan53870, wl28681c, wl28681c2, wl2868c, nt36672c |
| `__wake_up` | EXPORT_SYMBOL | yes | nt36672c |
| `_printk` | EXPORT_SYMBOL | yes | mca_event, mca_log, mca_sysfs, fan53870, wl28681c, wl28681c2, wl2868c, nt36672c |
| `_raw_spin_lock_irqsave` | EXPORT_SYMBOL | yes | mca_log |
| `_raw_spin_unlock_irqrestore` | EXPORT_SYMBOL | yes | mca_log |
| `alloc_chrdev_region` | EXPORT_SYMBOL | yes | wl28681c, wl28681c2, wl2868c |
| `alloc_workqueue` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `alt_cb_patch_nops` | EXPORT_SYMBOL | yes | nt36672c |
| `blocking_notifier_call_chain` | EXPORT_SYMBOL_GPL | yes | mca_event |
| `blocking_notifier_chain_register` | EXPORT_SYMBOL_GPL | yes | mca_event |
| `blocking_notifier_chain_unregister` | EXPORT_SYMBOL_GPL | yes | mca_event |
| `cancel_delayed_work_sync` | EXPORT_SYMBOL | yes | nt36672c |
| `cdev_add` | EXPORT_SYMBOL | yes | wl28681c, wl28681c2, wl2868c |
| `cdev_alloc` | EXPORT_SYMBOL | yes | wl28681c, wl28681c2, wl2868c |
| `cdev_init` | EXPORT_SYMBOL | yes | wl28681c, wl28681c2, wl2868c |
| `class_create` | EXPORT_SYMBOL_GPL | yes | mca_sysfs, wl28681c, wl28681c2, wl2868c |
| `complete` | EXPORT_SYMBOL | yes | nt36672c |
| `debugfs_create_dir` | EXPORT_SYMBOL_GPL | yes | mca_sysfs, nt36672c |
| `debugfs_create_file` | EXPORT_SYMBOL_GPL | yes | mca_sysfs, nt36672c |
| `debugfs_lookup` | EXPORT_SYMBOL_GPL | yes | mca_sysfs |
| `debugfs_remove` | EXPORT_SYMBOL_GPL | yes | mca_sysfs |
| `delayed_work_timer_fn` | EXPORT_SYMBOL | yes | nt36672c |
| `destroy_workqueue` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `device_create` | EXPORT_SYMBOL_GPL | yes | mca_sysfs, wl28681c, wl28681c2, wl2868c |
| `device_set_wakeup_capable` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `device_unregister` | EXPORT_SYMBOL_GPL | yes | mca_sysfs |
| `device_wakeup_disable` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `device_wakeup_enable` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `devm_gpio_request_one` | EXPORT_SYMBOL_GPL | yes | wl28681c2 |
| `devm_kmalloc` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c, nt36672c |
| `devm_pinctrl_get` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `devm_pinctrl_put` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `devm_regulator_get` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `devm_regulator_register` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `devm_request_threaded_irq` | EXPORT_SYMBOL | yes | wl2868c |
| `disable_irq` | EXPORT_SYMBOL | yes | nt36672c |
| `driver_unregister` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `enable_irq` | EXPORT_SYMBOL | yes | nt36672c |
| `finish_wait` | EXPORT_SYMBOL | yes | nt36672c |
| `flush_delayed_work` | EXPORT_SYMBOL | yes | nt36672c |
| `free_irq` | EXPORT_SYMBOL | yes | nt36672c |
| `get_lockdown_info_for_nvt` | **内核未导出** | n/a | nt36672c |
| `gpio_free` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `gpio_request_one` | EXPORT_SYMBOL_GPL | yes | wl2868c, nt36672c |
| `gpio_to_desc` | EXPORT_SYMBOL_GPL | yes | wl2868c, nt36672c |
| `gpiod_to_irq` | EXPORT_SYMBOL_GPL | yes | wl2868c, nt36672c |
| `i2c_del_driver` | EXPORT_SYMBOL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `i2c_register_driver` | EXPORT_SYMBOL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `init_timer_key` | EXPORT_SYMBOL | yes | nt36672c |
| `init_wait_entry` | EXPORT_SYMBOL | yes | nt36672c |
| `input_allocate_device` | EXPORT_SYMBOL | yes | nt36672c |
| `input_event` | EXPORT_SYMBOL | yes | nt36672c |
| `input_free_device` | EXPORT_SYMBOL | yes | nt36672c |
| `input_mt_init_slots` | EXPORT_SYMBOL | yes | nt36672c |
| `input_mt_report_slot_state` | EXPORT_SYMBOL | yes | nt36672c |
| `input_register_device` | EXPORT_SYMBOL | yes | nt36672c |
| `input_set_abs_params` | EXPORT_SYMBOL | yes | nt36672c |
| `input_set_capability` | EXPORT_SYMBOL | yes | nt36672c |
| `input_unregister_device` | EXPORT_SYMBOL | yes | nt36672c |
| `irq_set_irq_wake` | EXPORT_SYMBOL | yes | wl2868c, nt36672c |
| `irq_to_desc` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `jiffies` | EXPORT_SYMBOL | yes | nt36672c |
| `jiffies_to_msecs` | EXPORT_SYMBOL | yes | nt36672c |
| `kfree` | EXPORT_SYMBOL | yes | mca_event, mca_log, mca_sysfs, nt36672c |
| `kmalloc_caches` | EXPORT_SYMBOL | yes | mca_event, mca_log, mca_sysfs, nt36672c |
| `kobject_uevent_env` | EXPORT_SYMBOL_GPL | yes | mca_event |
| `kstrtoint` | EXPORT_SYMBOL | yes | mca_log |
| `ktime_get` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `ktime_get_real_ts64` | EXPORT_SYMBOL | yes | mca_log |
| `mem_alloc_profiling_key` | EXPORT_SYMBOL | **NO** | mca_event, mca_log, mca_sysfs, nt36672c |
| `memcpy` | EXPORT_SYMBOL | yes | mca_event, mca_log, nt36672c |
| `memset` | EXPORT_SYMBOL | yes | mca_log, mca_sysfs, nt36672c |
| `mi_disp_register_client` | **内核未导出** | n/a | nt36672c |
| `mi_disp_unregister_client` | **内核未导出** | n/a | nt36672c |
| `msleep` | EXPORT_SYMBOL | yes | nt36672c |
| `mutex_lock` | EXPORT_SYMBOL | yes | mca_event, mca_sysfs, nt36672c |
| `mutex_lock_interruptible` | EXPORT_SYMBOL | yes | nt36672c |
| `mutex_unlock` | EXPORT_SYMBOL | yes | mca_event, mca_sysfs, nt36672c |
| `of_device_is_compatible` | EXPORT_SYMBOL | yes | nt36672c |
| `of_find_property` | EXPORT_SYMBOL | yes | fan53870, wl28681c, wl28681c2, wl2868c, nt36672c |
| `of_get_named_gpio` | EXPORT_SYMBOL_GPL | yes | wl28681c2, wl2868c, nt36672c |
| `of_get_next_available_child` | EXPORT_SYMBOL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `of_get_next_child` | EXPORT_SYMBOL | yes | nt36672c |
| `of_get_regulator_init_data` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `of_property_read_string` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c, nt36672c |
| `of_property_read_variable_u16_array` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `of_property_read_variable_u32_array` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c, nt36672c |
| `param_ops_uint` | EXPORT_SYMBOL | yes | mca_log |
| `pinctrl_lookup_state` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `pinctrl_select_state` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `pm_relax` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `pm_stay_awake` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `pm_wakeup_dev_event` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `power_supply_get_by_name` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `power_supply_get_property` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `power_supply_reg_notifier` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `prepare_to_wait_event` | EXPORT_SYMBOL | yes | nt36672c |
| `proc_create` | EXPORT_SYMBOL | yes | nt36672c |
| `put_device` | EXPORT_SYMBOL_GPL | yes | mca_sysfs |
| `queue_delayed_work_on` | EXPORT_SYMBOL | yes | nt36672c |
| `queue_work_on` | EXPORT_SYMBOL | yes | nt36672c |
| `rdev_get_drvdata` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `regmap_bulk_read` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `regmap_bulk_write` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `regmap_read` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `regmap_update_bits_base` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `regulator_disable` | EXPORT_SYMBOL_GPL | yes | fan53870, wl2868c |
| `regulator_enable` | EXPORT_SYMBOL_GPL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `regulator_notifier_call_chain` | EXPORT_SYMBOL_GPL | yes | wl2868c |
| `regulator_set_voltage` | EXPORT_SYMBOL_GPL | yes | fan53870, wl2868c |
| `release_firmware` | EXPORT_SYMBOL | yes | nt36672c |
| `remove_proc_entry` | EXPORT_SYMBOL | yes | nt36672c |
| `request_firmware` | EXPORT_SYMBOL | yes | nt36672c |
| `request_threaded_irq` | EXPORT_SYMBOL | yes | nt36672c |
| `rtc_time64_to_tm` | EXPORT_SYMBOL | yes | mca_log |
| `schedule` | EXPORT_SYMBOL | yes | nt36672c |
| `scnprintf` | EXPORT_SYMBOL | yes | fan53870, wl28681c, wl28681c2, wl2868c |
| `seq_lseek` | EXPORT_SYMBOL | yes | nt36672c |
| `seq_open` | EXPORT_SYMBOL | yes | nt36672c |
| `seq_printf` | EXPORT_SYMBOL | yes | nt36672c |
| `seq_putc` | EXPORT_SYMBOL | yes | nt36672c |
| `seq_read` | EXPORT_SYMBOL | yes | mca_sysfs, nt36672c |
| `seq_release` | EXPORT_SYMBOL | yes | nt36672c |
| `seq_write` | EXPORT_SYMBOL | yes | mca_sysfs, nt36672c |
| `simple_strtol` | EXPORT_SYMBOL | **NO** | nt36672c |
| `simple_strtoul` | EXPORT_SYMBOL | yes | wl28681c, wl28681c2, wl2868c |
| `single_open` | EXPORT_SYMBOL | yes | mca_sysfs, nt36672c |
| `single_release` | EXPORT_SYMBOL | yes | mca_sysfs |
| `snprintf` | EXPORT_SYMBOL | yes | mca_log, wl28681c, wl28681c2, wl2868c, nt36672c |
| `spi_setup` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `spi_sync` | EXPORT_SYMBOL_GPL | yes | nt36672c |
| `sprintf` | EXPORT_SYMBOL | yes | wl28681c, wl28681c2, wl2868c, nt36672c |
| `sscanf` | EXPORT_SYMBOL | yes | wl2868c, nt36672c |
| `strcmp` | EXPORT_SYMBOL | yes | mca_sysfs, fan53870, wl28681c, wl28681c2, wl2868c, nt36672c |
| `strlen` | EXPORT_SYMBOL | yes | mca_log |
| `strncmp` | EXPORT_SYMBOL | yes | nt36672c |
| `strnlen` | EXPORT_SYMBOL | yes | nt36672c |
| `strnstr` | EXPORT_SYMBOL | yes | nt36672c |
| `strsep` | EXPORT_SYMBOL | yes | nt36672c |
| `strstr` | EXPORT_SYMBOL | yes | nt36672c |
| `sys_tz` | EXPORT_SYMBOL | yes | mca_log |
| `sysfs_create_file_ns` | EXPORT_SYMBOL_GPL | yes | mca_sysfs, wl28681c, wl28681c2, wl2868c |
| `sysfs_create_group` | EXPORT_SYMBOL_GPL | yes | mca_sysfs, nt36672c |
| `sysfs_create_link` | EXPORT_SYMBOL_GPL | yes | mca_sysfs |
| `sysfs_remove_file_ns` | EXPORT_SYMBOL_GPL | yes | mca_sysfs |
| `sysfs_remove_group` | EXPORT_SYMBOL_GPL | yes | mca_sysfs, nt36672c |
| `sysfs_remove_link` | EXPORT_SYMBOL_GPL | yes | mca_sysfs |
| `unregister_chrdev_region` | EXPORT_SYMBOL | yes | wl28681c, wl28681c2, wl2868c |
| `usleep_range_state` | EXPORT_SYMBOL | yes | nt36672c |
| `vsnprintf` | EXPORT_SYMBOL | yes | mca_log |
| `wait_for_completion_timeout` | EXPORT_SYMBOL | yes | nt36672c |
