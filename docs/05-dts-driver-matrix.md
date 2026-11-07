# 05 · xaga DTS ↔ 6.12 驱动齐备性矩阵

> 设备：Redmi Note 11T Pro（xaga / MT6895）
> 对象：覆盖层 `xaga.dts` 及其整条 include 链上**所有带 `compatible` 的节点**
> 树：`kernel-6.12/`、`kernel_device_modules-6.12/`、`vendor/mediatek/kernel_modules/`
> 基线：`/home/zhaoqing412/pt/xaga6-12/src/xaga-baseline/`（5.10，只读）
> 配置：`out/.config`（2025-11-07 11:06 生成）

**一句话结论**：覆盖层 49 个带 `compatible` 的唯一节点里，**13 个就绪**、**17 个需移植**、**18 个需接线**（源码已在 6.12、但 Makefile/Kconfig 没接，编不出 `.ko`）、**1 个可清理**。

17 个「需移植」再分两类：
- **15 个 6.12 完全没有源码，必须从 5.10 搬**：指纹节点 ×2（`fpc1022_tee.c` + goodix）、`xiaomi-touch`、`sc8551_i2c9`/`sc8551_i2c7`/`sc8561_master`/`sc8561_slave`（4 节点 / 2 个驱动）、`ktd2687`、L16 双屏 panel ×2、`simtray`、`mediatek,imgsensorN` ×4（另需 6 个 `xaga*a_mipi_raw` 目录整套）。
- **2 个只差驱动 `of_device_id` 里的一行**：`mediatek,xagapro_charger`、`xagapro_PCM`（6.12 驱动只在表里少了这两个串，5.10 有）。

---

## 0. 核查方法与判定口径

### 0.1 怎么算「驱动存在」

对每个 compatible 字符串，在如下三棵树里 grep **字面量**（含引号，`--include=*.c --include=*.h`）：

```
kernel-6.12/drivers
kernel_device_modules-6.12/drivers
vendor/mediatek/kernel_modules
（另加 kernel-6.12/sound、kernel-6.12/arch/arm64、kernel-6.12/fs 等 5 处补扫）
```

命中后**必须落在 `of_device_id` / `i2c_device_id` 表里**才算数；只出现在 `#define`、日志字符串、注释里的，单独标注（NFC 的 `qcom,nq-nci` 就是这种情况：6.12 里它只以 `#define NFC_I2C_DRV_STR "qcom,nq-nci"` 形式存在，见 §2.7 该行）。

### 0.2 怎么算「已接线」

`compatible` 命中 ≠ 能跑。还要看三件事，缺一即为「需接线」：

| 检查项 | 怎么查 |
|---|---|
| Kconfig 符号存在且被 `Kconfig.ext` 挂到树上 | `kernel_device_modules-6.12/Kconfig.ext` 里的 `source "$(KCONFIG_EXT_PREFIX)..."` |
| Makefile 里有该 `.o` 的 `obj-$(CONFIG_...)` 规则 | 对应目录 `Makefile` / `Kbuild` |
| `out/.config` 里符号为 `=m`/`=y`，且确实生成了 `.ko` | `grep out/.config`，`find kernel_device_modules-6.12 -name '*.ko'` |

**这一步是本轮核查最大的发现**：6.12 的 OSS device-modules 树把大量 `obj-*` 规则**注释掉了**，于是出现「源码在 + `out/.config` 里 `=m` + 但永远不会被编译」的假就绪状态。实测目前整棵 dm 树只产出 9 个 `.ko`：

```
kernel_device_modules-6.12/drivers/power/mca/mca_{sysfs,log,event,charge_mievent}.ko
kernel_device_modules-6.12/drivers/regulator/{wl28681c,fan53870,wl2868c,wl28681c2}.ko
kernel_device_modules-6.12/drivers/input/touchscreen/NT36672C/nt36672c.ko
```

### 0.3 本机注意（与任务书不符的一处）

任务书说构建产物在 `out/dtb/xaga.dtbo`、`out/dtb/xiaomi_mt6895_common.dtb`。**实际 `out/dtb/` 不存在**，`find . -name xaga.dtbo` 无结果；`out/scripts/dtc/dtc` 在。所以本报告全部结论基于**源码 + `out/.config`**，未使用 dtbo/dtb 反编译（也未编译，遵守约束）。

---

## 1. 覆盖层 include 链与节点统计

`xaga.dts` 展开后的完整 include 链（脚本按 `#include "..."` 递归解析）：

| # | 文件 | 行数 | 说明 |
|---|---|---|---|
| 1 | `xaga.dts` | 28 | 覆盖层入口（`/plugin/`） |
| 2 | `xaga-mt6895-root.dtsi` | 247 | 5.10 `mt6895.dts` 里的 xaga 专属根节点（fingerprint / ntc8 / xagapro_charger / xagapro_PCM） |
| 3 | `xaga-mt6895-thermal.dtsi` | 704 | 5.10 `mt6895.dts` 的 ntc4..ntc7 |
| 4 | `xaga-mt6895.dtsi` | 636 | 板级差异（USB2-only PHY 覆盖 / 充电泵 / 电量计 / TFA / SVP） |
| 5 | `xaga-mt6895-common.dtsi` | 786 | 5.10 `xiaomi-mt6895-common.dtsi` 原样搬（仅去掉 `/dts-v1/`+`/plugin/` 两行） |
| 6 | `cust_mt6895_nfc_nxp.dtsi` | 133 | NXP NFC（i2c3 `nq-nci` + spi1 `p61`） |
| 7 | `cust_mt6895_fingerprint.dtsi` | 72 | 指纹（spi3 `goodix-fp` + `&fingerprint`） |
| 8 | `xaga_mt6895_camera_v4l2.dtsi` | 736 | 6 摄 + seninf ports + LDO/闪光灯/VCM/EEPROM |
| 9 | `xiaomi-mt6895-xaga-display.dtsi` | 162 | mtk_leds / gate_ic / L16 双 panel |
| 10 | `xaga-mt6895-touch.dtsi` | 112 | Novatek NT36672E @ SPI2 |
| 11 | `cust_xaga.dtsi` | 399 | DrvGen 生成：gpio_init_default、EINT、keypad |

计数：

| 指标 | 数值 |
|---|---|
| 带 `compatible` 的节点（含重复定义的 `thermal-ntc8`） | **50** |
| 去重后的唯一节点路径 | **49** |
| 唯一 `compatible` 字符串 | **39**（含 2 处 `,lcm` 面板、4 个 `mediatek,imgsensorN`） |

重定义：`thermal-ntc8` 在 `xaga-mt6895-root.dtsi:13` 与 `xaga-mt6895.dtsi:426` 各写了一次（两处内容完全一致，见 §4 清理项 C6）。

---

## 2. 主矩阵（49 个节点，按首次开机影响排序）

图例：**就绪** = 源码+接线+config 齐备；**需移植** = 6.12 三棵树无源码（须从 5.10 搬），或源码在但 `of_device_id` 表缺该串；**需接线** = 源码在，但 Kconfig/Makefile 没接、或 of_match 缺条目；**他人负责** = 触摸（另一位同事）；**硬件不需要/遗留** = 见 §4。

### 2.1 显示（首次开机第二关键）

| 节点（label） | compatible | 驱动是否存在（源码:行） | config 符号 | `.config` 值 | 结论 |
|---|---|---|---|---|---|
| `&dsi0/panel1@0` | `l16_42_02_0a_dsc_vdo,lcm` | ❌ 无。5.10 在 `drivers/gpu/drm/panel/panel-l16-42-02-0a-dsc-vdo.c:1511`；6.12 `drivers/gpu/drm/panel/` 下 100+ panel 中**没有 l16 系列** | 5.10 `CONFIG_DRM_PANEL_L16_42_02_0A_DSC_VDO` | 符号在 6.12 不存在 | **需移植** |
| `&dsi0/panel2@0` | `l16_36_02_0b_dsc_vdo,lcm` | ❌ 无。5.10 `panel-l16-36-02-0b-dsc-vdo.c` | 5.10 `CONFIG_DRM_PANEL_L16_36_02_0B_DSC_VDO` | 符号不存在 | **需移植** |
| `&mtk_leds` | `mediatek,disp-leds` | ✅ `kernel_device_modules-6.12/drivers/leds/leds-mtk-disp.c:182` | `CONFIG_LEDS_MTK_DISP` | `=m` | **需接线**：`drivers/leds/Makefile:12` 该行被注释 `#obj-$(CONFIG_LEDS_MTK_DISP) += leds-mtk-disp.o` |
| `&i2c6/gate_ic@11` | `mediatek,MI_I2C_LCD_BIAS` | ✅ `.../drivers/gpu/drm/panel/leds-ktz8866.c:636`（5.10 叫 `leds-ktz8863a.c:634`） | 6.12 无符号（5.10 `CONFIG_DRM_PANEL_LEDS_KTZ8863A`） | 符号不存在 | **需接线**：`panel/Makefile`、`panel/Kconfig` 里查不到 `ktz8866` |

> 显示子系统本体（`mediatek,mt6895-disp`）在 `.../mediatek_v2/mtk_drm_drv.c:13846` 命中，`mediatek,dsi0`/`mediatek,disp_aal0/1` 同族，且 `mediatek_v2/Makefile` 已被移植侧 patch 恢复（`scripts/patches/08-display-restore.sh`）。**但 panel 驱动缺席时 `dsi` 侧没有 panel，等于黑屏。**

### 2.2 存储 / 串口日志

覆盖层**没有** UFS / UART 节点（这两块全在基座 dtb 里），见 §6 抽查：UFS 走 mainline `ufs-mediatek`（`CONFIG_SCSI_UFS_MEDIATEK=m`，`kernel-6.12/drivers/ufs/host/Makefile:11`），**就绪**。

### 2.3 电源 / 充电（xaga 67W + Pro+ 120W 双 SKU 共用本 dts）

| 节点（label） | compatible | 驱动是否存在（源码:行） | config 符号 | `.config` 值 | 结论 |
|---|---|---|---|---|---|
| `/charger`（基座节点，overlay 只填参数） | `mediatek,charger` | ✅ `.../power/supply/mtk_charger.c:9721-9722` | `CONFIG_MTK_CHARGER` | `=m` | **需接线**：`power/supply/Makefile:12,14` 整行被注释 |
| `/xagapro_charger` | `mediatek,xagapro_charger` | ⚠️ 源码在但**表里没有这个字符串**：6.12 `mtk_charger.c:9722` 只有 `mediatek,charger`；5.10 `.../mediatek/mtk_charger.c:4951` 有 | `CONFIG_MTK_CHARGER` | `=m` | **需移植（补 of_match 条目）+ 接线** |
| `&pd_cp_manager`（overlay 补 compatible） | `pd_cp_manager` | ✅ `.../power/supply/pd_single_cp_manager.c:2061,2067` | 6.12 无 Kconfig 符号 | 符号不存在 | **需接线**（补 Kconfig+Makefile+config） |
| `/xagapro_PCM` | `xagapro_PCM` | ⚠️ 源码在但**表里没有**：6.12 `pd_single_cp_manager.c` 只有 `pd_cp_manager`；5.10 `pd_single_cp_manager.c:1145` 有 `xagapro_PCM` | 同上 | 符号不存在 | **需移植（补 of_match 条目）+ 接线** |
| `&i2c9/sc8551_i2c9@66` | `sc8551_i2c9` | ❌ 无。5.10 `.../mediatek/sc8551.c:1262` | 5.10 `CONFIG_XMEXT_SC8551A_CHG_PUMP`（`mediatek/Makefile:30`） | 符号不存在 | **需移植**（或改 dts 用 6.12 已有的 `sc,sc8541-standalone`，见 §3 备注） |
| `&i2c7/sc8551_i2c7@66` | `sc8551_i2c7` | ❌ 无（同上，5.10 同一张表） | 同上 | 符号不存在 | **需移植** |
| `&i2c9/sc8561_master@64` | `sc8561_master` | ❌ 无。5.10 `.../mediatek/sc8561.c:2542` | 5.10 无独立符号（同 `XMEXT_*` 体系） | 符号不存在 | **需移植**（或改用 `sc,sc858x-master`，`sc8585_charger.c:1106`） |
| `&i2c7/sc8561_slave@65` | `sc8561_slave` | ❌ 无。5.10 `sc8561.c` 同表 | 同上 | 符号不存在 | **需移植**（或 `sc,sc858x-slave`，`sc8585_charger.c:1110`） |
| `&i2c9/ln8000@51` | `lionsemi,ln8000` | ✅ `.../power/supply/ln8000_charger.c:1442` | 6.12 无 Kconfig 符号（5.10 `CONFIG_XMEXT_LN8000_CHG_PUMP`） | 符号不存在 | **需接线** |
| `&i2c7/ln8000-secondary@51` | `lionsemi,ln8000-secondary` | ✅ `ln8000_charger.c:1445` | 同上 | 符号不存在 | **需接线** |
| `&i2c7/bq28z610@55` | `bq28z610` | ✅ `.../power/supply/bq28z610.c:5277` | `CONFIG_GAUGE_BQ28Z610` | `=m` | **需接线**：`Makefile:28` 只在 `k6985v1_64_alpha/` 子目录存在时才挂，该目录不存在 → `bq28z610.o` 没有 obj 规则 |

### 2.4 触摸（他人负责）

| 节点 | compatible | 驱动 | config 符号 | `.config` 值 | 结论 |
|---|---|---|---|---|---|
| `&spi2/novatek@0` | `novatek,NVT-ts-spi` | ✅ `.../input/touchscreen/NT36672C/nt36xxx.c:3515` | `CONFIG_TOUCHSCREEN_MTK_TOUCH="NT36672C"` | `="NT36672C"` | **他人负责**（已产出 `nt36672c.ko`，Kconfig 挂载点 `touchscreen/Kconfig` 末尾，工作区已改） |
| `&odm/xiaomi_touch` | `xiaomi-touch` | ❌ 无。5.10 `drivers/input/touchscreen/xiaomi/xiaomi_touch.c:1260`；6.12 `touchscreen/` 下无 `xiaomi/` | 5.10 `CONFIG_TOUCHSCREEN_XIAOMI_TOUCHFEATURE` | 符号不存在 | **需移植**（触摸 features/HAL 通道，非触摸点亮必需） |

### 2.5 相机（6 摄 + 外围）

| 节点 | compatible | 驱动 | config 符号 | `.config` 值 | 结论 |
|---|---|---|---|---|---|
| `seninf_top/seninf_csi_port_0..3`（4 个） | `mediatek,seninf` | ✅ `vendor/.../mtkcam/camsys/isp7_1/cam/mtk_cam-seninf-drv.c:2047`（另 isp7s:2890、isp7sp:3979、isp8:4510、isp8s:4767） | cam 走 vendor 侧 Kbuild | `CONFIG_MTK_CAMERA_ISP_SUPPORT=m` | **需接线**：`camsys/Kbuild:18-22` 整段 `obj-y += isp7_1/…isp8s/` 全被注释 |
| `&i2c9/onsemi,ldo@35` | `onsemi,fan53870` | ✅ `.../regulator/fan53870.c:455` | `CONFIG_REGULATOR_FAN53870` | `=m` | **就绪**（已生成 `fan53870.ko`） |
| `&i2c6/ktd2687@63` | `mediatek,ktd2687` | ❌ 无。5.10 `drivers/misc/mediatek/flashlight/v4l2/ktd2687.c:943`；6.12 该目录只剩 dummy/lm3643/lm3644/ocp81377/sgm37864 | 6.12 无符号 | 符号不存在 | **需移植**（闪光灯，相机预览必需） |
| `&i2c2/camera_eeprom1@51`、`&i2c2/camera_eeprom3@50`、`&i2c4/camera_eeprom2@52`、`&i2c8/camera_eeprom0@51`（4 个） | `mediatek,camera_eeprom` | ✅ `.../cam_cal/src/common/v2/eeprom_driver.c:444`（vendor 侧同表在 `mtkcam/cam_cal/src_v4l2/common/v2/eeprom_driver.c:488`） | `CONFIG_MTK_CAM_CAL` | `=m` | **需接线**：`cam_cal/Makefile:8` `# obj-$(CONFIG_MTK_CAM_CAL) += src/` 被注释 |
| `&i2c2/sensor1@10`、`&i2c2/sensor3@2d`、`&i2c4/sensor2@37`、`&i2c8/sensor0@10`（4 个） | `mediatek,imgsensor0..3` | ⚠️ **字符串对不上**：6.12 只剩 `vendor/.../imgsensor/src-v4l2/adaptor-drv.c:1833` 的单一 `mediatek,imgsensor`；5.10 才有 `imgsensor0..5`（`src-v4l2/adaptor-drv.c:1336-1341`） | `CONFIG_MTK_IMGSENSOR` | `# CONFIG_MTK_IMGSENSOR is not set` | **需移植/改 dts**：兼容串不匹配 + 框架未使能 |
| 同上（6 个 sensor 驱动本体） | — | ❌ **xaga 六摄驱动全缺**。5.10 `drivers/misc/mediatek/imgsensor/src-v4l2/common/xaga{s5khm2,s5k4h7,ov16a1,s5kgw1,gc02m1,ov02b10}_mipi_raw/`；6.12 `mtkcam/imgsensor/src-v4l2/common/` 无任何 `xaga*` | `CONFIG_CUSTOM_KERNEL_IMGSENSOR` | `="xagas5khm2_mipi_raw xagas5k4h7_mipi_raw xagaov16a1_mipi_raw xagas5kgw1_mipi_raw xagagc02m1_mipi_raw xagaov02b10_mipi_raw"`（**6 个都列了，但对应目录不存在 → kbuild 会 filter 掉**） | **需移植**（6 个目录整套搬） |
| `&i2c8/camera_af_main@0c` | `mediatek,dw9800v` | ✅ `.../lens/vcm/v4l2/dw9800v/dw9800v.c:474` | `CONFIG_MTK_V4L2_LENS` | `=m` | **需接线**：`lens/vcm/v4l2/Makefile:15` `#obj-$(CONFIG_MTK_V4L2_LENS) += dw9800v/` 被注释 |

### 2.6 音频

| 节点 | compatible | 驱动 | config 符号 | `.config` 值 | 结论 |
|---|---|---|---|---|---|
| `&i2c6/speaker_amp@34` | `goodix,tfa9874` | ⚠️ 源码在但**两处表都缺这个串**：codec `tfa98xx/src/tfa98xx.c:3884` 只有 `tfa,tfa9874`；机器驱动 `sound/soc/mediatek/common/mtk-sp-spk-amp.c:593` 只有 `mediatek,speaker_amp`。5.10 两处都有 `goodix,tfa9874`（`tfa98xx.c:4574`、`mtk-sp-spk-amp.c:267`） | `CONFIG_SND_SOC_TFA9874` + `CONFIG_SND_SOC_MTK_SMART_PHONE` | `=m` / `=m` | **需补 of_match 条目（2 处）+ 接线**：`soc/mediatek/common/Makefile:29` `#obj-$(CONFIG_SND_SOC_MTK_SMART_PHONE) += mtk-sp-spk-amp.o` 被注释 |
| `&i2c6/speaker_amp@35` | `goodix,tfa9874` | 同上 | 同上 | 同上 | 同上 |

### 2.7 触觉 / 其它板级小件

| 节点 | compatible | 驱动 | config 符号 | `.config` 值 | 结论 |
|---|---|---|---|---|---|
| `&i2c1/aw8697_haptic@5a` | `awinic,awinic_haptic` | ✅ `.../input/misc/aw_haptic/aw_haptic.c:1366` | `CONFIG_INPUT_AW_HAPTIC`（`input/misc/Kconfig:16` source 到 `aw_haptic/Kconfig`） | **未出现** | **需接线**：`Kconfig.ext` 只 source 了 `input/keyboard`(55) 与 `input/touchscreen`(87)，**没 source `input/misc`** → 符号不可达，`=m` 也写不进去 |
| `&odm/vibrator@0` | `mediatek,vibrator` | ❌ 6.12 无；**5.10 也没有**（`grep -rn "mediatek,vibrator"` 在 5.10 全树 0 命中） | 无 | — | **遗留节点**（真震动由 aw8697 提供）→ §4 |
| `&odm/simtray` | `xiaomi,simtray-status` | ❌ 无。5.10 `drivers/misc/simtray.c:68` | 6.12 无符号 | 符号不存在 | **需移植** |
| `/fingerprint`（`xaga-mt6895-root.dtsi:9`） | `mediatek,fpc1022`, `mediatek,goodix-fp` | ❌ 无。5.10 `drivers/input/fingerprint/fpc/fpc1022_tee.c:777`；6.12 无 `drivers/input/fingerprint/` 目录 | 5.10 `CONFIG_MTK_FINGERPRINT_SUPPORT` / `CONFIG_FPC_FINGERPRINT` / `CONFIG_GOODIX_CAP_FINGERPRINT` | 符号全不存在 | **需移植**（3 个 config 一起） |
| `&spi3/fingerprint@0` | `goodix,goodix-fp` | ❌ 无（同上，5.10 `goodix` 走同一指纹框架） | 同上 | 符号不存在 | **需移植** |
| `&i2c3/nxp@28` | `qcom,nq-nci` | ✅ `.../misc/mediatek/nfc/nxp-i2c/i2c_drv.c:523-525`（`.compatible = NFC_I2C_DRV_STR`，宏在 `i2c_drv.h:28` 定义为 `"qcom,nq-nci"`） | `CONFIG_NFC_NXP_I2C` | `=m` | **就绪**（已有 `nxp_i2c.o/.mod` 产物） |
| `&spi1/p61@31` | `nxp,p61` | ✅ `.../misc/mediatek/nfc/p73-spi/p73.c:777` | `CONFIG_NXP_P73_DEVICES` | `=m` | **就绪** |
| `/thermal-ntc4..7`（4 个） | `generic-adc-thermal` | ✅ `kernel-6.12/drivers/thermal/thermal-generic-adc.c:160` | `CONFIG_GENERIC_ADC_THERMAL` | `=m` | **就绪**（io-channels `&mt6368_adc` → `mtk-spmi-pmic-adc.c:1038` 命中，`CONFIG_MEDIATEK_SPMI_PMIC_ADC=m`） |
| `/thermal-ntc8`（`xaga-mt6895-root.dtsi:13` + `xaga-mt6895.dtsi:426` 重复） | `generic-adc-thermal` | ✅ 同上 | 同上 | `=m` | **就绪**（但重复定义 → §4 C6） |
| `/&mtee_svp/MTEE` | `mediatek,mtk_svp_on_mtee_support` | ✅ **按节点名匹配**，非 compatible：`.../trusted_mem/ssmr/memory_ssmr.c:42` `#define SVP_ON_MTEE_DT_UNAME "MTEE"`，`:600` `of_find_node_by_name()` | `CONFIG_MTK_TRUSTED_MEMORY_SUBSYSTEM`（`trusted_mem/Makefile:20` 已接线） | `=m` | **就绪**（compatible 只是装饰，节点名 `MTEE` 才是契约，覆盖层保留原名 ✅） |
| `&mtee_svp/SecureVideoPath` | `mediatek,mtk_sec_video_path_support` | ✅ 同上（`:41` `SVP_FEATURES_DT_UNAME "SecureVideoPath"`，`:611`） | 同上 | `=m` | **就绪**（同上） |
| `/MD1-SIM1-HOT-PLUG-EINT` | `mediatek,md1_sim1_hot_plug_eint-eint` | ✅ **按节点名匹配**：`.../eccci/port/port_rpc.c:253` `{"MD1-SIM1-HOT-PLUG-EINT", 1,}`（5.10 用下划线 `MD1_SIM1_HOT_PLUG_EINT`，`port_rpc.c:191`） | `CONFIG_MTK_ECCCI_DRIVER` | `=m` | **就绪**（节点名 `MD1-SIM1-HOT-PLUG-EINT` 与 6.12 表一致 ✅） |
| `/MD1-SIM2-HOT-PLUG-EINT` | `mediatek,md1_sim2_hot_plug_eint-eint` | ✅ `port_rpc.c:254` | 同上 | `=m` | **就绪** |

### 2.8 汇总

| 结论 | 节点数 | 明细 |
|---|---|---|
| **就绪** | **13** | `thermal-ntc4..8`（5）、`onsemi,fan53870`、`qcom,nq-nci`、`nxp,p61`、`novatek,NVT-ts-spi`（他人负责但已就绪）、`MTEE`、`SecureVideoPath`、`MD1-SIM1/2-EINT`（2） |
| **需移植 · 无源码** | **15** | `panel1@0`、`panel2@0`、`sc8551_i2c9`、`sc8551_i2c7`、`sc8561_master`、`sc8561_slave`、`ktd2687@63`、`xiaomi-touch`、`simtray`、`/fingerprint`、`spi3/fingerprint@0`、`sensor0..3`（4）；另需 6 个 `xaga*a_mipi_raw` 目录 |
| **需移植 · 只差 of_match 一行** | **2** | `mediatek,xagapro_charger`、`xagapro_PCM` |
| **需接线**（源码在，编不出 `.ko`） | **18** | `mtk_leds`、`gate_ic@11`、`pd_cp_manager`、`ln8000@51`、`ln8000-secondary@51`、`bq28z610@55`、`seninf_csi_port_0..3`（4）、`camera_eeprom ×4`、`camera_af_main@0c`（dw9800v）、`speaker_amp@34/@35`（2）、`aw8697_haptic@5a` |
| **遗留/可清理** | **1** | `/odm/vibrator@0`（`mediatek,vibrator`） |
| **合计** | **49** | 13 + 15 + 2 + 18 + 1 |

> 注：`/charger`（`mediatek,charger`）是**基座**节点，覆盖层只填参数、不新增 compatible，因此不计入这 49 个；它在 §2.3 表中仅作为「同一驱动」上下文出现。

---

## 3. 必须移植的驱动（按对首次开机的影响排序）

> 「首次开机」在这里指：能进 kernel、能挂 rootfs、能看到开机 logo、能 adb、能充电。

### P0 — 存储（不解决则根本无法 boot）

| 驱动 | 状态 | 证据 |
|---|---|---|
| UFS（`mediatek,mt8183-ufshci`） | ✅ **就绪，无需移植** | mainline `kernel-6.12/drivers/ufs/host/ufs-mediatek.c:52`，由 `CONFIG_SCSI_UFS_MEDIATEK=m` 使能（`kernel-6.12/drivers/ufs/host/Makefile:11`）+ `CONFIG_SCSI_UFSHCD_PLATFORM=y`。dm 侧 vendor 分支 `drivers/ufs/Makefile:13-14` 两行 `obj-` 均被注释，但内核树驱动已覆盖，**不要为了让 dm 版生效去改驱动**（与 `docs/04-config-audit.md` §UFS 结论一致） |

### P1 — 显示（黑屏 = 无法判断是否 boot 成功）

| # | 驱动 / 动作 | 类型 | 关键证据 |
|---|---|---|---|
| 1 | `panel-l16-42-02-0a-dsc-vdo.c`（主屏 tianma） | 从 5.10 整文件移植 | 5.10 `drivers/gpu/drm/panel/panel-l16-42-02-0a-dsc-vdo.c:1511` |
| 2 | `panel-l16-36-02-0b-dsc-vdo.c`（副屏 csot） | 从 5.10 整文件移植 | 5.10 同名文件 |
| 3 | `leds-mtk-disp.o` 接线 | 取消 `leds/Makefile:12` 注释 | `CONFIG_LEDS_MTK_DISP=m` 已在 config |
| 4 | `leds-ktz8866.o` 接线（`mediatek,MI_I2C_LCD_BIAS` 背光 bias） | 补 Kconfig+Makefile | `panel/leds-ktz8866.c:636`，无接线 |

### P2 — 触摸（他人负责，此处仅记录依赖关系）

| # | 项 | 状态 |
|---|---|---|
| 5 | `nt36xxx.c`（`novatek,NVT-ts-spi`） | 已就绪（`nt36672c.ko`），另需 `xiaomi-touch`（`CONFIG_TOUCHSCREEN_XIAOMI_TOUCHFEATURE`，**缺**）才能上完整的触摸 feature 通道 |
| 6 | `xiaomi_touch.c` | 从 5.10 `drivers/input/touchscreen/xiaomi/xiaomi_touch.c` 移植 + 补 Kconfig |

### P3 — 电源 / 充电（没充电 = 电池耗尽后无法再起）

| # | 驱动 / 动作 | 类型 | 关键证据 |
|---|---|---|---|
| 7 | `CONFIG_MTK_CHARGER` 真正接线（`mtk_charger.c` + `mtk_charger_intf.c` + `mtk_charger_algorithm_class.c`） | 取消 `power/supply/Makefile:12,14` 注释 | 源码在 `.../power/supply/mtk_charger.c:9721` |
| 8 | `mediatek,xagapro_charger` 补 of_match 条目 | 1 行补丁 | 5.10 `.../mediatek/mtk_charger.c:4951` |
| 9 | `pd_cp_manager` + `xagapro_PCM`（快充泵调度） | 补 Kconfig/Makefile + 1 行 of_match | `pd_single_cp_manager.c:2061` / 5.10 `:1145` |
| 10 | `ln8000`（`lionsemi,ln8000` / `-secondary`） | 补 Kconfig+Makefile | `ln8000_charger.c:1442,1445` |
| 11 | `sc8551_i2c9` / `sc8551_i2c7` / `sc8561_master` / `sc8561_slave` | 从 5.10 `drivers/power/supply/mediatek/{sc8551,sc8561}.c` 移植 | 5.10 `sc8551.c:1262`、`sc8561.c:2542` |
| 12 | `bq28z610` 电量计 | 接线（`Makefile:28` 的 wildcard 陷阱） | `bq28z610.c:5277`，`CONFIG_GAUGE_BQ28Z610=m` |
| 13 | `/charger` + `&xagapro_charger` + `&lk_charger` 参数覆盖 | 依赖 7/8 | `xaga-mt6895.dtsi:227-355`（`&charger`:227 / `&xagapro_charger`:281 / `&lk_charger`:336） |

> **备注（可选简化路径）**：第 11 项若不想搬 5.10 驱动，6.12 已有 `sc8541_charger.c`（`sc,sc8541-standalone/master/slave`，:1909-1917）和 `sc8585_charger.c`（`sc,sc858x-standalone/master/slave`，:1102-1110），但**这两个文件在 6.12 也没有 Kconfig 符号和 obj 规则**，且芯片型号（SC8551/SC8561 vs SC8541/SC8585）是否寄存器兼容必须核实，**不建议在 bring-up 阶段走这条路**。

### P4 — 串口日志

| # | 项 | 状态 |
|---|---|---|
| 14 | UART console（`bootargs_ext` 里 `console=tty0`） | 基座侧 `mediatek,mt6895-uart`/8250 系列；`Kconfig.ext:63` source 了 `tty/serial/8250`。**覆盖层不涉及**，本轮未列为缺口 |

### P5 — 其它（能开机后再补）

| # | 驱动 | 影响 |
|---|---|---|
| 15 | 相机整栈：6 个 `xaga*a_mipi_raw` 目录 + `cam_cal/Makefile:8` 接线 + `lens/vcm/v4l2/Makefile:15` 接线 + `camsys/Kbuild:18-22` 接线 + `imgsensor` 兼容串统一 + `CONFIG_MTK_IMGSENSOR` 使能 | 相机全废（当前完全不可用） |
| 16 | `ktd2687.c`（闪光灯） | 闪光灯/手电 |
| 17 | TFA9874 双处 of_match 补 `goodix,tfa9874` + `mtk-sp-spk-amp.o` 接线 | 扬声器无声 |
| 18 | `aw8697` 触觉（`Kconfig.ext` 补 `input/misc` source） | 震动 |
| 19 | `simtray.c` | SIM 卡托盘状态上报 |
| 20 | 指纹 3 件套（`fpc1022_tee.c` + goodix + 3 个 config） | 指纹 |

---

## 4. 清理项（dts 里有、但硬件没有 或 6.12 无驱动）

### C1 `/soc/odm/vibrator@0` — `mediatek,vibrator`（`xaga-mt6895-common.dtsi:23`）

- 6.12 三棵树无驱动；**5.10 也 0 命中**（`grep -rn "mediatek,vibrator" --include=*.c --include=*.h drivers` 无结果），是 5.10 就带着的死节点。
- xaga 的马达是 AW8697（`&i2c1/aw8697_haptic@5a`，`xaga-mt6895-common.dtsi:530`），震动实际走它。
- **建议：删除该节点**（或保留但加注释说明是历史残留）。风险为零。

### C2 `&usb_dp_selector`（`xaga-mt6895-common.dtsi:712` → 基座 `usb_dp_selector@10005600`，`xiaomi_mt6895_common.dts:9982-9985`）

- 驱动**存在**：`.../drivers/misc/mediatek/typec/mux/usb_dp_selector.c:378`（5.10 同名驱动在 `:117`），但它受 `CONFIG_TYPEC_MUX_DP_SELECTOR` 控制，而该项在 xaga 已显式 `is not set`（`kernel/configs/xaga_bringup.config` A2 段）→ **不会 probe**，功能上零影响。
- xaga **无 DP 输出**，这个「USB/DP 信号选择器」在本板是纯粹的多机型共享残留。
- 该节点在**基座**里带 compatible（`xiaomi_mt6895_common.dts:9983`），覆盖层只改了 `status`，所以它不在 §2 的 49 个节点里。
- **建议：去掉覆盖层里 `&usb_dp_selector { status = "okay"; }` 这三行**（`xaga-mt6895-common.dtsi:712-714`）。硬件不存在、驱动也不编，留着只会误导后来者。

### C3 `&mtkfb`（`xiaomi-mt6895-xaga-display.dtsi:84-97`）

- compatible `mediatek,mtkfb`：**6.12 无此驱动**（`grep -rn "\"mediatek,mtkfb\""` 三棵树 0 命中），6.12 显示只有 DRM（`mediatek,mt6895-disp`）。
- 该段塞的 7 组 pinctrl 在 `&dispsys_config`（同文件 98-111 行）**已原样重复一遍**，且 `dispsys_config` 才有驱动。
- **建议：删掉整个 `&mtkfb { … }` 段**（pinctrl 不会丢）。属于 5.10 兼容层残留。

### C4 DP / USB3 / XHCI 相关（硬件不存在）

- 覆盖层本身**没有** DP/XHCI 节点（已核实：`grep -rn "dptx\|dp_tx\|dp_sel"` 覆盖层 0 命中，只有 C2 的 usb_dp_selector）。
- 基座 `xiaomi_mt6895_common.dts` 里有 `usb_host: xhci0@11200000`（:9836，**`status = "okay"`**）、`usb_host1: xhci1@11210000`（:9876）、`dp_tx: dp-tx@14800000`（:6831）、`dp_intf: disp_dp_intf0@1441d000`（:6799）。
- 它们**不需要清理**：`CONFIG_USB_XHCI_HCD is not set`、`CONFIG_PHY_MTK_DP is not set`、`DRM_MEDIATEK_DP is not set`（见 `xaga_bringup.config` A/B 段），驱动缺席时 `mtu3_host.c:ssusb_host_register()` 在 `xhci_pdrv == NULL` 时直接返回，gadget/OTG 不受影响。
- **USB3 侧已经在覆盖层处理好了**（commit `3c348bff8`）：`xaga-mt6895.dtsi:28-34` 把 `&ssusb` 的 `phys` 收成 `<&u2port0 PHY_TYPE_USB2>` 并把 `&u3port0` 置 `status = "disabled"` —— 避免 MTU3 probe 时对不存在的 USB3 PHY 调 `phy_power_on()`。这一项**无需再动**。
- **建议：DP/XHCI 侧不新增、不修改**；若后续想让 dmesg 干净，可在 `mt6895-disable-unused.dtsi` 里显式 `&usb_host { status = "disabled"; }`、`&dp_tx { status = "disabled"; }`（属基座侧改动，非本次覆盖层范围）。

### C5 风扇（硬件不存在）

- 覆盖层**无任何 fan 节点**（`grep -rn "fan"` 唯一命中是 `xaga_mt6895_camera_v4l2.dtsi:309` `onsemi,fan53870` —— 那是**相机 LDO**，不是风扇）。
- 6.12 里 `power/supply/xm_pwm_fan.c`（prague 机型用）、`CONFIG_TARGET_PRODUCT_PRAGUE` **均不参与 xaga**。
- **结论：无需清理，保持现状**。

### C6 `thermal-ntc8` 重复定义

- `xaga-mt6895-root.dtsi:13` 与 `xaga-mt6895.dtsi:426` 各定义一次完整的 173 行温度表（**内容逐行一致**，见 §5.3 比对）。
- 合并不会报错（后者覆盖前者），但 340 行冗余 + 日后改一处漏一处。
- **建议：删掉 `xaga-mt6895.dtsi:425-597` 那个 `&tboard_thermistor8` 覆盖块**（保留 `:599-605` 的 `&thermal_zones/backlight_therm` 引用）。

### C7 `xagapro_*` 双 SKU 节点（**不是**清理项，是待确认项）

- `xaga-mt6895-root.dtsi:187` 的 `xagapro_charger` 与 `xaga-mt6895.dtsi:385` 的 `xagapro_PCM` 带 `xagapro_product` 属性（`xaga-mt6895.dtsi:302`），而 `&charger` 带 `xaga_product`（`xaga-mt6895.dtsi:247`）。
- 5.10 同一份 dts 就是这样（不是移植引入的），说明 xaga 与 xaga Pro+ 共用本 dts、由驱动按 product 标志选算法。
- **建议：保留**，但在驱动移植时把 `xaga_product` / `xagapro_product` 的选择逻辑一起搬（`mtk_charger.c` 的 algorithm 选择），否则会出现「Pro+ 机型走 67W 表」这类隐性 bug。

---

## 5. compatible 与 5.10 的逐文件 diff（是否迁移引入笔误）

**结论：没有发现任何 compatible 拼写笔误或漏抄。** 覆盖层的 8 个「同名文件」与 5.10 对应文件**逐字节相同**（含全部 compatible 行）；3 个新文件（`xaga.dts`、`xaga-mt6895-root.dtsi`、`xaga-mt6895-thermal.dtsi`）是新从 5.10 的 `mt6895.dts` 里摘出来的，摘出来的节点块**与原文逐行一致**。

### 5.1 同名文件：compatible 列表 diff（无差异）

```
diff <(grep -o 'compatible = ".*"' 5.10/$f) <(grep -o 'compatible = ".*"' 6.12/$f)
```

| 5.10 文件 | 6.12 文件 | compatible 列表 | 整文件 diff 行数 |
|---|---|---|---|
| `xaga-mt6895.dtsi` | `xaga-mt6895.dtsi` | **完全一致**（13 处） | 12 行，**仅为 `#include` 路径去掉 `mediatek/` 前缀**（9,10,623,624 行） |
| `xiaomi-mt6895-common.dtsi` | `xaga-mt6895-common.dtsi` | **完全一致**（6 处，其中 `richtek,rt5512` 两边都在同一注释块里） | 3 行，**仅删掉 `/dts-v1/;` 与 `/plugin/;`**（7,8 行）——因为现在是被 `xaga.dts` include，不能再自带 header |
| `xaga-mt6895-touch.dtsi` | 同 | 完全一致（1 处） | **0** |
| `xiaomi-mt6895-xaga-display.dtsi` | 同 | 完全一致（4 处） | **0** |
| `xaga_mt6895_camera_v4l2.dtsi` | 同 | 完全一致（15 处） | **0** |
| `cust/xaga.dtsi` | `cust_xaga.dtsi` | 完全一致（2 处） | **0** |
| `cust_mt6895_fingerprint.dtsi` | 同 | 完全一致（1 处） | **0** |
| `cust_mt6895_nfc_nxp.dtsi` | 同 | 完全一致（2 处） | **0** |

### 5.2 新文件 `xaga.dts`：结构重排，无 compatible

5.10 `xaga.dts` 只有 11 行（`#include "mediatek/xaga-mt6895.dtsi"` + `&memory_ssmr_features` + `#include "cust/xaga.dtsi"`）；6.12 改成 28 行的显式 include 链，**不含任何 compatible，无笔误风险**。

### 5.3 新文件 root/thermal：与 5.10 `mt6895.dts` 源块逐行比对

用大括号配对从 5.10 `mt6895.dts` 截出节点块，与 6.12 新文件里的块做「去缩进逐行比对」：

| 5.10 `mt6895.dts` | 6.12 位置 | 行数 | 结果 |
|---|---|---|---|
| `:789` fingerprint | `xaga-mt6895-root.dtsi:9` | 3 | **IDENTICAL**（`mediatek,fpc1022` + `mediatek,goodix-fp`） |
| `:9765` xagapro_charger | `xaga-mt6895-root.dtsi:187` | 50 | **IDENTICAL**（含 200+ 充电参数） |
| `:11328` thermal-ntc4 | `xaga-mt6895-thermal.dtsi:9` | 173 | **IDENTICAL**（含 `(ADC_PURES_OPEN_MASK \| AUXADC_VIN1)` 这种易错表达式） |
| `:11502` thermal-ntc5 | `:183` | 173 | **IDENTICAL** |
| `:11676` thermal-ntc6 | `:357` | 173 | **IDENTICAL** |
| `:11850` thermal-ntc7 | `:531` | 173 | **IDENTICAL** |
| `:12024` thermal-ntc8 | `xaga-mt6895-root.dtsi:13` | 173 | **IDENTICAL** |

> 顺带核实到一处**基座 5.10 就有的拼写问题**（不是本次迁移引入，仅记录）：基座 `mtee_svp` 的 compatible 是 `"medaitek,svp"`（`mediatek` 拼成 `medaitek`）—— 5.10 `mt6895.dts:14902` 与 6.12 `xiaomi_mt6895_common.dts:14302` 完全一样。因为 SVP 是按**节点名** `MTEE`/`SecureVideoPath` 查找的（§2.7），这个笔误不影响功能，**不必改**。

---

## 6. 基座 dtb 关键节点抽查（`xiaomi_mt6895_common.dtb`）

覆盖层不含存储/显示控制器/PMIC 本体，这些全在基座。抽查 12 个 boot 关键 compatible：

| compatible | 6.12 驱动 | 结论 |
|---|---|---|
| `mediatek,mt8183-ufshci` | `kernel-6.12/drivers/ufs/host/ufs-mediatek.c:52` | ✅ 就绪（`CONFIG_SCSI_UFS_MEDIATEK=m`） |
| `mediatek,mt6895-disp` | `.../mediatek_v2/mtk_drm_drv.c:13846` | ✅ 源码就绪（Makefile 由 `patches/08` 恢复） |
| `mediatek,mt6895-pinctrl` | `.../pinctrl/mediatek/pinctrl-mt6895.c:1496` | ✅ 就绪 |
| `mediatek,mt6895-spmi` | `.../spmi/spmi-mtk-pmif-core.c:3013` | ✅ 就绪 |
| `mediatek,mt6375` | `.../mfd/mt6375.c:488` | ✅ 就绪 |
| `richtek,rt5133` | `.../regulator/rt5133-regulator.c:659` | ✅ 就绪 |
| `mediatek,kp`（按键） | `.../input/keyboard/mtk-kpd.c:334` | ✅ 就绪 |
| `mediatek,mtu3`（USB2/OTG） | `kernel-6.12/drivers/usb/mtu3/mtu3_plat.c:617` | ✅ 就绪 |
| `mediatek,xsphy`（USB2 PHY） | `kernel-6.12/drivers/phy/mediatek/phy-mtk-xsphy.c:426` | ✅ 就绪 |
| `mediatek,mt6895-sound` / `mediatek,mt6895-mt6368-sound` | `.../sound/soc/mediatek/mt6895/mt6895-afe-pcm.c:7189` / `mt6895-mt6368.c:1507` | ✅ 源码就绪 |
| `mediatek,seninf-core` | `vendor/.../camsys/isp7_1/cam/mtk_cam-seninf-drv.c:586` 对应表 | ⚠️ 源码在，`camsys/Kbuild:18` 注释 |
| `mediatek,mtkfb` | **无**（6.12 只有 DRM） | ⚠️ 遗留 → §4 C3 |

---

## 7. 系统性问题：`obj-*` 未接线清单（本轮最大风险）

6.12 的 OSS device-modules 树里，下面这些 `obj-*` 规则被**注释掉**，导致 `.config` 显示 `=m` 但永远不会编出 `.ko`。这是「看着配好了、实际什么都没编」的假就绪，建议单独立项修（按开机影响排序）。`docs/04-config-audit.md` 从配置侧独立发现过同一现象（该文 §「没被编译」小节），此处从 dts 节点侧给出受影响的完整清单：

| 文件:行 | 被注释的规则 | 影响 |
|---|---|---|
| `drivers/power/supply/Makefile:12` | `#obj-$(CONFIG_MTK_CHARGER) += mtk_charger_framework.o …` | 充电框架全废 |
| `drivers/power/supply/Makefile:14` | `#mtk_charger_framework-objs := mtk_charger.o …` | 同上（缺 objs 定义则链接也失败） |
| `drivers/gpu/drm/panel/Makefile`（全文件仅 6 条 obj-） | 无 `leds-ktz8866.o` 规则 | 屏幕 bias 背光 IC 不工作 |
| `drivers/leds/Makefile:12` | `#obj-$(CONFIG_LEDS_MTK_DISP) += leds-mtk-disp.o` | 背光/LED 子系统 |
| `drivers/misc/mediatek/lens/vcm/v4l2/Makefile:15` | `#obj-$(CONFIG_MTK_V4L2_LENS) += dw9800v/` | 主摄 AF |
| `drivers/misc/mediatek/cam_cal/Makefile:8` | `# obj-$(CONFIG_MTK_CAM_CAL) += src/` | 相机 EEPROM/标定（4 个节点） |
| `sound/soc/mediatek/common/Makefile:29` | `#obj-$(CONFIG_SND_SOC_MTK_SMART_PHONE) += mtk-sp-spk-amp.o` | 智能功放（扬声器） |
| `vendor/mediatek/kernel_modules/mtkcam/camsys/Kbuild:18-22` | `#obj-y += isp7_1/ … isp8s/` | seninf/全相机通路 |
| `Kconfig.ext:55,87` | 只 source 了 `input/keyboard` 与 `input/touchscreen`，**缺 `input/misc`** | `CONFIG_INPUT_AW_HAPTIC` 不可达 |
| `drivers/power/supply/Makefile:28` | `obj-$(CONFIG_GAUGE_BQ28Z610) += k6985v1_64_alpha/`（`wildcard` 目录不存在） | 电量计 |
| `drivers/power/supply/Makefile` | 无任何 `ln8000_charger.o` / `pd_single_cp_manager.o` / `sc8541` / `sc8585` 规则 | 全部充电泵 |

---

## 8. 证据索引（可复现）

```bash
MT6=kernel_device_modules-6.12/arch/arm64/boot/dts/mediatek
MT5=/home/zhaoqing412/pt/xaga6-12/src/xaga-baseline/arch/arm64/boot/dts/vendor/mediatek

# 1) 覆盖层全部带 compatible 的节点（含路径/文件/行号）
#    递归解析 #include，按 {} 配对建树，label→路径 用基座 dts 的 746 个 label 反查
#    → 50 条记录 / 49 个唯一路径 / 39 个唯一 compatible

# 2) 驱动存在性（三棵树 + 5 处补扫）
grep -rn --include=*.c --include=*.h -F '"<compatible>"' \
     kernel-6.12/drivers kernel_device_modules-6.12/drivers \
     vendor/mediatek/kernel_modules

# 3) 接线判定
grep -rn "obj-\$(CONFIG_<SYM>)" <dir>/Makefile
grep -n "KCONFIG_EXT_PREFIX" kernel_device_modules-6.12/Kconfig.ext
grep -E "^CONFIG_<SYM>=|^# CONFIG_<SYM> is not set" out/.config
find kernel_device_modules-6.12 -name '*.ko'          # 实际产物（当前 9 个）

# 4) 与 5.10 的 compatible diff
diff <(grep -o 'compatible = ".*"' $MT5/<f>) <(grep -o 'compatible = ".*"' $MT6/<f>)
diff $MT5/<f> $MT6/<f> | head -20                     # 整文件 diff（确认只改了 include 路径）

# 5) 新文件与 5.10 mt6895.dts 源块比对（大括号配对截块 + 去缩进逐行比对）
#    5.10 mt6895.dts: 789 / 9765 / 11328 / 11502 / 11676 / 11850 / 12024
```

**未做的事**（遵守约束）：未修改任何源码/配置/dts，未编译，未跑 `scripts/build.sh`，未动 `out/`。
