# 贡献指南（CONTRIBUTING）

本仓库是 xaga（Redmi Note 11T Pro / MT6895）内核 5.10 → 6.12 的移植工作区。
目标是让**每一次构建都可复现**：别人 clone 下来、按 README 跑一遍脚本，应该得到
与提交者一致的产物。下面几条规则都是为了这个目标。

在动手之前请先读 [`README.md`](README.md)（构建步骤与产物）与
[`docs/README.md`](docs/README.md)（移植记录索引）。

---

## 1. 提交信息规范

采用 **Conventional Commits**：`<type>(<scope>): <简述>`，简述用中文，一句话说清"做了什么"，
不加句号。类型与 scope 尽量沿用仓库已有风格：

现有提交示例（`git log --oneline`）：

```
import: prague 6.12.38 基线与 xaga 移植仓库骨架
feat(dt): 完整移植 xaga 设备树到 6.12
build: 梳理构建接线并固化为可复现管线
```

### type（按用途选一个）

| type | 用途 |
|---|---|
| `import` | 导入上游树 / 基线大块内容（一次性、体积大、不可 review） |
| `feat` | 新增能力：设备树节点、驱动移植、构建目标 |
| `fix` | 修正既有功能（编译错误、符号冲突、配置错误） |
| `build` | 构建管线、脚本、工具链、产物布局（不改变内核行为） |
| `cfg` | `defconfig` / `*_overlay.config` / 配置片段与符号映射 |
| `docs` | `docs/`、`README.md`、`NOTICE`、`LICENSE`、`CONTRIBUTING.md` |
| `refactor` | 不改行为的整理（脚本重排、去重） |
| `chore` | 其它杂项（`.gitignore`、格式化） |

### scope（可选，写清影响范围）

`dt`（设备树）、`disp`（显示）、`touch`（触摸）、`vendor`（厂商模块）、
`cfg`（配置）、`build`（构建）、`docs`。

示例：

```
feat(touch): 移植 NT36672E SPI 触摸驱动
fix(disp): 排除与 mediatek_v2/v1 重复的 mtk_dp_intf 实现
cfg: 从 5.10 映射补回 xaga 充电相关符号
build: 新增 dtbo 打包目标
```

### 正文与脚注

- 说明**为什么**改、**怎么验证**的（例如 `./scripts/build.sh kernel` 通过、
  `./scripts/check-dtb.sh` 输出"未解析 0 个"）。
- 引用相关文档或补丁脚本：`Refs: docs/02-dt-port.md`、`Patch: scripts/patches/07-...`。
- 一次提交只做一件事。**不要**把"导入上游 + 我们的改动"混在同一个提交里。

---

## 2. 上游文件的改动必须走 `scripts/patches/`

这是本仓库最硬的约束：

> 对 `kernel/`、`kernel/kernel_device_modules-6.12/`、`vendor/mediatek/kernel_modules/`
> 中**既有文件**的任何修改，都必须以 `scripts/patches/` 下的补丁脚本形式提交，
> **不要**直接手改后提交一个巨大的 diff。

理由：三个上游树体积大、导入提交不可 review；只有补丁脚本能说清"我们相对上游改了什么"，
也才能在重新导入上游（换版本 / 换设备）时重新应用。

### 补丁脚本约定

| 约定 | 要求 |
|---|---|
| 命名 | `NN-短横线描述.sh`，`NN` 为两位序号，按应用顺序递增（当前 `01`–`27`） |
| 路径解析 | **必须**从脚本自身位置推算仓库根，禁止写死绝对路径：<br>`DM=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../kernel/kernel_device_modules-6.12" && pwd)` |
| 幂等 | 重复执行必须安全：先检测标记，已打过就打印"已打过补丁"并 `exit 0` |
| 标记 | 在改动处留 `XAGA-PORT`（或 `XAGA-PORT: <主题>`）标记，便于 `grep` 与 `wire-check` 校验 |
| 精确改动 | 用 `python3` / `sed` 对**锚点字符串**做定点替换，并 `assert` 锚点存在；<br>不要整文件重写、不要重排缩进、不要顺带格式化（会让 diff 无法 review，也会破坏上游 update） |
| 失败即停 | `set -e`；锚点缺失时直接失败并给出提示（说明上游变了，需要人工同步补丁） |
| 备份 | 需要时用 `cp "$F" "$F.orig"`（`.orig` 已被 `.gitignore` 忽略，不要提交） |
| 单一职责 | 一个补丁只解决一个问题，注释里写清**为什么**（踩过的坑比代码更重要） |
| 注册 | 新增补丁后，同步更新 `scripts/build.sh` 的 `wire_check()` 校验项与 `README` / `docs` 中的列表 |

### 可复现性验证（提交前自查）

```bash
# 1) 干净树上按顺序应用
for p in scripts/patches/*.sh; do echo "== $p"; bash "$p" || exit 1; done

# 2) 再跑一遍必须幂等（全部输出"已打过补丁"）
for p in scripts/patches/*.sh; do bash "$p" || exit 1; done

# 3) 接线与标记校验
./scripts/build.sh wire-check
```

- 补丁的唯一输入是仓库内的文件，**不得依赖仓库外的绝对路径**（这些路径在别人机器上不存在）。
- 补丁不得下载网络资源、不可编译、不可写 `out/`。
- 新补丁必须在 `wire-check` 的"已应用的移植补丁"一节里有一行对应检查。

### 不需要补丁的情况

- 新增文件（新的 dts / dtsi、新的 config 片段、新脚本）直接提交即可 —— 它们是"我们的文件"，
  不属于上游改动。
- 修改 `scripts/`、`docs/`、根目录文档：直接改。

---

## 3. 目录使用约定

| 目录 | 谁的内容 | 规则 |
|---|---|---|
| `kernel/` | ACK / Linux upstream | 只通过补丁修改；不新增 xaga 专属驱动（走厂商树） |
| `kernel/kernel_device_modules-6.12/` | MiCode / MediaTek | 只通过补丁修改。设备树源码单独位于根目录 `dtbo/mediatek/` |
| `dtbo/` | 从厂商树迁出的设备树源码 | 可直接修改；xaga 板级 DTS/DTSI 统一放在 `dtbo/mediatek/`，构建产物仍写入输出目录 |
| `vendor/mediatek/kernel_modules/` | MiCode / MediaTek 外部模块 | 只通过补丁修改；接入构建前先在本目录实测 |
| `scripts/` | 本仓库自有 | 可直接改；`patches/` 里的东西按第 2 节 |
| `docs/` | 本仓库自有 | 一份文档一个主题，见 `docs/README.md` 的编号 |

设备树命名约定：xaga 板级文件统一以 `xaga-` 前缀（覆盖层 dtsi）或 `xiaomi-mt6895-xaga-`
（显示等子树）命名，便于与平台基座区分。

---

## 4. 产物与仓库卫生

- **不要提交构建产物**：`out/`、`*.o`、`*.ko`、`*.cmd`、`Module.symvers`、
  `sum.Module.symvers.*`、`modules.order`、`*.dtb`、`*.dtbo` 等都在 `.gitignore` 中。
- 厂商树里 `.ko` 与源码同目录生成（MTK 官方行为），提交前用
  `git status --short` 确认没有把 `.ko` / `.o` / `.orig` 加进索引。
- 大文件（>1 MB 的二进制、固件、日志）不要进仓库；需要分发请走 Release 附件。
- 提交前自查：

  ```bash
  git status --short                # 只应看到你有意修改的源码/文档
  git diff --stat                   # 确认改动范围符合预期
  git ls-files | xargs -r du -k | sort -rn | head   # 有没有意外的大文件
  ```

- 改了 `.gitignore` 之后，用 `git ls-files -i --exclude-standard` 查看是否已有被跟踪的
  文件被新规则忽略（这类文件需要 Lead 决定是否 `git rm --cached`）。

---

## 5. 提交前的最小验证清单

| 改动 | 最小验证 |
|---|---|
| 设备树（dts / dtsi） | `./scripts/dtb.sh all` + `./scripts/check-dtb.sh`（要求"未解析 0 个"、`fdtoverlay` 叠加成功） |
| 配置片段 / 符号映射 | `./scripts/build.sh defconfig` 后 `grep` 目标符号为 `=y`/`=m`，并确认 `unmapped.txt` 没有新增意外项 |
| 内核侧代码 | `./scripts/build.sh kernel`（`Image` + 模块 0 错误） |
| 厂商模块 | `./scripts/build.sh vendor`（两遍都过） |
| 补丁脚本 | 第 2 节的"可复现性验证"三步 + `./scripts/build.sh wire-check` |
| 仅文档 | 链接可达、命令与实际脚本一致（改脚本时同步改文档） |

**不要**在提交里附带 `out/` 里面的东西；也**不要**为了让编译通过而把 `-Werror` 关得更彻底
（全局 `-Wno-error` 已经是 bring-up 期的妥协，能在驱动侧局部修正的应局部修正）。

---

## 6. 禁止事项

- 提交编译产物、`out/`、`.orig` / `.rej`、密钥或签名材料。
- 手改上游文件却不留补丁脚本（见第 2 节）。
- 在补丁脚本里写死仓库外的绝对路径、或依赖网络。
- 一次提交混合多个不相关的改动 / 混合"导入上游"与"我们的修改"。
- 提交无法验证的进度声明（未验证开机就不要写"可开机"）。

---

## 7. 许可

提交即表示你同意以本仓库的许可发布你的贡献（内核与厂商代码 **GPL-2.0**，
详见 [`LICENSE`](LICENSE)）。请保留文件原有的版权与 SPDX 头部；
新增文件请加上 SPDX 头（如 `// SPDX-License-Identifier: GPL-2.0`）。
