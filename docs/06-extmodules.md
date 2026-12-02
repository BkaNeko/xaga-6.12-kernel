# 外部内核模块树（vendor/mediatek/kernel_modules）构建

> 目标：把 `EXT_MODULES` 里的外部模块树接进 6.12 构建，只做**局部编译**（产物落在各自源码目录），
> 只读 `out/`（唯一写入副作用见 §7），不碰 `kernel/kernel_device_modules-6.12/`。
>
> 脚本：`scripts/build-extmodules.sh`（本文件是它的说明书 + 实测结果）
> 姊妹文档：`docs/03-build.md`（内核 + 厂商设备模块的接线）

---

## 1. 结论摘要

| 项 | 结果 |
|---|---|
| `EXT_MODULES` 清单条目 | 16 条（其中 2 条应跳过：`kernel/kernel_device_modules-6.12` 由 build.sh 负责、`../vendor/mediatek/tests/kernel/ktf_testcase` 本仓不存在） |
| 实际可编目录 | 14 个 |
| **真正产出 `.ko`** | **3 个**：`connfem.ko`、`wlan_page_pool.ko`、`hbt.ko` |
| 编译通过但链接被阻塞 | 4 个：`connectivity/common`(wmt_drv)、`conninfra`、`bt/linux_v2`、`wlan/adaptor` —— 全部卡在 modpost「未定义符号」，符号来自 **kernel_device_modules 侧尚未编出的模块** |
| 空壳（Kbuild 的 obj-m 被整体注释/缺失） | 5 个：`gps/gps_stp`、`gps/data_link`、`gps/gps_pwr`、`gps/gps_scp`、`gpu` |
| 需要内部仓库 | 1 个：`fmradio`（`Build/<chip>/Makefile` 未随 OSS 发布） |
| 平台选型问题 | 1 个：`mtkcam`（无条件编 isp8s 变体，与 mt6895 实际用的 isp6s 不符） |
| 一次全量跑的结果 | `OK=3  FAIL=6  空壳=5  跳过=2`（14 项待编） |

**一句话**：外部模块树本身没有编译错误；瓶颈是**构建顺序**——`EXT_MODULES` 里
`kernel/kernel_device_modules-6.12` 排第一不是随便排的，外部 connectivity 系模块大量依赖 DM 侧
导出的符号（`wmt_export_*` / `connectivity_export_*` / `aed_*` / `mtk_disp_notifier_*` / `mtk8250_*`）。
DM 没编完，外部模块最多只能编到 `LD [M] xxx.o`，modpost 一定失败。

---

## 2. MTK 的 EXT_MODULES 机制（踩过的坑）

### 2.1 清单在各处

`kernel/kernel_device_modules-6.12/build.config.mtk_kernel_device_modules`：

```
EXT_MODULES+="
kernel/kernel_device_modules-6.12
../vendor/mediatek/kernel_modules/connectivity/common
...
../vendor/mediatek/tests/kernel/ktf_testcase
"
```

- 路径**相对 `KERNEL_DIR`(=`kernel/`)**，所以外部模块写成 `../vendor/mediatek/kernel_modules/xxx`。
- 本仓 `build.config.mtk.aarch64*` 系列**没有**第二处 `EXT_MODULES` 定义，这份就是唯一权威清单。
- `../vendor/mediatek/tests/kernel/ktf_testcase` 在本仓不存在（MTK 内部测试仓），必须过滤。

### 2.2 每个模块目录怎么被编

外部模块目录自带的 Makefile 只有转发逻辑，真正的编译由内核树的 kbuild 完成：

```make
include $(wildcard $(KERNEL_SRC)/$(DEVICE_MODULES_REL_DIR)/Makefile.include)   # 汇总 EXTRA_SYMBOLS
modules modules_install clean:
	$(MAKE) -C $(KERNEL_SRC) M=$(M) $(KBUILD_OPTIONS) \
	        KBUILD_EXTRA_SYMBOLS="$(EXTRA_SYMBOLS)" $(@)
```

`Makefile.include` → `Makefile.include.ddk` 把 DM 树里所有 `*Module.symvers` 拼成一个
`sum.Module.symvers.<rand>` 交给 `KBUILD_EXTRA_SYMBOLS`。所以外部模块能看见 DM 的导出符号，
**前提是那些 `.ko` 已经编出来**。

### 2.3 三个关键接线点

| # | 接线 | 说明 |
|---|---|---|
| 1 | **`M=` 必须是相对 `KERNEL_DIR` 的路径** | kbuild 把产物放到 `$(O)/$(M)`。传 `M=../vendor/.../conninfra` 时 `$(O)/$(M)` = `out/../vendor/...` → 塌陷回源码目录，`.o/.ko/Module.symvers` 落在源码树内（与 MTK 官方一致）。**若传绝对路径，会造出 `out/<绝对路径>` 的畸形目录。** |
| 2 | 环境变量组 | `ARCH=arm64 LLVM=1 LLVM_IAS=1 MTK_PLATFORM=mt6895 KCONFIG_EXT_PREFIX=<dm>/ DEVICE_MODULES_REL_DIR=../kernel/kernel_device_modules-6.12 DEVICE_MODULES_PATH=$(srctree)/../kernel/kernel_device_modules-6.12 OUT_DIR=<out> O=<out>`，外加 `KCFLAGS`（同 `scripts/build.sh` 的 `DM_MAKE`，补 DM 的 `-I`） |
| 3 | 目标名不统一 | 多数目录有 `modules:`；`gps/gps_pwr`、`gps/gps_scp`、`wlan/adaptor`、`wlan_page_pool`、`bt/linux_v2`、`mtkcam` 只有 `all:`；`conninfra` 用 `modules modules_install clean:` 合并写法。脚本按 Makefile 里**实际存在的目标名**自动选 |

脚本对每项的处理顺序：`modules` → `all` → 都没有则直接 `make -C $(KERNEL) M=... modules`（并手工汇总 DM 符号表）。

### 2.4 一个隐蔽的副作用

`Makefile.include.ddk` 末尾用 `$(shell ...)` 在**解析期**生成 `kernel/kernel_device_modules-6.12/sum.Module.symvers.<rand>`，
每次 `make` 都会新建一个。这是 MTK 原设计（靠它汇总符号），不是本脚本引入的，但会在 DM 树里堆小文件。
将来可以在 build.sh 里改成固定文件名（需改 DM 侧，本次不动）。

---

## 3. 脚本用法

```bash
./scripts/build-extmodules.sh --list           # 只打印清单（含每项用哪个目标、跳过原因），不编译
./scripts/build-extmodules.sh                  # 编清单里全部 14 项
./scripts/build-extmodules.sh --only conninfra # 增量：只编匹配项（相对路径子串匹配，可重复）
./scripts/build-extmodules.sh --only conninfra --only connfem
./scripts/build-extmodules.sh --only connfem -v        # 回显完整 make 命令行
./scripts/build-extmodules.sh --only bt -n             # dry-run，不编译
./scripts/build-extmodules.sh --dir vendor/mediatek/kernel_modules/fpsgo_cus   # 编清单外的目录
./scripts/build-extmodules.sh -j 16 --log-dir /tmp/extlogs
```

- 前置条件只做**只读检查**：`out/.config`、`out/Module.symvers`、clang 存在；缺了直接退出并提示
  「先跑 `./scripts/build.sh defconfig` / `kernel`」，**脚本绝不替你跑会写 `out/` 的 target**。
- 每个模块的完整日志：`logs/extmodules/vendor_mediatek_kernel_modules_<path>.log`（可用 `--log-dir` 改）。
- 失败会被分类成：`缺内部头` / `缺符号` / `需要内部仓库/构建规则` / `与 6.12 API 不兼容` / `-Werror 误报`，
  并抽取**首个真实错误**（编译器诊断优先于 modpost、优先于 make 的 `***` 行）与全部未定义符号。
- 结尾汇总「本次新生成的 `.ko`」绝对路径；有失败则退出码 1。
- 状态语义：`OK`（产出/已存在 `.ko`）、`EMPTY`（退出码 0 但什么都没编出来=空壳）、`FAIL`、`SKIP`。

---

## 4. 模块清单与实测结果

命令：`./scripts/build-extmodules.sh`（32 线程，全量一遍约 20 秒；`conninfra`/`mtkcam` 的耗时是增量态）

| 模块 | 目录（相对 `vendor/mediatek/kernel_modules`） | 可编? | 产物 | 阻塞原因 / 说明 |
|---|---|---|---|---|
| `connectivity/common` | `connectivity/common` | ⚠️ 编过但链接阻塞 | `wmt_drv.o`（51 个 .o，0 编译错误） | **缺符号**：`wmt_export_platform_bridge_register/_unregister`、`connectivity_export_mmc_io_rw_direct`、`mtk_wcn_cmb_sdio_pm_cb/pm_data`、`wifi_irq`、`wmt_export_mtk_wcn_*`、`aee_*` 全在 **DM 树**（`drivers/misc/mediatek/connectivity/*` 的 build-in adapter、`aee/aed`）。原始 `Kbuild` 被 OSS 整体注释，本仓已恢复（见 §5.3） |
| `connectivity/conninfra` | `connectivity/conninfra` | ⚠️ 编过但链接阻塞 | 91 个 `.o` + `conninfra.o`（8 MB），0 编译错误 | **缺符号**（10 个，全来自 DM）：`connectivity_export_dump_thread_state/show_stack/conap_scp_deinit`、`wmt_export_platform_bridge_register/unregister`、`wmt_export_platform_dbg_bridge_register/unregister`、`conn_pwr_suspend`(power_throttling)、`aed_common_exception_api`(aee/aed)、`mtk_disp_notifier_register/unregister`(mediatek-drm) |
| `connectivity/connfem` | `connectivity/connfem` | ✅ | **`connfem.ko`** 808 KB | 无（自包含，`Kbuild.main` 不依赖 DM） |
| `connectivity/gps/gps_stp` | `connectivity/gps/gps_stp` | ❌ 空壳 | 无 | Kbuild 的 `obj-m` 全被注释 |
| `connectivity/gps/data_link` | `connectivity/gps/data_link` | ❌ 空壳 | 无 | `obj-m += plat/v0{10,30,50,51,60,61}/`，但各 `plat/*/Kbuild` 的 `obj-m`/条件块被整体注释 → 编不出东西 |
| `connectivity/gps/gps_pwr` | `connectivity/gps/gps_pwr` | ❌ 空壳 | 无 | 同上（`all:` 目标） |
| `connectivity/gps/gps_scp` | `connectivity/gps/gps_scp` | ❌ 空壳 | 无 | 同上（`all:` 目标） |
| `gpu`（Mali/GPUEB） | `gpu` | ❌ 空壳 | 无 | `gpu/mt6895/Makefile` 只有一行 `export MTK_PLATFORM_VERSION := mt6895`，`obj-m` 规则被精简；顶层 `Kbuild` 靠 `CONFIG_MTK_GPU_MT68xx_SUPPORT` 选平台，本核只开 `CONFIG_MTK_GPU_MT6858_SUPPORT=m`，而 `Kbuild` 的 if 链里没有 6858 分支 |
| `connectivity/fmradio` | `connectivity/fmradio` | ❌ | 无 | **需要内部仓库/构建规则**：`obj-m += Build/mt6625/ …` 等 8 个目录在 OSS drop 里是**空目录**，缺 `Build/<chip>/Makefile`。首个错误：`make[5]: *** 没有规则可制作目标“…/fmradio/Build/connac2x/Makefile”` |
| `connectivity/wlan/adaptor` | `connectivity/wlan/adaptor` | ⚠️ 编过但链接阻塞 | `wmt_chrdev_wifi.o`（connac1x 变体） | **缺符号**：`mtk_wcn_wmt_func_on/_off` —— 由 `connectivity/common`(wmt_drv) 导出，而 common 自己还卡在链接。首个错误：`ERROR: modpost: "mtk_wcn_wmt_func_on" [.../build/connac1x/wmt_chrdev_wifi.ko] undefined!`（connac2x/3x 因缺 `conninfra/*Module.symvers` 直接被 Makefile 跳过） |
| `connectivity/wlan/adaptor/wlan_page_pool` | `connectivity/wlan/adaptor/wlan_page_pool` | ✅ | **`wlan_page_pool.ko`** 248 KB | 无 |
| `connectivity/bt/linux_v2` | `connectivity/bt/linux_v2` | ⚠️ 编过但链接阻塞 | 20 个 `.o` + `btmtk_uart_unify.o` | **缺符号**：`mtk8250_set_runtime_active_status`、`mtk8250_uart_hub_*`（DM 的 `drivers/tty/serial/8250/8250_mtk.c` —— 注意该 DM 目录的 Makefile 里 `obj-$(CONFIG_DEVICE_MODULES_SERIAL_8250_MT6577) += 8250_mtk.o` **也是注释掉的**、`.config` 也没开，所以本仓目前**没有**这些符号的提供者）、`connv3_coredump_send`（conninfra） |
| `hbt_driver_cus` | `hbt_driver_cus` | ✅ | **`hbt.ko`** 288 KB（`hbt_driver_cus/` 与 `hbt_driver_cus/hbt_driver/` 各一份，Makefile 自己 cp） | 无 |
| `mtkcam`（相机） | `mtkcam` | ❌ | 285 个 `.o` 后失败 | **平台选型**：`imgsys/Kbuild` 无条件 `obj-y += isp71/ isp7s/ isp7sp/ isp8/ isp8s/`，而 mt6895 实际用 **isp6s**。首个错误（`imgsensor/src-isp8s/common/praguegc08a8ultra_mipi_raw/praguegc08a8ultramipiraw_Sensor.c:451:3`）：`field designator 'mi_i2c_type' does not refer to any field in type 'struct subdrv_static_ctx'`（另一轮并行构建下首个错误为 `imgsys/imgsys/isp8s/mtk_imgsys-debug.c:4353` `no member named 's_mi_stream'`；这是 `imgsys/imgsys/isp8s/mtk_imgsys-debug.c:18` include 的头修复后才暴露的下一层） |
| `kernel/kernel_device_modules-6.12` | （同 workspace） | — | — | **跳过**：厂商设备模块，由 `./scripts/build.sh vendor` 负责，本脚本不接 |
| `../vendor/mediatek/tests/kernel/ktf_testcase` | — | — | — | **跳过**：目录不存在 |

### 4.1 产出的 `.ko`（全部 aarch64，已验证 ELF 头）

```
vendor/mediatek/kernel_modules/connectivity/connfem/connfem.ko                      808 KB
vendor/mediatek/kernel_modules/connectivity/wlan/adaptor/wlan_page_pool/wlan_page_pool.ko  248 KB
vendor/mediatek/kernel_modules/hbt_driver_cus/hbt.ko                                288 KB
vendor/mediatek/kernel_modules/hbt_driver_cus/hbt_driver/hbt.ko                     288 KB（同上，副本）
```

### 4.2 关键补充：`fpsgo_cus` 不在清单里

任务里点名的 `fpsgo_cus` **不在 `EXT_MODULES`**（全仓 `build.config*` 只有一份 `EXT_MODULES` 定义）。
它和 `sched_cus`、`task_turbo_cus`、`perf_common_cus`、`game_cus`、`met_drv_v2/v3`、`udc`、
`afs_common_utils`、`afs_core_cus`、`msync2_frd_cus`、`hbt_driver` 一样，是**清单外目录**。
其中 `fpsgo_cus` / `sched_cus` / `game_cus` 的 `Kbuild` 里 `obj-m` 全被注释（空壳，实测 `--dir` 编过：退出码 0、无产物），
功能实际在 DM 侧 `drivers/misc/mediatek/performance/fpsgo_v3`。
清单外目录里 `hbt_driver`、`udc` 有真实 `obj-m`，是后续可以尝试的对象。

---

## 5. 模块目录内的改动（逐条）

> 全部落在模块自己的目录里，没有改 `kernel/kernel_device_modules-6.12/`、`kernel/`、`dts`、`scripts/build.sh`。
> `git diff --stat`：4 文件，+261/−258。

### 5.1 `vendor/mediatek/kernel_modules/connectivity/bt/linux_v2/Makefile` 第 23、25、28、30 行

```diff
-        extra_symbols := $(abspath $(OUT_DIR)/../…/connectivity/common/*Module.symvers)
+        extra_symbols := $(wildcard $(abspath $(OUT_DIR)/../…/connectivity/common/*Module.symvers))
-        extra_symbols += $(abspath $(OUT_DIR)/../…/connectivity/conninfra/*Module.symvers)
+        extra_symbols += $(wildcard $(abspath $(OUT_DIR)/../…/connectivity/conninfra/*Module.symvers))
（`$(O)` 分支同样两行）
```

**为什么**：`$(abspath ...)` **不展开通配符**。当 `connectivity/common` 或 `conninfra` 还没有
`Module.symvers` 时，modpost 会拿到字面路径 `…/common/*Module.symvers`，直接报
`…/common/*Module.symvers: No such file or directory` 硬失败（modpost 不把它当 warning）。
改成 `$(wildcard …)` 后，文件不存在只是「这张表没参与」，缺失的符号会以正常的 `undefined!` 形式暴露出来
（本次就是靠它才看到真实的 `mtk8250_*` 缺符号）。注意这两行只影响符号表输入，不影响编译产物。

### 5.2 `vendor/mediatek/kernel_modules/connectivity/wlan/adaptor/Makefile` 第 1、2 行

与 5.1 完全同类（同样的 `abspath` 通配符缺陷，两行 `extra_symbols`）。
修之前：只要 `connectivity/common/Module.symvers` 存在（哪怕是空文件）就会走进 connac1x 分支然后硬失败；
修之后：connac1x 真正编出 `wmt_chrdev_wifi` 并在 modpost 暴露真实缺符号 `mtk_wcn_wmt_func_on/_off`。

### 5.3 `vendor/mediatek/kernel_modules/connectivity/common/Kbuild`（整体恢复）

**问题**：这个文件在 OSS drop 里**每一行都被加了 `#`**，等于 `obj-m` 全空 → `connectivity/common`
「编过但什么都不产出」（我第一次跑时退出码 0、没有 `.ko`）。而它的源码是**完整的**：
`common_main/core/wmt_exp.c:224` 就是 `EXPORT_SYMBOL(mtk_wcn_wmt_func_on)` 的出处，
整条 connectivity 链路（conninfra / bt / wlan adaptor）都等这个符号。

**改动**（两步）：
1. 用「关键字白名单」把 make 代码行取消一层 `#`（`obj-m/obj-y/MODULE_NAME/$(MODULE_NAME)-objs/ccflags-y/ifeq/ifneq/else/endif/include/KO_CODE_PATH/CONNSYS_PLATFORM/…`），共恢复 **234 行**；
   散文注释与 `######` 分隔线保持不变；`MTK_PLATFORM`/`KERNEL_VERSION_SUPPORT_CHIPID_LIST` 那几行是
   官方原文件里就注释掉的备选写法，保持注释。
2. 第 117–118 行原本的 `obj-y += common_main/`、`obj-y += common_detect/` 重新注释掉，并加注释说明：

```diff
+# XAGA-PORT: 子目录 Makefile 未随 OSS 发布；走下面的显式 $(MODULE_NAME)-objs 列表
+#obj-y   +=  common_main/
+#obj-y   +=  common_detect/
```

因为 `common_main/Makefile`、`common_detect/Makefile` 在本仓不存在（kbuild 会报
`没有规则可制作目标 …/common_main/Makefile`），而 Kbuild 下半部分本来就把每个 `.o`
（`common_main/core/*.o`、`common_main/linux/*.o`、`common_detect/*.o`、`debug_utility/*.o`）
一条条列全了，所以走显式对象列表即可。

**效果**：`wmt_drv.o`（6.1 MB，51 个 `.o`）编译**零错误**、链接成功，只剩 modpost 缺 DM 侧符号。
**保留的坑**：第 2、4 行（`DEVICE_MODULES_PATH = $(srctree)` / `LINUXINCLUDE := $(DEVCIE_MODULES_INCLUDE) …`）
仍是注释状态——DM 的头路径由脚本的 `KCFLAGS` 注入，实测够用；如果以后去掉 `KCFLAGS`，需要把这两行也恢复。

### 5.4 `vendor/mediatek/kernel_modules/mtkcam/imgsys/imgsys/isp8s/Kbuild` 第 27–28 行（新增两行）

```diff
 ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/slbc
+# XAGA-PORT: mtk_imgsys-debug.c 需要 mminfra 头（OSS drop 未带该 -I）
+ccflags-y += -I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/mminfra
 ccflags-y += -I$(DEVICE_MODULES_PATH)/include/soc/mediatek
```

**为什么**：`imgsys/imgsys/isp8s/mtk_imgsys-debug.c:18` 有 `#include "mtk-mminfra-debug.h"`，
该头在 `kernel/kernel_device_modules-6.12/drivers/misc/mediatek/mminfra/mtk-mminfra-debug.h`，
但 mtkcam 全树没有任何 `-Imminfra`（`grep mminfra` 只命中这一处 include）。这条与文件里相邻的一堆
`-I$(DEVICE_MODULES_PATH)/drivers/misc/mediatek/...` 写法完全一致，只加一条 include 路径，不改任何代码。
**注意**：修掉它之后 mtkcam 仍失败（下一层是 isp8s 变体的结构体不匹配，见 §4 表格），
这条补丁只是把「缺头」进展成「平台选型」，本身是安全且必须的。

---

## 6. 下一步要补什么（按优先级）

1. **先把 DM 编完再编外部模块**（最重要，能一次解锁 4 个阻塞模块）。
   需要 DM 侧产出符号表的模块：`drivers/misc/mediatek/connectivity/{common,power_throttling}`（build-in adapter）、
   `drivers/misc/mediatek/aee/aed`、`drivers/gpu/drm/mediatek/**`（`mtk_disp_notifier_*`）、
   `drivers/tty/serial/8250`（BT 走 UART 需要，但要先在 DM 的
   `drivers/tty/serial/8250/Makefile` 里恢复被注释的 `obj-$(CONFIG_DEVICE_MODULES_SERIAL_8250_MT6577) += 8250_mtk.o`
   并打开该开关 —— 这属于 DM 侧改动，本任务不动）。
   → 建议在 `scripts/build.sh` 里加一个 `extmodules` 目标：`vendor` 之后再调 `scripts/build-extmodules.sh`，
   并在 `wire-check` 里检查这些 DM symvers 是否存在。
2. **`connectivity/common`(wmt_drv) 恢复后再走一遍链**：common → conninfra → wlan/adaptor(connac2x/3x) → bt。
   本次已证明 common 可编；它一旦出 `Module.symvers`，`mtk_wcn_wmt_func_on/_off` 等符号就能被 adaptor/bt 解析。
3. **`fmradio`**：需要内部仓库的 `Build/<chip>/Makefile`。若只是要 FM，可用 `chips/mt6635` 之类自己写一个
   `Build/<chip>/Makefile`（本仓 `chips/soc`、`chips/mt6635` 源码齐全），但这属于新增构建规则，需单独立项。
4. **`gpu`**：`gpu/mt6895/Makefile` 只有一行 export，Mali/GPUEB 的 obj-m 规则被精简；
   要编 GPU 得从官方 5.10 树把 `gpu/mt6895/Makefile` + `Kbuild` 的规则补回来，并且 `.config` 里
   `CONFIG_MTK_GPU_MT6858_SUPPORT=m` 与 `Kbuild` 的 if 链对不上（缺 6858 分支）——**先确认 xaga 到底挂哪套 GPU 配置**。
5. **`mtkcam`**：把 `imgsys/Kbuild`、`imgsensor/Kbuild` 里的 isp 变体按平台收敛到 isp6s（mt6895），
   再逐个处理 `-Werror`/结构体差异。这条是全量最大的活，建议单独排期。
6. **GPS 系（4 个）**：全部是空壳，需要确认这版 OSS drop 是否真的不带 GPS 驱动（还是被挪到 DM 侧）。
7. **清单外目录**：`hbt_driver`、`udc` 有真实 `obj-m`，可用 `--dir` 单独验证，确认是否也该进清单。

---

## 7. 复现命令

```bash
cd /home/zhaoqing412/pt/xaga6-12/xaga_kernel_6.12

./scripts/build-extmodules.sh --list      # 看清单
./scripts/build-extmodules.sh             # 全量（增量后 ~20 秒）
# 或只挑本次验证的三个：
./scripts/build-extmodules.sh --only conninfra
./scripts/build-extmodules.sh --only connfem
./scripts/build-extmodules.sh --dir vendor/mediatek/kernel_modules/fpsgo_cus

find vendor/mediatek/kernel_modules -name '*.ko'   # 产物在源码树内
```

> `out/` 只被读取。唯一的写入副作用是内核 kbuild 在 `make M=` 时刷新 `out/kmi-report.json`、
> `out/kmi-append.txt`（KMI 报告，不可关闭也不破坏构建）。另注：本次会话期间
> `out/.config` 被**其他人**在 13:58 重新生成过（`.config.old` 同步更新，是 `defconfig` 流程的特征），
> 本脚本没有也不会跑 `defconfig`。
