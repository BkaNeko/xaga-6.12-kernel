# 打包体系（GKI 两层模块 + 四个可刷镜像）

> 入口：`./scripts/pack-all.sh`（一条命令出 boot / vendor_boot / vendor_dlkm / dtbo）
> 相关：`scripts/layer-modules.py`（两层分拣 + 符号闭包）、`scripts/gen-modules-load.py`
> （生成 modules.load/dep/alias）、`scripts/vrt-check.py`（vendor_boot v4 布局与 vrt 自检/修正）、
> `scripts/pack-vendor-boot.sh`（原厂骨架重打 vendor_boot）、`scripts/mkdtimg.py`（dtbo）。
> 分区与踩坑背景见 `docs/09-flashing.md`、`docs/11-bringup-log.md`。

## 1. 产物与分区对照（最近一次实跑）

| 镜像 | 内容 | 大小 | 分区上限 | 用量 |
|---|---|---|---|---|
| `boot.img` | GKI 内核 `Image` → **gzip -9 -n**（13,538,155 B）+ 原厂 GKI 第一阶段 ramdisk（1,380,091 B） | 14,925,824 B | 64 MiB | 22.2% |
| `vendor_boot.img` | 原厂 ramdisk 骨架（cpio 58,153,984 B）+ 第一阶段模块 62 个 → **LZ4 legacy** 30,523,454 B；dtb 段 = `dt_table(xiaomi_mt6895_common.dtb)` 336,659 B | 30,875,648 B | 64 MiB | 46.0% |
| `vendor_dlkm.img` | 第二阶段模块 161 个 + `modules.load/.dep/.alias/.softdep`，**EROFS lz4hc,9** | 10,108,928 B | 19,435,520 B（18.5 MiB，super 内） | 52.0% |
| `dtbo.img` | `xaga.dtbo`（86,455 B）包成 dt_table v0 | 86,519 B | 32 MiB | 0.3% |

模块池 315 个（`out/vb-modules`，已 strip）→ 第一阶段 **62** / 第二阶段 **161** / 不发布 **92**
（黑名单 24 / 测试 12 / 符号不闭合 57）。明细见 `out/images/layers/{stage1,stage2}.names`、
`excluded.txt`、`report.txt`。

## 2. 两层模块模型

GKI 规范把厂商模块拆两层，本仓照做：

```
boot.img ────────► GKI 内核（+ GKI 第一阶段 ramdisk：/init、first_stage init）
vendor_boot.img ─► vendor ramdisk：第一阶段模块（挂 /data、起 adb 必需）+ dtb 段
vendor_dlkm.img ─► 第二阶段模块（系统起来后由 init 加载）
```

- **第一阶段白名单** `scripts/modules-stage1.txt`：存储（ufs-mediatek-mod / phy-mtk-ufs /
  cqhci / blocktag / rpmb）、clk（clk-common + clk-mt6895 全域 + fmeter + hwccf）、
  pinctrl-mt6895 + pinctrl-mtk-v2、spmi-mtk-pmif + mtk-pmic-wrap + mtk-pmic-keys、
  i2c-mt65xx / spi-mt65xx、8250_mtk、mtk-uart-apdma、dramc / dvfsrc / emi / emibus-icc /
  icc-core / iommu / smi、tinysys-ipi + mbox + rpmsg、aee_aed/aee_rs、mtk_wdt / mtk-socinfo、
  mtu3 + phy-mtk-tphy/xsphy/generic + usbserial/usbnet/mii、tcpc_*/tcpci/charger_class/
  mtk_charger_algorithm_class/pd_dbg/ufcs、mt6315 / rt6160-regulator。
- **第二阶段** = 池 − 第一阶段 − 黑名单（`scripts/modules-deny.txt`：调试追踪 / 其它平台 /
  自检）− 测试模块，再求符号闭包；闭包可用「内核 + **第一阶段导出符号** + 第二阶段自身」
  （第一阶段先加载）。
- **护栏**（`scripts/layer-modules.py --verify`，`pack-all.sh` 打包前必跑）：
  1. 第一阶段白名单里符号不闭合的模块会被剔除并告警（`STRICT_STAGE1=1` 升级为失败）；
  2. 任何 **shipped** 模块只要有未满足符号 → 退出码 1，`pack-all.sh` **中止打包**
     （Android init 对任意一次 insmod 失败都是致命的 → `Attempted to kill init`）。
  当前状态：第一阶段 62/62 闭合，第二阶段 161/161 闭合。

`modules.load` 不是字母序：`gen-modules-load.py` 从 `.ko` 的导出/未定义符号建依赖图，拓扑排序
（依赖在前）+ 关键子系统优先（clk/pinctrl/ufs/spmi/…），同时生成 `modules.dep`/`modules.alias`/
`modules.softdep`（厂商栈有循环依赖，`depmod` 会直接退出，故不用 depmod）。

## 3. 「那 4 字节」的真相：是 LZ4 语法，不是 MTK 字段

**结论：官方 ramdisk 尾部 `TRAILER!!!` 后面那 4 字节 `00 01 00 b7` 是 LZ4 block 的
「offset(2B) + matchlen 扩展字节」，纯压缩编码，不含任何 MTK/LK 元数据。我们重打后同样是
LZ4 语法字节，值不同只是编码器不同的输出差异，不需要也不能"抄"官方的值。**

证据（把两个 ramdisk 最后一个 LZ4 block 逐 sequence 解出来）：

| | 官方 `vendor_ramdisk00`（42,755,742 B） | 本仓重打（30,523,454 B） |
|---|---|---|
| 帧头 | `02 21 4c 18` = 0x184C2102（LZ4 **legacy**） | 同 |
| block 数 / 解压后 | 11 块 / 88,073,728 B（每块 8 MiB） | 7 块 / 58,153,984 B（每块 8 MiB） |
| 最后 3 个 sequence | `token=0xbf` litlen=11 → 字面量 `"TRAILER!!!\0"`，`offset=0x0001`，`matchlen ext=0xb7`（=202 字节 0 串）；`token=0x50` litlen=5 → 5 个 `00`（block 结束） | `token=0xaf` litlen=10 → 字面量 `"TRAILER!!!"`，`offset=0x5336`(21302)，`matchlen ext=0xff 0x35`（=327 字节 0 串）；`token=0x50` + 5 个 `00` |
| 尾部原始字节 | `…620900 bf 545241494c4552212121 00 0100 b7 50 0000000000` | `…401106 af 545241494c4552212121 3653 ff35 50 0000000000` |

即：
- 官方 `00 01 00 b7` = `00`（TRAILER 的 NUL，被并入字面量）+ `01 00`（offset=1，重复上一字节 0x00）
  + `b7`（matchlen 扩展 183 → 15+183+4 = 202 字节的 0 串）；随后 `50 00 00 00 00 00` = 最后 5 个字面 0。
- 本仓 `36 53 ff 35` = `36 53`（offset=0x5336，指向前面现成的 0 段）+ `ff 35`（matchlen 扩展
  255+53 → 327 字节 0 串）。**两者解压结果完全等价**（cpio 尾部都是 `TRAILER!!!\0` + 页对齐 0）。
- 差异来源：官方打包用的 lz4 版本/参数命中了近端 offset=1 的重复，`lz4 -l -12` 选了更远的
  offset=21302 匹配；属压缩器输出差异，与 LK 无关。
- 附带事实：`lz4 -l` 的 `-B` 参数在 legacy 模式会被忽略（固定 8 MiB/块），所以帧粒度天然与官方一致；
  官方解压后 cpio 里 `TRAILER!!!` 出现 3 次，只有最后一处（88,073,510，紧跟在 `070701` 头后）
  是真 trailer，另两处（70,720,379 / 70,738,461）是文件内容里的字符串。

## 4. BRINGUP 里那条「patch vrt 偏移 43,077,632 处 4 字节 = 42,741,855」是什么

**那是另一件事：vendor_boot header v4 的 vendor ramdisk table（vrt）里记录的 ramdisk 长度。**

v4 数据区排布（AOSP `mkbootimg` 写盘顺序，每段按 page 向上取整）：

```
header(2128→4096) │ ramdisk#0 │ ramdisk#1 │ … │ dtb │ vrt 表 │ bootconfig
vrt_offset = round_up(header_size) + Σ round_up(ramdisk_i) + round_up(dtb_size)
```

v4 表项 108 字节，**头 4 字节就是 `vendor_ramdisk_size`**：

```c
struct vendor_ramdisk_table_entry_v4 {
    uint32_t size;             /* ← vrt_offset + 0：那 4 字节 */
    uint32_t ramdisk_offset;   /* ← vrt_offset + 4 */
    uint32_t ramdisk_type;
    char     ramdisk_name[32];
    uint32_t board_id[16];
};
```

用当时的实际尺寸复算（`scripts/vrt-check.py --calc` 可直接求证）：

```bash
$ python3 scripts/vrt-check.py --calc --ramdisk 42741855 --dtb 327436 --page 4096
  round_up(ramdisk=42741855) = 42745856
  round_up(dtb=327436)       = 327680
  vrt 偏移 = 4096 + 42745856 + 327680 = 43077632      ← 正是 BRINGUP 里的 43,077,632
  → vrt entry[0].size 必须写 42741855（实测 LZ4 帧长，不是页对齐长度 42745856）
```

所以那条 patch 的语义是：**手工往原厂镜像里 dd 换 ramdisk 之后，vrt entry[0].size 与 header 的
`vendor_ramdisk_size` 还是旧值（或错写成页对齐长度），必须改成"真正写进去的 LZ4 帧字节数"
（不含 padding）**，否则 LK 按错长度喂 LZ4 解压器 → 解压失败/垃圾。

**本仓实现**：不写死偏移（偏移随 ramdisk/dtb 大小变化），由 `scripts/vrt-check.py` 按规范**复算**，
`pack-vendor-boot.sh` 在 mkbootimg 之后自动调用：

- 校验：magic/version、`entry_size==108`、`table_size==num*size`、每项 offset 累加、
  `Σentry.size == header.vendor_ramdisk_size`、**实测 LZ4 legacy 帧长 == entry[0].size**、
  文件长度与推算布局末端一致；
- `--fix` 可就地修正（先备份 `.vrt-bak`）；已用「把 entry[0].size 篡改成页对齐长度」的镜像验证：
  能报错 → 修复后与原镜像**逐字节一致**；
- 用 mkbootimg 正常打包时这些字段本来就对（当前镜像自检全绿：vrt@30,871,552）。

## 5. 用法

```bash
./scripts/pack-all.sh            # 分层 → 符号自检 → 打 4 个镜像 → 容量对照
./scripts/pack-all.sh layers     # 只分层（产出 out/images/layers/）
./scripts/pack-all.sh verify     # 只做符号闭包自检（护栏）
./scripts/pack-all.sh boot | vendor_boot | vendor_dlkm | dtbo
./scripts/pack-all.sh env        # 打印解析后的参数

python3 scripts/vrt-check.py out/images/vendor_boot.img [--fix]   # vrt 单独校验/修复
```

常用环境变量（默认值即当前可用配置）：

| 变量 | 默认 | 说明 |
|---|---|---|
| `POOL` | `out/vb-modules` | 模块池（冒号分隔可多目录，已 strip） |
| `SYMVERS` | `out/Module.symvers` | 内核导出符号表（闭包用） |
| `STAGE1_LIST` / `DENY_LIST` | `scripts/modules-stage1.txt` / `modules-deny.txt` | 分层名单 |
| `KERNEL_IMAGE` | `out/arch/arm64/boot/Image` | 打包时自行 `gzip -9 -n` |
| `BOOT_RAMDISK` | `../stock/gki_ramdisk.lz4` | GKI 第一阶段 ramdisk |
| `STOCK_VBOOT` | `../stock/vboot` | 原厂 vendor_boot 解包骨架（`stock_rd/`） |
| `DTB` / `DTBO` | `../out/dtb/xiaomi_mt6895_common.dtb` / `xaga.dtbo` | 设备树产物 |
| `VBOOT_PAGESIZE / BASE / KERNEL_OFFSET / RAMDISK_OFFSET / TAGS_OFFSET / DTB_OFFSET` | `4096 / 0 / 0x40000000 / 0x66f00000 / 0x47c80000 / 0x47c80000` | **原厂实测，勿改** |
| `LZ4_LEVEL` | `12` | vendor ramdisk 压缩级别（`-l` legacy，8 MiB/块） |
| `FS_TYPE` / `EROFS_COMPRESS` | `erofs` / `lz4hc,9` | vendor_dlkm（原厂同为 EROFS） |
| `CAP_BOOT / CAP_VBOOT / CAP_DTBO / CAP_VDLKM` | `64MiB / 64MiB / 32MiB / 19,435,520` | 分区上限，超限默认中止 |
| `ALLOW_OVERSIZE` / `STRICT_STAGE1` | `0` / `0` | 放行超限 / 白名单缺模块升级为失败 |

## 6. 镜像内部结构（实测）

```
boot.img (v4)
  header(4096) │ Image.gz 13,538,155 │ GKI ramdisk 1,380,091 │ (signature_size=0)
  已核对：ramdisk == ../stock/gki_ramdisk.lz4；解压 kernel == out/arch/arm64/boot/Image

vendor_boot.img (v4, page 4096)
  header(2128→4096) │ vendor_ramdisk00 30,523,454（LZ4 legacy，7×8MiB 块） │ dtb 336,659 │ vrt(108) │ bootconfig(0)
  地址：kernel 0x40000000 / ramdisk 0x66f00000 / tags 0x47c80000 / dtb 0x47c80000
  ramdisk 内：完整原厂 init 环境（first_stage_ramdisk/fstab.mt6895、init*.rc、sepolicy、
    prop.default、system/bin/*、res/images/* … 共 1003 条目）+ lib/modules/（62 个 .ko +
    modules.load / modules.load.recovery / modules.dep / modules.alias / modules.softdep）

vendor_dlkm.img (EROFS, mount point /vendor_dlkm)
  lib/modules/*.ko 161 个 + modules.load / modules.dep / modules.alias / modules.softdep
  （扁平目录，与原厂厂商模块布局一致）

dtbo.img (dt_table v0, magic 0xd7b7ab1e, page_size 2048)
  header(32) │ entry(32) │ xaga.dtbo；与 AOSP mkdtboimg.py 输出逐字节一致
```

## 7. 已知风险 / 未解决项

1. **显示链未闭合**：`mediatek-drm` 缺 105 个符号（cmdq/mml/mminfra 链）；`nt36672c`（触摸）缺
   `mi_disp_register_client` / `get_lockdown_info_for_nvt`；`mtk_charger_framework` 也卡在
   `mi_disp_register_client` —— 这些模块被闭包剔除、**当前不在任何镜像里**，需要先补齐
   cmdq/mml/mminfra 这批符号导出（见 `docs/07-kmi-audit.md`、`docs/11-bringup-log.md`）。
2. **UFS 是否真起来仍待上机确认**：本版用厂商 `ufs-mediatek-mod`，模块加载成功不等于
   `scsi host` 出现，需要 expdb 日志。
3. **57 个不闭合模块**（sensor 公共层 `sensor_attr_*`、TEE `KREE_*`、mmqos/axi-mon、mml 等）
   需要对应 provider 模块编出来才能发布；`out/images/layers/excluded.txt` 逐条写明缺哪些符号。
4. **AVB 未接**：镜像未用 avbtool 签名、未生成 vbmeta；`boot.img` 的 `signature_size=0`
   （原厂是 4096 的 GKI boot signature）。unlocked + 关校验可刷。
5. **vendor_dlkm 在 super 内**：刷新须走 `fastbootd`（logical partition），镜像大小必须
   ≤ 19,435,520 B（当前 10.1 MB，余量 9.3 MB）。
6. `lz4 -B` 在 legacy 模式被忽略（固定 8 MiB/块）；若将来换 MTK 自家打包器需重新核对帧粒度。
