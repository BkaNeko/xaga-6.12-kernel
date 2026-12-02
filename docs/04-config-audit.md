# 04 - 配置审计：剔除不存在的硬件（DP / USB3）、开机必需子系统核对与 bring-up 策略

> 目标设备：Redmi Note 11T Pro（xaga）/ MT6895 天玑 8100，Linux 5.10 → 6.12（Android GKI 形态）。
> 本文是**纯静态分析 + 只改配置**的结果：**没有编译**、没有跑 `defconfig`、没有动 `out/`。
> 审计对象：`out/.config`（10106 行本地基线快照）、两侧 Kconfig（`kernel/`、`kernel/kernel_device_modules-6.12/`）、
> 5.10 基线（`/home/zhaoqing412/pt/xaga6-12/src/xaga-baseline/`）与 6.12 设备树。
> 产出动作：仅在 `kernel/kernel_device_modules-6.12/kernel/configs/xaga_bringup.config` **追加**一段覆盖项（25 个符号关闭，33 行配置）。

编号说明：`docs/README.md` 里 04 号原预留给"5.10→6.12 符号映射 + `unmapped.txt` 决断 + `=y`/`=m` GKI 合规"。
本文按 Lead 指派完成的是**另一条主线**（硬件不存在项剔除 / 开机必需项核对 / bring-up 稳妥策略），
两者主题相邻但不重叠，建议后续合并为一份 04（见文末"待决事项"）。

---

## 0. 结论摘要（TL;DR）

| 项目 | 结论 |
|---|---|
| DP / eDP / DPTX 类已启用项 | **2 项**：`TYPEC_DP_ALTMODE=y`、`TYPEC_MUX_DP_SELECTOR=m` → 已关；DRM/PHY 侧（`DRM_MEDIATEK_DP`、`PHY_MTK_DP`、`*DPTX*`）本来就是 `not set`，保持 |
| USB3 / XHCI 类已启用项 | **10 项**（XHCI 核心 + 平台 + MTK glue + dwc3 + UAS + t-phy 等）→ 已关；USB2/OTG/typec 充电链路全部保留 |
| 关闭方式的关键机制 | `USB_MTU3` 的 Kconfig 有 `select USB_XHCI_MTK if USB_XHCI_HCD`：**不先关 `USB_XHCI_HCD` 核心，MTK xHCI glue 写了 `is not set` 也会被 select 回来** |
| 开机必需子系统核对 | 存储 / 串口日志 / 电源 / 时钟引脚中断 / CPU / 定时看门狗 / 调试 / 其它（8 组、60 余个符号）：**1 项建议关闭（LPM，已关）**、**2 项"符号在但驱动不在"**（eMMC/SD、typec mux 框架），其余全部 OK 或按既有决定保持 |
| 真正缺的东西 | 不是配置项，而是 **eMMC/SD 驱动缺口**（`mmc1` 的 compatible 匹配不到任何已编译驱动）与 **dm 侧多处 obj 行被注释/目录未进 Kbuild**（配置 `=m` 却没有产物） |
| bring-up 已关闭项（会阻塞首启） | LPM 深睡（`MTK_LOW_POWER_MODULE` + 8 个 `MTK_LPM_MT*` 平台变体） |
| 需要他人配合的动作 | ① DT 侧把 `ssusb` 的 `u3port0 PHY_TYPE_USB3` 摘掉；② `scripts/modules-first-stage.txt` 删 `phy-mtk-tphy.ko`；③ bootargs 加 `earlycon` |
| 首次 bring-up 最可能卡的 3 点 | ① UFS 模块与第一阶段装载（挂 `/data` 前）② USB2/OTG 与 typec mux ③ 日志不可见（`console=ttynull` + 串口驱动是模块） |

---

## 1. 方法与可复现命令

```bash
cd /home/zhaoqing412/pt/xaga6-12/xaga_kernel_6.12

# 1) 列出 out/.config 里所有 DP / eDP / DPTX / altmode 相关项
grep -niE 'CONFIG_\w*(DPTX|_DP_|DP_AUX|DISPLAYPORT|EDP)' out/.config

# 2) 列出 USB3 / XHCI 相关项
grep -nE '^(# )?CONFIG_(USB_XHCI|USB_DWC3|USB_MTU3|PHY_MTK|TYPEC|USB_.*SS|USB_UAS)' out/.config

# 3) 逐个符号核对"当前值 + Kconfig 定义处"（本文所有表格数据的来源）
for s in SCSI_UFS_MEDIATEK MMC_MTK SERIAL_8250_MT6577 MTK_AEE_FEATURE PSTORE_CONSOLE \
         MTK_CHARGER GAUGE_MT6375 COMMON_CLK_MT6895 PINCTRL_MT6895 MTK_IOMMU MTK_SMI \
         MTK_LOW_POWER_MODULE MTK_CPUQOS_V3 MTK_CPUX_TIMER MEDIATEK_WATCHDOG; do
  printf '%-32s ' "$s"; grep -E "^(# )?CONFIG_${s}(=| is not set)" out/.config | tr '\n' '|'; echo
done

# 4) 校验追加段格式（merge_config.sh 只认严格格式，见 §1.1）
python3 - <<'PY'
import re
for i,l in enumerate(open('kernel/kernel_device_modules-6.12/kernel/configs/xaga_bringup.config'),1):
    s=l.rstrip('\n')
    if s.startswith('#') and re.match(r'^#\s*CONFIG_[A-Za-z0-9_]+', s) \
       and not re.match(r'^# (CONFIG_[A-Za-z0-9_]+) is not set$', s):
        print('格式非法:', i, s)
PY
```

### 1.1 为什么 `# CONFIG_X is not set` 那行后面不能写注释

`kernel/scripts/kconfig/merge_config.sh:121`：

```sh
SED_CONFIG_EXP2="s/^# \(${CONFIG_PREFIX}[a-zA-Z0-9_]*\) is not set$/\1/p"
```

行尾多一个 `# 说明` 就匹配不上 → 该行只被当作普通注释抄进 `.config` → `olddefconfig` 时符号**静默保持原值**。
所以 `xaga_bringup.config` 里所有依据都写在符号上方的独立注释行，这是硬约束（已有段落也是这么写的）。

### 1.2 配置片段的优先级（决定了写在哪）

`scripts/build.sh` 的合并顺序（后者覆盖前者，`xaga_bringup.config` 最后）：

```
gki_defconfig → mt6895_overlay.config → xaga.config → sign.config → xaga_bringup.config
```

本审计的 25 项全部写在 `xaga_bringup.config`，属于**最高优先级、本地维护**的 bring-up 覆盖项；
自动生成的 `mt6895_overlay.config` / `xaga.config` 一个字都没改。

---

## 2. 因硬件不存在而剔除：DisplayPort（DP / eDP / DPTX）

### 2.1 事实与判定依据

| 依据 | 内容 |
|---|---|
| 硬件事实（用户明确告知） | xaga **不支持 DisplayPort**：不接 DP 显示器、无 DP 输出通路 |
| 5.10 基线 | `arch/arm64/configs/vendor/{xaga,xiaomi_mt6895}.config` 里**没有** `DRM_MEDIATEK_DP` / `PHY_MTK_DP` / `*DPTX*`；DP mux 类只有 `TYPEC_MUX_DP_SELECTOR=m`（mt6895 **多机型共享**配置，别的机型在用） |
| 6.12 设备树 | `mt6895.dts` 有 `dp_tx: dp-tx@14800000`（第 6830 行）与 `dp_intf`（第 6798 行）节点，且**没有** `status = "disabled"`。但 6.12 OSS 树的 DP 驱动符号默认是关的，节点无驱动 = 不 probe，因此**配置层不需要额外动作**；将来若为别的机型打开 DP 才需要回来处理这里 |
| 5.10 dts | `src/xaga-baseline/.../xaga*.dts*` 中无 `dptx` / `dp_tx` / `edp` 任何引用（`grep -nEi 'dptx\|dp_tx\|edp' xaga*.dts*` 无输出） |

### 2.2 剔除清单

| 能力 | 符号 | 审计前 | 处理 | 依据 |
|---|---|---|---|---|
| typec DP altmode 协商 | `TYPEC_DP_ALTMODE` | `y` | **关**（本次） | 无 DP，只会在 typec 协商时空等 partner；`drivers/usb/typec/altmodes/Kconfig:5` |
| MTK USB/DP 信号选择器 | `TYPEC_MUX_DP_SELECTOR` | `m` | **关**（本次） | 板级无此开关芯片；5.10 为多机型共享项 |
| Parade PS5169（USB3+DP redriver） | `TYPEC_MUX_PS5169` | `m` | **关**（本次） | 同上；且 `typec/mux/Makefile` 只编 `pi3dpx1205a.o`，这个 `.o` 本就不会产出 |
| Parade PS5170（USB3+DP redriver） | `TYPEC_MUX_PS5170` | `m` | **关**（本次） | 同上 |
| TI FUSB304 cross switch | `TYPEC_MUX_FUSB304` | `m` | **关**（本次） | 同上 |
| NXP PTN36241G（USB3 redriver） | `TYPEC_MUX_PTN36241G` | `m` | **关**（本次） | 同上 |
| MTK DRM DP 输出 | `DRM_MEDIATEK_DP` | `n` | 保持 | 无 DP 硬件 |
| MTK DPTX 自动 | `DRM_MEDIATEK_DPTX_AUTO` | `n` | 保持 | — |
| MTK eDPTX 自动 | `DRM_MEDIATEK_EDPTX_AUTO_SUPPORT` | `n` | 保持 | — |
| MI DP AUX 极性交换 | `MI_DP_AUX_PN_SWAP` | `n` | 保持 | — |
| DP PHY | `PHY_MTK_DP` | `n` | 保持 | — |
| eDP 面板 | `DRM_PANEL_EDP` | `n` | 保持 | — |
| DRM DP helper 库 | `DRM_DISPLAY_DP_HELPER` | `y` | **保留** | 纯 helper 库（`drm_dp_*` 公共代码），不含硬件通路；DRM 通用代码会引用，关掉得不偿失 |

### 2.3 明确"不要误伤"的相邻项（保留）

| 符号 | 值 | 说明 |
|---|---|---|
| `MTK_USB_TYPEC_MUX` | `m` | typec mux 框架，xaga dts 的 `typec_mux_switch` 节点要用 |
| `TYPEC_MUX_FSA4480` | `m` | 模拟耳机/USB2 切换，xaga 在用（5.10 `xaga.config` 里就是它） |
| `MTK_USB_TYPEC` / `MTK_TYPEC_WATER_DETECT` | `m` | 充电/接口检测 |
| `TCPC_CLASS` / `TCPC_MT6375` / `USB_POWER_DELIVERY` | `m` | PD/充电协商 |
| `TYPEC` / `TYPEC_TCPM` / `TYPEC_UCSI` | `y` | typec 框架（UCSI 见 §5.4 建议项） |

---

## 3. 因硬件不存在而剔除：USB 3.0 / XHCI

### 3.1 事实与判定依据

| 依据 | 内容 |
|---|---|
| 硬件事实（用户明确告知） | xaga **没有 USB 3.0**：USB 只走 2.0（device/OTG + 充电），MTU3 的 USB2 部分可保留 |
| 6.12 设备树（最强证据） | `mt6895.dts:9799` `ssusb: usb0@11201000` 里 **`maximum-speed = "high-speed"`**（第 9817 行）——平台 dts 自己就把这口限死在 USB2 HS；`ssusb1` 同样是 `high-speed` |
| 6.12 设备树（需要注意的残留） | 同一节点第 9807-9808 行 `phys = <&u2port0 PHY_TYPE_USB2>, <&u3port0 PHY_TYPE_USB3>`，并带 `mediatek,usb3-drd` / `usb3-u1gou2-disable`。**PHY 列表里还挂着 USB3 port，见 §7 卡点 ②** |
| 5.10 基线 | `xiaomi_mt6895.config` 只有 `USB_MTU3=m`、`USB_MTK_HDRC=m`、`MTK_MUSB_QMU_*`、`PHY_MTK{TPHY,XSPHY}=m`，**没有 `USB_XHCI_*`** → 6.12 里 `USB_XHCI_HCD=y`/`USB_XHCI_MTK=m` 来自 GKI 与 `mgk_64_k612_defconfig` 的通用默认，不是 xaga 需要 |

### 3.2 关键机制：为什么必须先关 XHCI 核心

`kernel/drivers/usb/mtu3/Kconfig:10`（dm 侧同一句：`kernel/kernel_device_modules-6.12/drivers/usb/mtu3/Kconfig:11`）：

```kconfig
config USB_MTU3
	...
	select USB_XHCI_MTK if USB_SUPPORT && USB_XHCI_HCD
```

`select` 会压过片段里的 `# CONFIG_USB_XHCI_MTK is not set`。所以顺序必须是
**先 `USB_XHCI_HCD=n`**（select 条件不成立）→ MTK xHCI glue 才能真正关掉。

关掉 XHCI 不影响 USB2/OTG，已在代码层确认：

- 内核侧 MTU3 匹配 `mediatek,mtu3` / `mediatek,mt6895-mtu3`（`kernel/drivers/usb/mtu3/mtu3_plat.c:616-617`，设备树节点见 `mt6895.dts:9800`）；
- host 侧 xhci 驱动缺席时 `ssusb_host_register()` 在 `ssusb->xhci_pdrv == NULL` 处**直接 `return 0`**
  （`kernel/kernel_device_modules-6.12/drivers/usb/mtu3/mtu3_host.c:640-668`）→ gadget/OTG 照常 probe，只是 host 模式自动跳过；
- MTU3 不直接链接 xhci 核心符号（只用 `to_platform_driver()` 取指针），因此**不会出现 modpost 未定义符号**。

### 3.3 剔除清单

| 能力 | 符号 | 审计前 | 处理 | 依据 |
|---|---|---|---|---|
| xHCI 核心 | `USB_XHCI_HCD` | `y` | **关**（本次） | 无 USB3；且必须关它才能解除下面 3 项的 select |
| xHCI PCI | `USB_XHCI_PCI` | `y` | **关**（本次） | 无 PCIe/USB3 卡 |
| xHCI platform | `USB_XHCI_PLATFORM` | `y` | **关**（本次） | 同上 |
| xHCI sideband | `USB_XHCI_SIDEBAND` | `y` | **关**（本次） | 侧带通知服务于 DP/tcpc 复用，无 DP |
| MTK xHCI glue（内核树） | `USB_XHCI_MTK` | `m` | **关**（本次） | `drivers/usb/host/xhci-mtk.c` 匹配 `mediatek,mtk-xhci`，会去 probe `xhci0/xhci1` 节点 |
| MTK xHCI glue（厂商树） | `DEVICE_MODULES_USB_XHCI_MTK` | `m` | **关**（本次） | dm 的 `drivers/misc/mediatek/usb/` 未进 `Kbuild`（§5.2），本就空转；显式关掉避免误导 |
| dwc3（USB3 DRD 控制器） | `USB_DWC3` | `y` | **关**（本次） | mt6895 走 MTU3，不用 dwc3；`USB_DWC3_DUAL_ROLE/HAPS/OF_SIMPLE/QCOM` 随之失效 |
| UAS（USB Attached SCSI） | `USB_UAS` | `y` | **关**（本次） | 只在 USB3 SuperSpeed 下有实际意义 |
| USB3/PCIe 组合 PHY（t-phy） | `PHY_MTK_TPHY` | `m` | **关**（本次） | mt6895 dts 的 USB PHY 是 `xsphy`（`mt6895.dts:9887`），无 t-phy 节点 |
| FPGA u3phy | `PHY_MTK_FPGAPHY` | `m` | **关**（本次） | `mt6895.dts` 的 `u3fpgaphy` 节点 `status = "disabled"` |

### 3.4 明确"不要误伤"的 USB2 / OTG / 充电链路（全部保留）

| 符号 | 值 | 作用 |
|---|---|---|
| `USB_MTU3` + `USB_MTU3_DUAL_ROLE` | `m` / `y` | USB2 device/OTG 主通路（内核树版本） |
| `PHY_MTK_XSPHY` | `m` | `u2port0` 必需；xaga 还在这里配 USB2 眼图（`xaga-mt6895.dtsi:14`） |
| `USB_MTK_HDRC` | `m` | USB2 HS host |
| `MTK_MUSB_QMU_SUPPORT` / `_PURE_ZLP` / `DRV_36BIT` | `y` | USB2 HS QMU 加速 |
| `USB_MTK_OTG` / `USB_ROLE_SWITCH` / `EXTCON_MTK_USB` | `y` | OTG 角色切换（adb/挂载都靠它） |
| `USB_CONFIGFS*`（ACM/NCM/ECM/EEM/MASS_STORAGE/F_FS/MTP/HID） | `y` | adb/MTP/网络共享 |
| `MTK_CHARGER` / `CHARGER_MT6360` / `CHARGER_MT6375` / `MTK_CHARGER_TYPE_DETECT` | `m` | 充电 |
| `GAUGE_MT6375` / `GAUGE_BQ28Z610` | `m` | 电量计 |
| `TCPC_CLASS` / `TCPC_MT6375` / `USB_POWER_DELIVERY` | `m` | 充电协商（PD/PPS） |
| `MTK_USB_CONFIGFS_RNDIS` / `MTK_USB_TYPEC_MUX` | `m` | RNDIS 与 typec 复用 |

> 说明：`USB_GADGET=y`、`USB_CONFIGFS=y` 等是 GKI 基础项，不在本次调整范围。

---

## 4. 开机必需子系统核对表

约定：结论列 `OK` = `out/.config` 已满足；`已补` = 本次新增/确认的改动；`建议关闭` = 本次关闭；
`⚠ 缺口` = 配置在但驱动不在（详见 §5）；`依据` 列给 5.10 对应项或 6.12 侧实证。

### 4.1 存储

| 能力 | 符号 | 当前值 | 结论 | 依据 |
|---|---|---|---|---|
| SCSI/UFS 框架 | `SCSI_UFSHCD` / `SCSI_UFSHCD_PLATFORM` | `y` / `y` | OK | GKI 基础 |
| UFS 控制器（MTK） | `SCSI_UFS_MEDIATEK` | `m` | OK | 5.10 同名；6.12 内核树 `drivers/ufs/host/ufs-mediatek.c` 匹配 `mediatek,mt8183-ufshci`（`mt6895.dts:5463` 用的正是这个 compatible） |
| UFS vendor 钩子库 | `UFS_MEDIATEK_INTERNAL` | `y` | OK | 6.12 dm 侧 UFS 源码被并入内核树后的开关 |
| UFS 调试 | `SCSI_UFS_MEDIATEK_DBG` | `m` | OK | 仅调试；注意 dm 侧 `ufs-mediatek-dbg.o` 未编译（§5.2） |
| UFS PHY | `PHY_MTK_UFS` | `m` | OK | 5.10 同名；dts `ufsphy` 节点存在 |
| PHY 时钟/复位依赖 | `RESET_TI_SYSCON` | `m` | OK | `DEVICE_MODULES_SCSI_UFS_MEDIATEK` 的 select 项 |
| UFS 卡加密 | `SCSI_UFS_CRYPTO` | `y` | OK | fbe 需要 |
| eMMC/SD 控制器 | `MMC_MTK` | `m` | **⚠ 缺口** | 6.12 内核树 `mtk-sd.c` 只匹配 `mt81xx/mt27xx-mmc`，**不匹配** xaga dts 的 `mediatek,common-mmc-v2`（`mt6895.dts:3365`）；能匹配的 dm `mtk-mmc.c` 的 obj 行被注释（§5.1） |
| eMMC/SD CQHCI | `MMC_CQHCI` | `m` | OK | 内核树版本可用 |
| MMC 块设备 | `MMC_BLOCK` | `y` | OK | 挂 SD 卡的前提 |

> 根文件系统在 **UFS** 上，eMMC/SD 只影响 SD 卡功能 → eMMC/SD 缺口**不阻塞首次开机**，但要登记为遗留项。

### 4.2 串口 / 日志

| 能力 | 符号 | 当前值 | 结论 | 依据 |
|---|---|---|---|---|
| 8250 核心 + console | `SERIAL_8250` / `SERIAL_8250_CONSOLE` | `y` / `y` | OK | GKI 基础；`earlycon=uart8250,mmio32,...` 依赖它 |
| MTK 串口驱动 | `SERIAL_8250_MT6577` | `m` | OK（模块） | 5.10 同名；dts `apuart0: serial@11001000` compatible=`mediatek,mt6577-uart` |
| UART DMA | `MTK_UART_APDMA` | `m` | OK | dts 里 uart 有 `dmas` 指向 apdma |
| AEE 框架 | `MTK_AEE_FEATURE` | `m` | OK | 5.10 同名（`MTK_AEE_*`） |
| AEE 各部件 | `MTK_AEE_AED` / `_IPANIC` / `_HANGDET` | `m` | OK | 抓 panic/hang |
| pstore 框架 | `PSTORE` | `y` | OK | bring-up 抓上一轮日志的关键 |
| pstore/ram | `PSTORE_RAM` | `y` | OK | ⚠ 依赖 ramoops 平台设备，见下一行 |
| pstore ramoops 后端 | 6.12 **无** `CONFIG_RAMOOPS` 符号 | — | OK | 内核里 ramoops 由平台设备注册；MTK 路线是 mrdump + LK 参数（`drivers/misc/mediatek/aee/mrdump/mboot_params.c` 从 boot params 取 `pstore_addr/size/console_size/pmsg_size`）。**6.12 dts 无 ramoops 节点**，需确认 mrdump 路线是否随 vendor_boot 生效 |
| pstore console | `PSTORE_CONSOLE` | `y` | OK | 串口日志落 pstore |
| pstore pmsg | `PSTORE_PMSG` | `y` | OK | 用户态日志落 pstore |
| DRAM log 存储 | `MTK_DRAM_LOG_STORE` | `m` | OK | 5.10 同名；`_ADDR=0x0011DF00` / `_SIZE=0x100` 已由平台 overlay 给出 |
| MTK printk 扩展 | `MTK_PRINTK` | `m` | OK | 5.10 同名（任务里写作 "MTK_MT PRINTK"） |
| 内核日志缓冲 | `LOG_BUF_SHIFT` | `21`（2 MB） | OK | 5.10 `xiaomi_mt6895.config` 同为 21 |
| 早期 console 入口 | `CMDLINE` | `console=ttynull ...` + `CMDLINE_EXTEND=y` | **需 bootargs 配合** | GKI 默认 `console=ttynull`；`CMDLINE_EXTEND=y` 允许 LK 追加，但 `8250_mtk` 是**模块**，早期日志仍拿不到 → 见 §7 卡点 ③ |

### 4.3 电源（PMIC / charger / gauge / regulator）

| 能力 | 符号 | 当前值 | 结论 | 依据 |
|---|---|---|---|---|
| SPMI 总线 | `SPMI` | `y` | OK | GKI 基础 |
| MTK SPMI PMIF | `SPMI_MTK_PMIF` | `m` | OK | 5.10 同名 |
| PMIC wrapper | `MTK_PMIC_WRAP` | `m` | OK | 5.10 同名 |
| PMIC MFD（MT6363/6368 统一入口） | `MFD_MTK_SPMI_PMIC` | `m` | OK | 6.12 把 6363/6368 收进通用 SPMI PMIC MFD（**没有** `MFD_MT6363`/`MFD_MT6368` 这两个符号） |
| MT6363 regulator | `REGULATOR_MT6363` | `m` | OK | 5.10 同名；主 PMIC |
| MT6368 regulator | `REGULATOR_MT6368` | `m` | OK | 5.10 同名；副 PMIC |
| 外部 buck | `REGULATOR_MT6315` / `REGULATOR_RT6160` / `REGULATOR_FAN53870` / `REGULATOR_WL2868C` | `m` | OK | 5.10 与 `xaga.config` |
| charger | `MTK_CHARGER` | `m` | OK | 5.10 同名 |
| charger 类型检测 | `MTK_CHARGER_TYPE_DETECT` | `m` | OK | 5.10 同名 |
| 充电泵 | `MTK_PUMP_EXPRESS_PLUS*` | `m` | OK | `xaga.config`（50/40/20/plus） |
| gauge（xaga 用 bq28z610） | `GAUGE_BQ28Z610` | `m` | OK | `docs/02-dt-port.md`：xaga 板级挂 bq28z610 |
| gauge（MT6375 备选） | `GAUGE_MT6375` | `m` | OK | `xaga.config` |
| 电量保护类 | `MTK_PBM` / `MTK_BATTERY_OC_POWER_THROTTLING` | `m` | OK | 5.10 同名 |
| PMIC 保护 | `MTK_PMIC_PROTECT` | `m` | OK | 5.10 同名 |
| RTC | `RTC_DRV_MT6397` / `RTC_DRV_MT6685` | `m` | OK | 5.10 同名 |

### 4.4 时钟 / 引脚 / 中断 / IOMMU

| 能力 | 符号 | 当前值 | 结论 | 依据 |
|---|---|---|---|---|
| GICv3 | `ARM_GIC_V3` | `y` | OK | GKI 基础 |
| MT6895 主时钟 | `COMMON_CLK_MT6895` | `m` | OK | 5.10 同名（dm `drivers/clk/mediatek/Kconfig:1148`） |
| 各子系统时钟 | `COMMON_CLK_MT6895_{PERI,BUS,MMSYS,IMG,CAM,CCU,ADSP,MFG,MDPSYS,VCODEC}` | `m` | OK | 5.10 同名，主时钟 + 10 个子域全在 |
| 频点跳变 | `COMMON_CLK_MTK_FREQ_HOPPING(_MCUPM/_GPUEB)` | `m`/`y` | OK | 5.10 同名 |
| pinctrl | `PINCTRL_MT6895` | `m` | OK | 5.10 同名（dm `drivers/pinctrl/mediatek/Kconfig:173`） |
| IOMMU | `MTK_IOMMU` | `m` | OK | 5.10 同名；UFS/display/camera 都要 |
| IOMMU 杂项 | `MTK_IOMMU_MISC` | `m` | OK | 5.10 同名（`docs/02-dt-port.md` 的 M4U_PORT_ID 依赖它） |
| SMI（LARB/端口仲裁） | `MTK_SMI` / `DEVICE_MODULES_MTK_SMI` | `m` | OK | 5.10 同名 |
| MBOX / IPI | `MTK_MBOX` / `MTK_IPI` / `MTK_TINYSYS_MBOX` | `m` | OK | SCP/SSPM/MCUPM 通信前提 |
| 电源域 | `DEVICE_MODULES_MTK_SCPSYS(+_PM_DOMAINS)` | `m` | OK | `mt6895.dts` 的 `scpsys` 节点；缺了几乎所有外设都上不了电 |
| 命令队列 | `MTK_CMDQ_MBOX_EXT` | `m` | OK | 5.10 同名 |

### 4.5 CPU（cpufreq / idle / QoS）

| 能力 | 符号 | 当前值 | 结论 | 依据 |
|---|---|---|---|---|
| cpufreq 硬件驱动 | `DEVICE_MODULES_ARM_MEDIATEK_CPUFREQ_HW` | `m` | OK | 6.12 里 `MTK_CPUFREQ` 改名为 `ARM_MEDIATEK_CPUFREQ_HW` 且厂商符号带 `DEVICE_MODULES_` 前缀；注意**内核树同名的 `ARM_MEDIATEK_CPUFREQ_HW` 是 `n`**，真正生效的是 dm 侧这个 |
| cpufreq governor 扩展 | `MTK_CPUFREQ_SUGOV_EXT` | `m` | OK | 5.10 同名（`xiaomi_mt6895.config` 有 `MEDIATEK_CPUFREQ_DEBUG_LITE=m` 一并保留） |
| cpufreq 调试 | `MEDIATEK_CPUFREQ_DEBUG_LITE` | `m` | OK | 5.10:340 |
| CPU QoS | `MTK_CPUQOS_V3` / `MTK_CPUQOS_EXT` | `m` | OK | 5.10:6 `CONFIG_MTK_CPUQOS_V3=m` |
| DCM（时钟门控管理） | `MTK_DCM_MT6895` | `m` | OK | 5.10 同名 |
| **低功耗框架（LPM）** | `MTK_LOW_POWER_MODULE`（+ 8 个 `MTK_LPM_MT*`） | `m` → **关** | **建议关闭（本次已关）** | 6.12 **没有** `MTK_LPM_MT6895`（5.10:266 有），mt6895 只能落通用 v1/v2 路径，深睡首启典型卡死；关掉后 idle 退回 WFI。点亮后再逐项恢复 |
| CPU idle 基础 | `CPU_IDLE=y` + `ARM_ARCH_TIMER=y` | `y` | OK | 关 LPM 后仍有基础 idle |

### 4.6 定时 / 看门狗

| 能力 | 符号 | 当前值 | 结论 | 依据 |
|---|---|---|---|---|
| arch timer | `ARM_ARCH_TIMER` | `y` | OK | GKI 基础 |
| MTK timer（GPT） | `DEVICE_MODULES_MTK_TIMER` | `m` | OK | 6.12 内核树 `drivers/clocksource/Kconfig:478` 有 `MTK_TIMER`（未启用），dm 侧 `DEVICE_MODULES_MTK_TIMER=m` 才是厂商版 |
| MTK cpux timer | `MTK_CPUX_TIMER` | `y` | OK | 5.10 对应项在 GKI 里 |
| 看门狗 | `MEDIATEK_WATCHDOG` / `DEVICE_MODULES_MEDIATEK_WATCHDOG` | `m` / `m` | OK | 5.10:128 `CONFIG_MEDIATEK_WATCHDOG=m`；喂狗依赖它，缺了会被硬件复位 |
| 看门狗核心 | `WATCHDOG` / `WATCHDOG_CORE` | `y` | OK | GKI 基础 |
| 休眠/挂起框架 | `PM_SLEEP` / `SUSPEND` | `y` | OK（保持） | 6.12 无 `MTK_SUSPEND` 符号，平台休眠走 PM_SLEEP + LPM |
| 自动休眠 | `PM_AUTOSLEEP` | `n` | OK（保持关） | GKI 默认关；bring-up 期更不该开 |

### 4.7 调试

| 能力 | 符号 | 当前值 | 结论 | 依据 |
|---|---|---|---|---|
| SysRq | `MAGIC_SYSRQ` | `y` | OK | 必开（`echo w > /proc/sysrq-trigger` 等） |
| debugfs | `DEBUG_FS` | `y` | OK | 5.10 同名 |
| 全符号表 | `KALLSYMS` / `KALLSYMS_ALL` | `y` / `y` | OK | panic 解析 |
| pstore console | `PSTORE_CONSOLE` | `y` | OK | 见 4.2 |
| panic 后行为 | `PANIC_TIMEOUT` | `-1` | OK（保持） | 不自动重启，配合 pstore 抓首启崩溃；调试后期可改 `panic=10` |
| printk 时间戳 | `PRINTK_TIME` | `y` | OK | 时序分析 |
| 调试信息 | `DEBUG_INFO(+_DWARF5)` | `y` | OK | 注意 `DEBUG_INFO_BTF` 已按既有决定关闭（pahole 问题） |

### 4.8 其它开机关键项（补充核对）

| 能力 | 符号 | 当前值 | 结论 | 依据 |
|---|---|---|---|---|
| SoC 信息 | `MTK_SOCINFO` | `m` | OK | 5.10 同名 |
| **eFuse nvmem 提供者** | `MTK_DEVINFO` | `m` | OK | `mt6895.dts:12182` `efuse@11f10000` compatible=`mediatek,devinfo`；`u2_phy_data`/`efuse_segment`（USB2 校准、GPU/CPU 分级）全靠它 |
| AuxADC | `MEDIATEK_MT6577_AUXADC` / `MEDIATEK_SPMI_PMIC_ADC` | `m` | OK | 热敏/充电采样 |
| 热管理 | `MTK_THERMAL` / `MTK_SOC_THERMAL_LVTS` | `y` / `m` | OK | 5.10 同名 |
| DEVAPC | `DEVAPC_MT6895` | `m` | OK | 权限保护，缺了会报非法访问 |
| TEE / GenieZone | `TEE` / `MTK_ENABLE_GENIEZONE` / `MICROTRUST_TEE_SUPPORT` | `m` | OK | 与 LK/TEE 侧对齐后才能起 |
| 按键 | `KEYBOARD_MTK_PMIC` / `KEYBOARD_MTK_KPD` | `m` | OK | 电源键/音量键（进 recovery 要用） |
| reboot mode | `SYSCON_REBOOT_MODE` | `m` | OK | `reboot edl` 等 |
| RTC / 掉电时间 | 见 4.3 | — | OK | — |

---

## 5. 关键发现：配置"在"但驱动"不在"（dead config）与真正的缺口

这一节是审计里最有价值的副产品：**`out/.config` 里有 `=m` 不等于会产出 `.ko`**。
6.12 的厂商树把多处 `obj-$(CONFIG_...)` 行注释掉了，或者整个目录没进 `Kbuild`，实际生效的是 `kernel/` 树内的同名驱动。

### 5.1 eMMC/SD：配置在、驱动缺口（唯一真缺口）

| 环节 | 事实 |
|---|---|
| xaga dts | `mt6895.dts:3364` `mmc1: mmc@11240000 { compatible = "mediatek,common-mmc-v2"; ... }` |
| 谁能匹配 | 只有 `kernel/kernel_device_modules-6.12/drivers/mmc/host/mtk-mmc.c:803`（`mediatek,common-mmc-v2`） |
| 但没被编译 | `kernel/kernel_device_modules-6.12/drivers/mmc/host/Makefile:15`：`#obj-$(CONFIG_DEVICE_MODULES_MMC_MTK_PRO) += mtk-mmc.o`（**被注释**） |
| 内核树 mtk-sd | `kernel/drivers/mmc/host/mtk-sd.c:626` 的 of_match 只到 `mt85xx/mt81xx-mmc`，**不含 `common-mmc-v2`** → `CONFIG_MMC_MTK=m` 编出来也绑不上 xaga 的节点 |
| 影响 | **SD 卡不工作**；UFS 启动不受影响（rootfs 在 UFS） |
| 处理建议 | 恢复 `mtk-mmc.o` 的 obj 行（属驱动/Kconfig 源码，本次不在授权范围内），或确认是否走别的路径 |

### 5.2 其它"配置在但没有产物"的项（按影响排序）

| 配置项 | 值 | 实际情况 | 影响 / 建议 |
|---|---|---|---|
| `DEVICE_MODULES_SCSI_UFS_MEDIATEK` / `SCSI_UFS_MEDIATEK_DBG` | `m` | `dm/drivers/ufs/Makefile:13-14` 两行 `obj-` 均被注释（源码已并入内核树） | 无影响；实际生效的是 `SCSI_UFS_MEDIATEK=m`（内核树）。**别为了让 dm 版生效去改驱动** |
| `DEVICE_MODULES_MMC_MTK` / `_MTK_PRO` / `_CQHCI` | `m` | `dm/drivers/mmc/host/Makefile:14-19` 被注释 | 见 5.1 |
| `DEVICE_MODULES_USB_MTU3` | `m` | dm 的 `drivers/usb/mtu3/` **没有 Makefile**，且 `drivers/usb/` 未进 `Kbuild` | 无影响；实际生效的是内核树 `USB_MTU3=m` |
| `DEVICE_MODULES_USB_XHCI_MTK` | `m` | dm 的 `drivers/misc/mediatek/usb/` 未进 `Kbuild`（`misc/mediatek/Makefile` 无 usb 项） | 已在本次一并显式关闭 |
| `MTK_USB_BOOST` / `MTK_USB_LOGGER` / `MTK_USB_SRAM` / `MTK_USB_OFFLOAD` / `MTK_USB_META` | `m` | 同上（`misc/mediatek/usb/*` 未进 `Kbuild`） | 不影响开机；USB 性能/日志特性缺失，后续接入 vendor_dlkm 时要补 Kbuild 条目 |
| `MTK_USB_TYPEC_MUX`（框架） | `m` | `dm/.../typec/mux/Makefile:7` 只编 `pi3dpx1205a.o`，`mux_switch.c` 未收录 | **typec mux 框架不通**，`typec_mux_switch` 节点无驱动 → 见 §7 卡点 ② |
| `CONFIG_MTK_LPM_MT6895`（`mt6895_overlay.config` 里） | `m` | 6.12 Kconfig **无此符号** | 空转；`defconfig` 时 merge_config 会报 "not in final .config"，属正常 |
| `CONFIG_MI_T1_GPIO` / `CONFIG_XIAOMI_T1_CHIP`（既有 bring-up 段） | `not set` | 6.12 无这两个符号 | 空转（无害）；`CONFIG_MI_T1_CHIP` 是真实符号，另两个不是 |
| `CONFIG_SCSI_UFSHCD_PCI` / `SCSI_UFS_HISI` / `SCSI_UFS_DWC_TC_PLATFORM` | `y` | GKI 通用噪声，xaga 用不到 | 可后续裁剪减小 Image，非必需 |

### 5.3 5.10 有、6.12 无（不能照抄的符号）

| 5.10 | 6.12 情况 | 本次处理 |
|---|---|---|
| `CONFIG_MTK_LPM_MT6895=m`（`xiaomi_mt6895.config:266`） | 符号不存在，LPM 平台支持未覆盖 6895 | 依此把 LPM 整段在 bring-up 期关闭（§4.5） |
| `CONFIG_MTK_SUSPEND` | 6.12 无此符号（休眠统一走 `PM_SLEEP` + LPM） | 无需处理 |
| `CONFIG_RAMOOPS` / `CONFIG_MTK_RAMOOPS` | 6.12 厂商树无此 Kconfig | pstore ram 由 mrdump/平台设备提供（§4.2） |
| `CONFIG_MFD_MT6363` / `MFD_MT6368` | 6.12 合并为 `MFD_MTK_SPMI_PMIC` | 无需新增 |
| `CONFIG_MTK_CPUFREQ` | 6.12 为 `DEVICE_MODULES_ARM_MEDIATEK_CPUFREQ_HW` | 已 OK |
| `CONFIG_TOUCHSCREEN_NVT36672C_HOSTDL_SPI` 等 | 见 `unmapped.txt`（他人已处理） | 不在本文范围 |

### 5.4 建议评估（本次**没有**改配置）

| 符号 | 值 | 建议 |
|---|---|---|
| `TYPEC_UCSI` | `y` | UCSI 是给"支持 DP altmode 的 typec 口"上报能力用的类驱动；xaga 无 DP，若出现 `ucsi` 相关报错可以关掉。当前无驱动实例，先留着 |
| `MTK_GPU_SUPPORT` / `MTK_GPU_MT6895_SUPPORT` / `MTK_MALI_BASE_MODULES` | `m` | 首次 bring-up 可先关以缩短启动路径（省掉 mali 初始化 + gpufreq 一堆依赖）；但会丢 UI，只适合"先看能不能起 init"的极端场景。**建议：保持开**，除非显卡初始化本身挂住 |
| `MTK_APUSYS_SUPPORT` / `MTK_CCU` / `MTK_MMDVFS` / `MTK_QOS_FRAMEWORK` / `MTK_MET` / `MTK_SWPM_MODULE` / `MTK_SLBC` / `MTK_CM_MGR` | `m` | 都是性能/调试件，首启非必需；若出现 probe 卡住或符号依赖问题，优先拿它们开刀（逐个 `is not set` 定位）。**当前不关**：它们不影响点亮路径 |
| `MTK_PMSR` | `m` | 休眠统计，依赖链与 LPM 相关；LPM 关了之后它可能自动失效，无需额外动作 |

---

## 6. 本次追加的配置（`xaga_bringup.config`）

追加位置：文件末尾，独立段落并带 `XAGA-PORT: 配置审计追加段` 抬头；**原有 31 行未动**（`diff` 校验过）。

| 分组 | 数量 | 符号 |
|---|---|---|
| A. DP/eDP/DPTX | 6 | `TYPEC_DP_ALTMODE`、`TYPEC_MUX_DP_SELECTOR`、`TYPEC_MUX_PS5169`、`TYPEC_MUX_PS5170`、`TYPEC_MUX_FUSB304`、`TYPEC_MUX_PTN36241G` |
| B. USB3/XHCI | 10 | `USB_XHCI_HCD`、`USB_XHCI_PCI`、`USB_XHCI_PLATFORM`、`USB_XHCI_SIDEBAND`、`USB_XHCI_MTK`、`DEVICE_MODULES_USB_XHCI_MTK`、`USB_DWC3`、`USB_UAS`、`PHY_MTK_TPHY`、`PHY_MTK_FPGAPHY` |
| C. bring-up 稳健性 | 9 | `MTK_LOW_POWER_MODULE` + `MTK_LPM_MT{6983,6985,6858,6886,6897,6989,6991,6993}` |
| 合计 | **25 个不同符号 / 25 行 `# CONFIG_X is not set`** | — |

校验结果（脚本见 §1 第 4 条）：

- 新增 25 条 `is not set`；连同文件既有内容共 33 条 `is not set` + 1 条 `CONFIG_TOUCHSCREEN_MTK_TOUCH=` ：**无非法规格行、无重复符号**；
- 25 个符号**全部在 6.12 Kconfig 中存在**（逐个 `grep '^config X$'` 验证），且**审计前全部是 `y`/`m`** → 每一条都是真实生效的关闭，没有空转项（明细见 §2.2 / §3.3 / §4.5）。

### 回滚方式

```bash
cd /home/zhaoqing412/pt/xaga6-12/xaga_kernel_6.12
# 只回滚本次追加段：删掉文件里 "# XAGA-PORT: 配置审计追加段" 到文件末尾的全部内容
python3 - <<'PY'
p='kernel/kernel_device_modules-6.12/kernel/configs/xaga_bringup.config'
s=open(p).read()
i=s.index('# ===========================================================================\n# XAGA-PORT: 配置审计追加段')
open(p,'w').write(s[:i])
PY
```

单项恢复（例如点亮后想先开回 USB3 PHY/USB_UAS），只需删掉对应那行 `# CONFIG_X is not set`，不需要动别的。

---

## 7. 首次 bring-up 最可能卡住的 3 个点

### ① 根文件系统：UFS 是模块，且必须在"挂 `/data` 之前"就位

- `SCSI_UFS_MEDIATEK=m`、`PHY_MTK_UFS=m`、`SCSI_UFSHCD=y`：UFS 驱动**不是 builtin**。
- `scripts/modules-first-stage.txt` 已经列了 `ufs-mediatek.ko` / `phy-mtk-ufs.ko` / `cqhci.ko`，方向是对的；
  但要注意两点：**(a)** 这两个 `.ko` 由**内核树**产出（`out/`），`./scripts/build.sh install` 会把内核模块装到
  `out/staging/vendor_dlkm`，第一阶段需要的是 `out/staging/vendor_boot`——打包时要确认它们确实进了第一阶段；
  **(b)** `depmod` 若因跨阶段符号未定义返回非 0（`scripts/pack.sh:283` 就在防这个），会静默少模块。
- 症状预判：卡在 `init: cannot mount /data` 或 first-stage init 循环重启（无 panic，只有 bootloader 日志）。
- 自查顺序：`vendor_boot` ramdisk 里有没有 `ufs-mediatek.ko` → `/lib/modules/modules.load` 是否含它 →
  dmesg 里 `ufs_mtk_probe` 是否执行 / `ufshcd` link startup 结果。

### ② USB2 / OTG 与 typec mux：两个都已确认的隐患

- **DTS 残留 USB3 PHY**：`mt6895.dts:9807-9808` 的 `phys` 里挂着 `<&u3port0 PHY_TYPE_USB3>`，而 MTU3 probe 时会
  对**所有** `phys` 调 `phy_power_on()`（`mtu3_plat.c:1183-1191`），也就是会去初始化一个**板级不存在的 USB3 PHY**
  （可能因校准/efuse 数据不符而报错或超时）。
  → **建议（DT 侧，非本次授权范围）**：在 `xaga` 覆盖层把 `&ssusb { phys = <&u2port0 PHY_TYPE_USB2>; }` 覆盖掉，
  并去掉 `mediatek,usb3-drd` / `usb3-u1gou2-disable`。
- **typec mux 框架没编**：`CONFIG_MTK_USB_TYPEC_MUX=m` 但 `typec/mux/Makefile` 只收录 `pi3dpx1205a.o`，
  `mux_switch.c`（`mediatek,typec_mux_switch`）没有任何 obj 行 → xaga dts 的 `typec_mux_switch` 节点无驱动
  （`xaga-mt6895-common.dtsi:700` 引用了它）→ 角色/通道切换可能失效，表现为"插上没反应 / 只能充电不能 adb"。
- **充电路径也挂在 `ssusb` 上**：`mt6895.dts:14458-14460` 的 `mt6375_charger` 节点写着
  `phys = <&u2port0 PHY_TYPE_USB2>; phy-names = "usb2-phy"; usb = <&ssusb>;`。
  也就是说 **`ssusb` probe 失败会连带影响 MT6375 充电器取 phandle**（表现为充不进电 / BC1.2 识别不出），
  这也是为什么 USB 要在第一轮就验证——它不是"外设"，而是充电链路的依赖。
- 顺带：`USB_MTU3=m`（模块）+ `USB_MTK_OTG=y`（内建）——OTG 逻辑内建而 UDC 是模块，**load 顺序**要保证
  `mtu3.ko` 在 configfs 配置前就绪，否则 adb 起不来（表现在 init 阶段 `adb` 一直 offline）。

### ③ 日志不可见：`console=ttynull` + 串口驱动是模块 + dts 没有 ramoops 节点

- GKI 默认 `CONFIG_CMDLINE="console=ttynull ..."`（`out/.config:566`），`CMDLINE_EXTEND=y` 只是"允许追加"，
  **不代表已经有串口 console**；
- `SERIAL_8250_MT6577=m`（模块），内核启动早期 8250 端口尚未注册 → `console=ttyS0` 拿不到最早的那几屏日志，
  而首启真正有用的信息（UFS/pwrap/regulator/scpsys 时序）恰好都在模块加载之前；
- `PSTORE_RAM=y` 有效的前提是有 ramoops 平台设备，而 **6.12 dts 里没有 ramoops 节点**，MTK 的路线是
  mrdump + LK 参数（`aee/mrdump/mboot_params.c`）——需要确认 LK 侧仍传这些参数，否则 `pstore` 是空目录。
- **建议动作**：bootargs（LK 侧）加 `earlycon=uart8250,mmio32,0x11001000`（`apuart0` 基址，见 `mt6895.dts:1258`）
  + `console=ttyS0,921600n8`；把 `8250_mtk.ko` 固定在第一阶段（`modules-first-stage.txt` 已有）；
  同时确认 mrdump/pstore 参数。

---

## 8. 需要其他人配合的动作（本文件不越权修改）

| # | 归属 | 动作 | 原因 |
|---|---|---|---|
| 1 | DT（`xaga-mt6895.dtsi`） | 覆盖 `&ssusb` 的 `phys` 只保留 `u2port0`，去掉 `mediatek,usb3-drd` | §7 ②：避免初始化不存在的 USB3 PHY |
| 2 | DT（可选） | `&dp_tx` / `&dp_intf` 显式 `status = "disabled"` | 防御性：基座 dts 里这两个节点没有 `status`，将来若误开 DP 驱动会直接 probe |
| 3 | 打包（`scripts/modules-first-stage.txt`） | 删掉 `phy-mtk-tphy.ko` 一行 | 本次已关 `PHY_MTK_TPHY`，该 `.ko` 不再产出（`pack.sh` 不会因缺项报错，但会误导） |
| 4 | 驱动/Kconfig（授权外） | 恢复 `dm/drivers/mmc/host/Makefile` 的 `mtk-mmc.o`（`DEVICE_MODULES_MMC_MTK_PRO`） | §5.1：SD 卡唯一缺口 |
| 5 | 驱动/Kconfig（授权外） | `dm/.../typec/mux/Makefile` 补 `mux_switch.o` | §5.2 / §7 ②：typec mux 框架缺失 |
| 6 | 内核命令行（LK/bootargs） | 加 `earlycon` + `console=ttyS0` | §7 ③ |

---

## 9. 待决事项

1. **04 号文档的重叠**：`docs/README.md` 里 04 原主题是"符号映射 + `unmapped.txt` 决断 + `=y`/`=m` GKI 合规"，
   本文是"硬件不存在项剔除 + 开机必需项核对 + bring-up 策略"。建议合并成一份 04（本文作 §硬件能力核对 章节），
   或把映射/决断部分并到 03 的附录。**请 Lead 裁决编号归属。**
2. **GKI 合规取舍**：关 `USB_XHCI_HCD` 会让内核少一批 xHCI 导出符号。`docs/07-kmi-audit.md` 的 ABI 结论是
   厂商模块所需的 88 个符号在内核侧**全部已导出**、其中不含任何 xHCI 相关符号，且厂商模块代码不引用 xhci 符号
   → **当前不受影响**；
   但若后续要过认证 GKI 的 config 检查，替代方案是保留 `USB_XHCI_HCD=y` 而**在 DTS 里把 `xhci0/xhci1`
   子节点 `status = "disabled"`**，效果等价（也会让 `mtu3` 的 `select` 落空到"编出来但不 probe"）。两条路选一条即可。
3. **`PHY_MTK_TPHY` 是否真无引用**：本文依据是"mt6895 dts 里没有 t-phy 节点"（`grep -n 'tphy' mt6895.dts` 无输出）。
   若后续有人给某个外设（PCIe/USB3）加了 t-phy 节点，需要把它开回来。
