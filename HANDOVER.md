# xaga (MT6895) QEMU + Linux 6.12 交接文档

> 最后更新：2026-11-21 18:0x
> 上一棒状态：**内核已能稳定进 recovery，唯一卡点是 `/dev/dri/card0` 不出现（显示没起来）**
> 本文档目标：让下一棒 5 分钟内知道"已经做了什么 / 现在卡在哪 / 下一步怎么验证"

---

## 本轮实测更新（2026-11-21 18:12）

- `xaga-qemu:xaga` 从 `98c23cb7f8` 无冲突快进到 `72d84f2372`（9 个提交），原有 AW8697 等未提交改动已恢复，合并前的 stash 保留。`git diff --check` 通过，`ninja -C build -j 10 qemu-system-aarch64` 成功；旧二进制保存在 `build/qemu-system-aarch64.pre-72d84f2372`。
- 只读比对确认 `lu2.img` 已含当前 `boot.img` 的内核和完整 `vendor_boot.img`，没有重新写盘或改原厂固件。新版 QEMU 移除了 `MTK_GZ_SKIP`；实测不设该参数经 GenieZone 启动到 Linux 6.12（`/tmp/xaga-k612-upstream-72d84f2372.c8FEA2hN/OUTK.log` 第 5174 行），150 秒冒烟测试没有验证到 recovery UI。
- **§3.3 的补丁实测失败，不要按原样继续用。** 旧 QEMU 对照也进入 6.12，但首次 DSI 等待后，deferred probe 再次注册 host：两个 panel 子设备报 `-EEXIST`，随后 `list_add corruption` 和内核 BUG（`/tmp/xaga-k612-baseline.0H0Tstlw/OUTK-1.log` 第 6179–6260 行）。`dsi` 由 `devm_kzalloc()` 分配，probe 失败后 devres 会回收它，不能靠跳过 unregister 让内嵌 host 跨 probe 存活。下一步应让 host 在一次成功的 probe 中注册并保持有效，把 panel/bridge 等待移到后续绑定阶段，并检查卸载/错误路径的清理顺序。

---

## 0. 一句话现状

Linux 6.12 已经能在 QEMU 里完整启动，UFS 三个 LUN 全部枚举成功（含 256G 用户盘），
`/dev/block/by-name/*` 全部可解析，Xiaomi recovery UI（skyward 0.3.3）**进程已经起来了**：

```
[ 632.19] skyward: xaga 0.3.3 recovery up, misc command "" args [], asking for Menu
```

但 skyward 每 2~5 秒退出重来一次（已循环 170+ 次），原因是：

```
skyward: recovery failed: open /dev/dri/card0: No such file or directory (os error 2)
```

→ **`mediatek-drm` 模块加载成功，但 DRM 设备没注册（没有 `/dev/dri/card0`），所以没有画面。**

---

## 1. 目标与硬约束

| 项 | 内容 |
|---|---|
| 设备 | Xiaomi xaga = Redmi Note 11T Pro / POCO X4 GT，MT6895 Dimensity 8100 |
| 目标 | QEMU 全系统模拟，进 recovery 且 **recovery UI 真正显示** |
| 硬约束 | **不改固件**（vendor/preloader/LK 用原厂）；字库必须 256G；LUN0-2 |
| 内存 | 上游 README 用 `-m 6G`（用户口头说 8G，存在出入，未解决） |
| 上游 | `Cyber-Mobile/xaga-qemu`（他们说已能进 rec，但**没有显示**） |

---

## 2. 两个仓库

```
/home/bkaneko/xaga-work/xaga-qemu          # QEMU fork，branch xaga，HEAD 98c23cb7f8
/home/bkaneko/xaga-6.12/xaga-mt6895-k6.12  # 内核移植仓库，HEAD abb94a788  ← 主要工作面
```

本文档 99% 讲第二个仓库。第一个仓库的改动只有：`hw/arm/mt6895.c`、`hw/i2c/meson.build`、
`scripts/run.sh`、`target/arm/tcg/helper-a64.c`，以及新增 `hw/i2c/aw8697.c`（震动，已跳过）。

---

## 3. 当前 blocker：完整根因链（**最重要**）

这是本次排查最花时间的部分，结论已经用日志逐环证实，**下一棒不要再从头查**。

### 3.1 现象

```
mtk-dsi 14017000.dsi: Waiting for bridge or panel driver        ← 每 0.5~1s 重复，永不停止
mediatek-drm.ko 加载成功（Loaded kernel module /lib/modules/mediatek-drm.ko）
但没有 /dev/dri/card0
```

### 3.2 逐环证据

1. **DSI 在等 panel**，代码在 `mediatek_v2/mtk_dsi.c` `mtk_dsi_probe()`：

```c
ret = mipi_dsi_host_register(&dsi->host);        // ① 注册 host
...
dsi->panel = of_drm_find_panel(remote_node);     // ② 找 panel（remote_node = /soc/dsi@14017000/panel1@0）
if (IS_ERR_OR_NULL(dsi->bridge) && IS_ERR_OR_NULL(dsi->panel)) {
        dev_info(dev, "Waiting for bridge or panel driver\n");
        ret = -EPROBE_DEFER;
        goto error;                              // ③ ★ error 里 mipi_dsi_host_unregister()
}
```

2. **panel 的 mipi-dsi 子设备确实被创建了**（在 ① 里，`mipi_dsi_host_register()` 会按 DT
   遍历 dsi 的子节点，为 `panel1@0`/`panel2@0` 各建一个 mipi-dsi 设备）。
   已用 `device_for_each_child()` 打印证实：

```
[XAGA-DBG]   dsi child: 14017000.dsi.0 of=/soc/dsi@14017000/panel1@0 bound=0 drv=(none)
[XAGA-DBG]   dsi child: 14017000.dsi.1 of=/soc/dsi@14017000/panel2@0 bound=0 drv=(none)
```

3. **panel 驱动注册本身没问题**：

```
[XAGA-DBG] lcm(42) driver_register ret=0
[XAGA-DBG] panel node lookup: /soc/dsi@14017000/panel1@0
[XAGA-DBG] dsi device lookup: 14017000.dsi
```

但 `bound=0` / `drv=(none)`，`lcm_probe()` **从未被调用**。

4. **★ 真正的死锁**：`mtk_dsi_probe()` 的 `error:` 路径里有
   `mipi_dsi_host_unregister(&dsi->host)`，**它会把上面那些 panel 子设备销毁**。
   于是每次 `-EPROBE_DEFER` 都"先删掉 panel 设备再返回"；
   而 panel 驱动只在模块加载那一刻 `mipi_dsi_driver_register()` 注册一次，
   之后再没有重新绑定的机会 → **panel 永远无法 probe → DSI 永远等到不了 panel**。

   一句话：**DSI 在等 panel 绑定，但它每等一次就把 panel 要绑的那个设备删一次。**

### 3.3 已打的补丁（**已编译+已打包，但还没启动验证**）

`kernel_device_modules-6.12/drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.c`：

- 等 panel 的分支改成 `goto defer_keep_host;`
- 新增 `defer_keep_host:` 标签，**直接 `return -EPROBE_DEFER`，不调用 `mipi_dsi_host_unregister()`**
- 原 `error:` 路径保持不变（真的硬件错误时仍要 unregister）

diff 约 +47 行（含大段注释说明）。

### 3.4 下一棒第一步：验证这个补丁

```bash
cd /home/bkaneko/xaga-work/xaga-qemu

# 1) 看 DSI 是否停止重复等待
grep -ac "Waiting for bridge or panel driver" OUTK.log      # 期望：0 或极小

# 2) 看 panel 是否 probe 成功、card0 是否出现
grep -a "XAGA-DBG" OUTK.log | grep -aiE "lcm_probe|card0"
grep -ac "dri/card0" OUTK.log                                # 期望：0（现在 172）

# 3) skyward 是否还活着
grep -a "skyward: recovery up" OUTK.log | tail -2            # 期望：只有 1 次，不再循环
```

**如果 card0 出来了**：立即截图验证 UI（见 §6.3），然后去做 §9 的剩余项。

**如果 DSI 不再重复等待但仍无 card0**：说明 panel 绑上了、DSI 过了，
问题转移到 `mediatek-drm` 的 component 绑定（`mtk_drm_bind` 需要 ovl/rdma/wdma/dsi/color 等
所有 component 都 ready）。用以下命令看还缺谁：

```bash
grep -aE "mediatek-drm|mtk_drm|component" OUTK.log | grep -aiE "wait|not ready|bind|fail" | tail -20
```

---

## 4. 已经做完的修复（按层）

### 4.1 模块分层 / 打包脚本（影响所有后续改动）

| 文件 | 改动 | 原因 |
|---|---|---|
| `scripts/layer-modules.py` | **deny/test 集合改为在 stage1 白名单之前计算，并从 seed1 里扣除** | 之前 deny 只作用于 stage2，白名单又把 `ufs-mediatek.ko` 拉回来 → `Driver 'ufshcd-mtk' is already registered` → init 死亡 `Attempted to kill init! exitcode=0x00007f00` |
| `scripts/gen-modules-load.py` | 新增 `EARLY`(tier0) / `CRITICAL`(tier1) 正则分档 | 保证 clk/pinctrl/regulator/spmi 先加载，ufs/phy/scsi/ipi 次之 |
| `scripts/modules-stage1.txt` | 追加 `mt6363-regulator`、`mt6368-regulator`、`rt5133-regulator`、`mtk-scpsys*`、`reset-ti-syscon`、`xaga-scmi-stub`、`drm_dma_helper`、`drm_display_helper` | 见下 |
| `scripts/modules-deny.txt` | 加入 `ufs-mediatek.ko`、`ufs-mediatek-dbg.ko`、`ufs_mediatek.ko`、`mtk_charger_framework.ko`；移出 `mmprofile.ko`、`mtk-smi-dbg.ko`、`mtk-scpsys.ko` | 见下 |
| `scripts/mkbootimg.py` | 新增（仓库自带） | AOSP mkbootimg 替代品 |
| `scripts/pack-all.sh` | `VENDOR_CMDLINE` 加 `fw_devlink=permissive` | 无效，见 §7 陷阱 3 |

### 4.2 构建系统补齐（原本根本不编译）

| 文件 | 改动 |
|---|---|
| `kernel_device_modules-6.12/Kbuild` | 加 `obj-y += drivers/dma-buf/`、`obj-y += drivers/pinctrl/`；取消 `drivers/rpmsg/` 注释 |
| `drivers/pinctrl/Makefile` | **新建**（OSS drop 里没有 → `pinctrl-mt6895`/`pinctrl-mtk-v2` 从未编出） |
| `drivers/dma-buf/Makefile` | **新建** → `obj-y += heaps/` |
| `drivers/misc/mediatek/Makefile` | 恢复 `slbc/`、`tinysys_scmi/` 目录规则 |
| `drivers/misc/mediatek/gate_ic/Makefile` | **重写**（原来是空的）→ `obj-m += rt4831a_drv.o`，提供 `_gate_ic_backlight_set` |
| `drivers/gpu/drm/panel/Makefile` | 追加 `obj-m += mtk_drm_gateic.o`，提供 `mtk_drm_gateic_set_backlight` |
| `drivers/regulator/Makefile` | 加 `mt6363-regulator.o`/`mt6368-regulator.o`/`rt5133-regulator.o`；注释掉 `mtk-dvfsrc-regulator.o`（用了 6.12 不再暴露的 `container_of(struct regulator)`） |
| `kernel/configs/xaga_bringup.config` | `# CONFIG_MTK_SCPSYS is not set`（内核树里的同名驱动会和 vendor 模块重名冲突） |

### 4.3 驱动适配

**新增 `drivers/misc/mediatek/tinysys_scmi/xaga-scmi-stub.c`（~130 行）**

真 `tinysys.c` 用了 6.12 未导出的 `scmi_protocol_handle` / `scmi_xfer` 内部字段，编不过。
stub 导出 `get_scmi_tinysys_info`（返回静态 `{sdev=NULL, ph=NULL}`）、
`scmi_tinysys_common_set/get`、`scmi_tinysys_slbc_ctrl`、`scmi_tinysys_event_notify`、
`scmi_tinysys_register_event_notifier`（全 `EXPORT_SYMBOL_GPL`），SCMI 操作一律返回 `-ENODEV`。
`tinysys_scmi/Makefile` 里把真的 `tinysys-scmi.o` 注释掉（标记 `XAGA-PORT-TEMP`）。

**`drivers/ufs/ufs-mediatek.c`**

- reset supplier 处于 `DL_STATE_DORMANT` 时不再 `-EPROBE_DEFER`，改 `dev_notice + goto skip_reset`
- ⚠ 目前还带着 `[XAGA-DBG]` 调试打印 + 一个直接调 `ufs_mtk_probe()` 的绕过调用，**交付前要删**

**`drivers/soc/mediatek/mtk-scpsys-mt6895.c`**：⚠ 也带着 4 处 `[XAGA-DBG]`

**DT `arch/arm64/boot/dts/mediatek/xiaomi_mt6895_common.dts`**

`ufshci` 节点的 `power-domains`、`vcc-supply`、`vccq2-supply` **全部注释掉**（带 `XAGA-PORT` 注释）。
三个都会导致 `-EPROBE_DEFER`（见 §4.4 的排查过程），注释后 UFS 立刻 probe 成功。
⚠ **这是为 QEMU 绕过的，真机正确性欠账，记在 §9 待办。**

### 4.4 UFS 排查踩过的坑（供参考，已解决）

`ufshci` 一直 probe 不了，`device_attach` 返回 `-517`。逐个排除：

1. `power-domains` 供应商 `1c001000.power-controller` 永不 bind → 去掉
2. 之后仍 `-517`，定位到 `ufshcd_pltfrm_init()` 在 host 注册前就拉 clocks/regulators → 
   `vcc-supply`/`vccq2-supply` 的 regulator lookup 在 defer
3. 三个全去掉后：`scsi host0: ufshcd`、`sda`/`sdb`（1024×4096）+ `sdc` 62480384×4096 = 256GB，
   `Attached SCSI disk`，`by-name/misc` 报错 331 → **0**

### 4.5 cmdq / 显示链符号闭合（本次主任务）

`mediatek-drm` 曾经缺 96 → 35 → 23 个符号，逐项补齐：

| 缺的东西 | 解决 |
|---|---|
| `mmprofile_*` | 把 `mmprofile.ko` 从 deny 里移出 |
| `mtk_smi_dbg_hang_detect` | 把 `mtk-smi-dbg.ko` 从 deny 里移出 |
| `mtk_rpmsg_create_channel` | 取消 `Kbuild` 里 `drivers/rpmsg/` 注释 |
| slbc 相关 | 恢复 `slbc/` 目录规则 |
| backlight | 补 `gate_ic`、`mtk_drm_gateic` 的 Makefile |
| SCMI | `xaga-scmi-stub.c` |
| `drm_gem_dma_vm_ops` 等 | **`drm_dma_helper.ko`/`drm_display_helper.ko` 显式加进 stage1**（见 §7 陷阱 4） |

结果：`[272.03] init: Loaded kernel module /lib/modules/mediatek-drm.ko` ✅

另外禁掉 `mtk_charger_framework.ko`：它的 `dfx_report_det_work_func` 对 NULL `power_supply`
调 `power_supply_get_property` → `pc: power_supply_get_property+0x0/0xd8` NULL deref 复位。
recovery 不需要它。

---

## 5. 构建 / 打包 / flash / 启动（照抄即可）

### 5.1 编译

```bash
cd /home/bkaneko/xaga-6.12/xaga-mt6895-k6.12
export CLANG=/usr/lib/llvm-19 MODPOST_WARN=1
./scripts/build.sh vendor          # 只重编 vendor 模块，几分钟
# ./scripts/build.sh kernel        # 改了内核本体才需要（很久）
# ./scripts/build.sh dtb           # 改了 dts 才需要
```

`build.sh` 其它 target：`env | wire-check | defconfig | kernel | vendor | install | dtb | all | clean`

### 5.2 打包（**模块集一有变化就必须先 refresh-pool**）

```bash
cd /home/bkaneko/xaga-6.12/xaga-mt6895-k6.12
./scripts/refresh-pool.sh
export CLANG=/usr/lib/llvm-19 MKBOOTIMG=$PWD/scripts/mkbootimg.py   # 不设 MKBOOTIMG 会失败
./scripts/pack-all.sh
```

当前产出（**这就是 `vendor_boot` 只剩 13.3MB 余量的原因，加模块要小心**）：

```
boot.img          15421440    上限 67108864
vendor_boot.img   53805056    上限 67108864   用 80.2%，剩 13303808
dtbo.img             86519    上限 33554432
vendor_dlkm.img   10227712    上限 19435520
```

分层统计：模块池 362 个 → 第一阶段 128 个 / 20.18 MiB，第二阶段 158 个 / 19.16 MiB，
不发布 76 个（黑名单 17 / 测试 13 / 不闭合 47）。

### 5.3 splice + flash

**关键：LK 只接受原厂 `boot_a.img` 的布局**（`g_boot_info.hdr_loaded` 要被 AVB 的
`boot_post_processing()` 置位，只有 stock boot.img 满足）。所以必须把自编译的 gzip 内核
**塞进 stock boot.img 的 kernel slot**（15536608 字节，不足补 0），而不是直接用 `out/images/boot.img`。

```bash
cd /home/bkaneko/xaga-6.12
python3 - <<'PY'
import struct
stock=bytearray(open('stockbak/boot_a.img','rb').read())
ks=struct.unpack_from('<I',stock,8)[0]; pg=4096
our=open('xaga-mt6895-k6.12/out/images/boot.img','rb').read()
oks=struct.unpack_from('<I',our,8)[0]
new=bytearray(stock)
new[pg:pg+ks]=our[pg:pg+oks]+b'\0'*(ks-oks)
open('/tmp/boot_splice.img','wb').write(new)
print("spliced: kernel slot", ks, "ours", oks)
PY
```

写入 `data/lu2.img`（**分区字节偏移，硬编码**）：

```bash
cd /home/bkaneko/xaga-work/xaga-qemu
python3 - <<'PY'
I='/home/bkaneko/xaga-6.12/xaga-mt6895-k6.12/out/images'
f=open('data/lu2.img','r+b')
f.seek(1024458752); f.write(open('/tmp/boot_splice.img','rb').read())      # boot_a
d=open(I+'/vendor_boot.img','rb').read()
f.seek(1091567616); f.write(d); f.write(b'\0'*(67105280-len(d)))            # vendor_boot_a，必须补齐
f.flush(); print("flashed")
PY
```

其它偏移：`dtbo_a` 1158676480、`lk_a` 932184064、`super` 2004877312。

### 5.4 启动

```bash
# /tmp/run_k612.sh 内容（已验证可用）
cd /home/bkaneko/xaga-work/xaga-qemu
export MTK_MEM=6G MTK_LU2_SNAP=1 MTK_KINFO_FLAG0=1 MTK_WDT_STATUS_VAL=1
export MTK_BOOT_MODE=2 MTK_PWR_STATE=1 MTK_NO_ATFLOG=1 MTK_NO_GTAPLANT=1
export MTK_NO_XHCI=1 MTK_GZ_SKIP=1 MTK_NO_FASTMETA_STRAP=1 MTK_NO_HOMEKEY_STRAP=1
./build/qemu-system-aarch64 -M mt6895,preloader=fw/LUA_1,gpt=fw/gpt_512.bin,data=data/lu2.img,entry-bytes=3072 \
  -m 6G -smp 1 -display none -monitor none -icount shift=6,sleep=off -accel tcg,tb-size=256 \
  -serial file:OUTK.log
```

**用 `/tmp/retry_boot.sh`**：早期 HALT 约 30% 概率（见 §7 陷阱 1），它会自动重试到内核真正启动。
日志固定写到 `/home/bkaneko/xaga-work/xaga-qemu/OUTK.log`。

**时间预算**：pre-Linux ~215s（guest）→ 内核 t=0 → `mediatek-drm` 在 t≈272 → panel 在 t≈275 →
skyward 在 t≈630。**墙钟约 6 分钟**才有有用信息，单次验证预留 700s（`timeout 700`）。

---

## 6. 调试手段

### 6.1 看日志

```bash
cd /home/bkaneko/xaga-work/xaga-qemu
grep -a "skyward:" OUTK.log | tail -5
grep -ac "dri/card0" OUTK.log
grep -aiE "mediatek-drm|mtk-dsi|Waiting for bridge" OUTK.log | tail -10
```
（日志里有 ANSI/二进制，**一律用 `grep -a`**）

### 6.2 dump 运行时 FDT（`/tmp/k3.dts` 就是这么来的）

```bash
# 用 /tmp/run_dump.sh（带 -monitor unix:/tmp/mon2.sock）启动
socat - unix-connect:/tmp/mon2.sock <<< "pmemsave 0x47c80000 0x400000 /tmp/fdt.bin"
dtc -I dtb -O dts /tmp/fdt.bin -o /tmp/k3.dts
```
注意：**不装 `device-tree-compiler` 时 `dtc` 会静默产出空文件**，会导致"UFS 节点不存在"的错误结论。

### 6.3 截屏验证 UI

QEMU 侧支持 `MTK_FBDUMP=/tmp/fb/f`（每帧 dump 到目录）。card0 出来后再用这个确认真的画出来了。

### 6.4 调试打印风格

现存调试打印统一前缀 `[XAGA-DBG]`，用 `grep -a "XAGA-DBG" OUTK.log` 一次性看全。
⚠ **根因定位完必须删干净**（`ufs-mediatek.c` 12 处、`mtk-scpsys-mt6895.c` 4 处、
`mtk_dsi.c` 2 处、`panel-l16-42-02-0a-dsc-vdo.c` 8 处），否则不能交付。

---

## 7. 已知陷阱（都是踩过的血）

1. **早期 HALT 是偶发**：`HALT: spinning forever..., ret = 0`，约 2500 行处（LK/BL2 阶段）。
   **不是我们的改动导致的**，直接重跑。`retry_boot.sh` 已自动处理。

2. **不要用 `pkill -f retry_boot.sh`** —— 会匹配到自己的 shell 把命令自己杀掉。
   用 `pkill -x qemu-system-aar`。

3. **内核 cmdline 由 bootconfig 重写**：`boot.img` 和 `vendor_boot.img` 的 cmdline 字段
   **不生效**（日志首行 `Kernel command line:` 里看不到你加的参数）。
   所以 `fw_devlink=permissive` 试过但**没生效**。要加内核参数得改 bootconfig。

4. **★ 符号闭包盲点**：任何来自"内核树模块"的符号会出现在 `out/Module.symvers`，
   `layer-modules.py` 会误判成"内核已提供"从而不发布该模块 → insmod 时才炸
   `Unknown symbol xxx`。`drm_dma_helper`/`drm_display_helper` 就是这样漏的，
   必须在 `modules-stage1.txt` 里**显式列出**。

5. **deny 必须早于 whitelist 计算**（已在 `layer-modules.py` 修好，别再退回去）。

6. **deny 会级联**：早期 deny `mtk-scpsys.ko` 连带干掉了 `mtk-scpsys-mt6895`
   （缺 `init_scp`/`mtk_register_power_domains`）。

7. **模块集变化后必须先 `./scripts/refresh-pool.sh` 再 `pack-all.sh`**，否则打进旧 .ko。

8. **`pack-all.sh` 必须设 `MKBOOTIMG=$PWD/scripts/mkbootimg.py`**，否则报 `ERROR: 缺少 mkbootimg`。

9. **`vendor_boot_a` 必须是 67105280 字节**，短了要补 0。

10. **`vendor_boot.img` 只剩 13.3MB 余量**，加模块前先看 §5.2 的统计。

11. **`mediatek-drm` 的 DRM 注册依赖 DSI 组件**：不是"模块加载成功 = card0 出现"。

12. QEMU 仓库那边还有：skyward 震动/Haptic 重启循环、USB gadget `-524`。
    **上游那边不要报 fastmeta/homekey strap 的回归**（用户明确要求"不用报上去"）。

---

## 8. 关键事实速查

| 项 | 值 |
|---|---|
| 字库 | `data/lu2.img` = 255,919,652,864 B（256 GB 十进制），满足硬约束 |
| 用户数据盘 | `sdc` 62480384 × 4096 = 256 GB |
| stock boot kernel slot | 15536608 B（当前 gzip 内核 13541897 B） |
| boot header | v4，1584 B；vendor_boot v4 2128 B；vrt entry 108 B |
| vendor_boot 布局 | `header \| vendor_ramdisk \| dtb \| vrt \| bootconfig`，均 4096 对齐 |
| 工具链 | `/usr/lib/llvm-19`（Debian clang 19.1.7）替代 AOSP clang-r536225 |
| 宿主核数 | 20 |
| skyward | `/system/bin/recovery`，Xiaomi recovery UI（Rust），v0.3.3，配置 `/skyward/device.toml` |
| 面板 | `panel-l16-42-02-0a-dsc-vdo`（compatible `l16_42_02_0a_dsc_vdo,lcm`），1080×2460 |

`out/.config` 关键项：
`CONFIG_MTK_SCPSYS`(unset)、`CONFIG_DEVICE_MODULES_MTK_SCPSYS=m`、`CONFIG_REGULATOR_MT6363=m`、
`CONFIG_RESET_TI_SYSCON=m`、`CONFIG_DRM_MEDIATEK=m`、`CONFIG_EROFS_FS=y`、`CONFIG_RPMSG_MTK=m`、
`CONFIG_MTK_GATE_IC=y`、`CONFIG_DRM_MIPI_DSI=y`

---

## 9. 待办清单

### P0 — 当前 blocker
- [ ] 验证 `defer_keep_host` 补丁 → `/dev/dri/card0` 是否出现（§3.4）
- [ ] 若 DSI 过了但 DRM 仍不注册 → 查 `mtk_drm_bind` 的 component 列表谁还没 ready
- [ ] card0 出来后用 `MTK_FBDUMP` 截图，确认 recovery UI 真的画出来

### P1 — recovery 功能完整
- [ ] **RTC 缺失**：`/sys/class/rtc/rtc0/since_epoch` 不存在（skyward 报 `clock not set`）
      → rtc 驱动模块没发布，查闭包加进 stage1
- [ ] **vendor_a 挂载失败**：
      `mount vendor_a: /dev/block/dm-5 holds none of erofs, ext4, f2fs`，
      另有 `device-mapper: table: 254:0: linear: Device lookup failed (-EROFS)` 和
      `erofs: (device sdc8): erofs_read_superblock: cannot find valid erofs superblock`
      → super 分区 / dm-linear 链路问题

### P2 — 代码清理（交付前必须）
- [ ] 删掉所有 `[XAGA-DBG]`：`ufs-mediatek.c`(12)、`mtk-scpsys-mt6895.c`(4)、
      `mtk_dsi.c`(2)、`panel-l16-42-02-0a-dsc-vdo.c`(8)
- [ ] 删掉 `panel-l16-42-02-0a-dsc-vdo.c` 里临时改的
      `module_init(lcm_dbg_init)` → 恢复 `module_mipi_dsi_driver(lcm_driver)`
      （含 `xaga_attach_cb` / 各种 lookup 打印）
- [ ] 删掉 `ufs-mediatek.c` 里直接调用 `ufs_mtk_probe()` 的绕过代码

### P3 — 真机正确性欠账
- [ ] 恢复 `ufshci` 的 `power-domains` / `vcc-supply` / `vccq2-supply` 和
      `-EPROBE_DEFER` 语义（现在为 QEMU 注释掉）
- [ ] 用 6.12 SCMI 内部 API 重写 `tinysys-scmi`，替换 `xaga-scmi-stub`

### P4 — 仍未发布的模块（符号不闭合，10 个）
`leds-mtk-disp` `mt6359p_battery` `mtk_chg_type_det` `mtk_disp_sec` `mtk_pd_adapter`
`mtk_pd_charging` `mtk_sec_heap` `pd_cp_manager` `rt5133-regulator` `sc8551`

---

## 10. 交接时最重要的一句

**不要去碰固件，不要重新从 UFS/模块分层排查。**
UFS 和模块分层已经是好的（三个 LUN + by-name 全通 + 符号闭合自检全绿）。
现在**唯一**要解决的是 §3 那条 DSI↔panel 死锁链，补丁已经写好并打包，只差一次启动验证。
