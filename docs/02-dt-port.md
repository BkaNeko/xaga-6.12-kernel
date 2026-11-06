# xaga 设备树移植记录（5.10 → 6.12）

## 1. 结论

xaga 的设备树已完整迁移到 6.12 树，采用与 prague 相同的 **基座 dtb + 覆盖层 dtbo** 模型：

| 产物 | 来源 | 说明 |
|---|---|---|
| `xiaomi_mt6895_common.dtb` | 6.12 树自带 | 基座：MTK `mt6895.dts` + 小米公共差异（22 行） |
| `xaga.dtbo` | **本次移植新增** | xaga 板级覆盖层（`/plugin/`） |

验证结果：基座 746 个符号、覆盖层 70 个引用，**未解析 0 个**；`fdtoverlay` 实际叠加成功。

## 2. 新增文件（`kernel_device_modules-6.12/arch/arm64/boot/dts/mediatek/`）

| 文件 | 行数 | 来源 / 作用 |
|---|---|---|
| `xaga.dts` | 29 | 覆盖层入口（`/dts-v1/; /plugin/;`），带 SVP 内存区间 |
| `xaga-mt6895.dtsi` | 624 | 板级差异：USB 眼图、simtray、充电泵 I2C（sc8551/sc8561/ln8000）、电量计 bq28z610、`charger`/`xagapro_charger`/`lk_charger`/`pd_cp_manager`、MTEE-SVP、ADC 热敏通道、TFA9874 功放、accdet、触觉 |
| `xaga-mt6895-common.dtsi` | 786 | 5.10 的 `xiaomi-mt6895-common.dtsi`：音频 pinctrl/`afe`/`sound`、GPS、connfem、`xiaomi_touch`、vibrator、TFA 功放节点、aw8697 触觉 |
| `xaga-mt6895-root.dtsi` | 247 | 5.10 里定义在**基础 dts**、6.12 基座缺失的根节点：`fingerprint`、`tboard_thermistor8`、`xagapro_charger`、`xagapro_PCM` |
| `xaga-mt6895-thermal.dtsi` | 704 | 6.12 基座只保留 `tboard_thermistor1..3`，补回 `4..7`（ADC 热敏电阻） |
| `xaga-mt6895-touch.dtsi` | 112 | 触摸：Novatek **NT36672E over SPI2**（IRQ GPIO135，双 config：tianma/csot 面板） |
| `xiaomi-mt6895-xaga-display.dtsi` | 162 | 显示：`mtk_leds` 背光、gate_ic(KTZ8863A)、LCM 复位/供电 pinctrl、`dsi0` 双面板（L16_42_02_0A / L16_36_02_0B，DSC VDO）、AAL DRE30 |
| `xaga_mt6895_camera_v4l2.dtsi` | 736 | 相机：seninf、6 摄（s5khm2/s5k4h7/ov16a1/s5kgw1/gc02m1/ov02b10）、eeprom、马达、闪光灯（ktd2687）、fan53870 AF 电源 |
| `cust_xaga.dtsi` | — | MTK DrvGen 生成件（ADC/I2C/CLK_BUF 等） |
| `cust_mt6895_nfc_nxp.dtsi`、`cust_mt6895_fingerprint.dtsi` | — | 5.10 依赖，6.12 缺，随 xaga 一并补齐 |

另：`Makefile` 追加了 `xiaomi_mt6895_common.dtb` / `xaga.dtbo` 拓扑条目（6.12 的 vendor dts 未接入 kbuild，实际构建见下）。

## 3. 移植中处理的 4 类关键问题

1. **基座选择**：6.12 的 `xiaomi_mt6895_common.dts` 与 `mt6895.dts` 仅差 22 行，5.10 里那 788 行 `xiaomi-mt6895-common.dtsi` 内容在 6.12 已并入基座之外的独立文件 → 必须由覆盖层补上（`xaga-mt6895-common.dtsi`）。
2. **覆盖层化**：5.10 的 dtsi 里带 `/dts-v1/; /plugin/;`，作为被包含文件必须删掉，否则语法错误。
3. **缺失节点补回**：`fingerprint`/`tboard_thermistor4..8`/`xagapro_charger`/`xagapro_PCM` 在 5.10 定义在**基础 dts**，6.12 基座没有 → 用 `&{/} { ... }` 在覆盖层重新定义（按花括号精确抽取，未改属性）。
4. **include 顺序**：`dt-bindings/memory/mtk-memory-port.h` 存在两份（kernel 侧 6 个 define、vendor 侧 12 个），必须 **vendor include 优先**，否则 `MTK_M4U_PORT_ID` 未定义导致 dts 语法错误（这是 MTK `LINUXINCLUDE := $(DEVCIE_MODULES_INCLUDE) $(LINUXINCLUDE)` 的原因）。

## 4. 构建与校验

```bash
./scripts/build.sh defconfig     # 内核配置（略，见 README）
./scripts/dtb.sh all             # 基座 dtb + xaga.dtbo
./scripts/check-dtb.sh           # 符号/fixup 校验 + fdtoverlay 试叠加
```

产物：`out/dtb/xiaomi_mt6895_common.dtb`（336 KB）、`out/dtb/xaga.dtbo`（78 KB）。

## 5. 设备树层面的遗留（驱动缺口，非 dts 问题）

这些节点已就位，但 6.12 树里**没有对应驱动**，需要单独移植（下一步工作）：

| 节点 | 缺的东西 | 5.10 参考 |
|---|---|---|
| `novatek@0`（SPI2） | Novatek **SPI** 触摸驱动（6.12 只有 `NT36672C_I2C`） | `drivers/input/touchscreen/` 内 5.10 对应驱动 |
| `panel1@0` / `panel2@0` | L16_42_02_0A / L16_36_02_0B 面板驱动 | 5.10 `drivers/gpu/drm/mediatek/` |
| `sc8551_*` / `sc8561_*` / `ln8000*` | 充电泵与 6.12 charger 框架对接 | 5.10 `drivers/power/supply/`、`drivers/misc/` |
| `gate_ic`（KTZ8863A） | 6.12 只有 `leds-ktz8866.c`，需确认兼容 | 5.10 gate_ic 驱动 |
| `aw8697_haptic` | 6.12 有 `aw_haptic`（支持 `awinic,awinic_haptic`），需核对 `aw8697_*` 属性名 | 5.10 驱动属性表 |
| `xagapro_charger` / `xagapro_PCM` | 小米自定义充电泵管理驱动 | 5.10 §charger |
