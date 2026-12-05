# 官方 GKI 基线重建（2026-12-04）

本分支将官方 ACK 与厂商驱动分开管理。官方源码位于仓库根部独立的
`kernel-6.12` checkout，固定 `android16-6.12-2025-12_r1` / Linux 6.12.58 /
KMI generation 6 / `67fe3c9df146f5752b3cd5c69c8e0460221a8018`。
历史 6.12.38 开机结果不能证明本分支可以开机。

## 工具链

内核、厂商模块的 C/汇编与链接统一使用 Clang/LLD 22.1.8。Rust 按 ACK
固定 1.82.0，并安装同版本 rust-src。Rust bindings 使用 AOSP android16
bindgen 0.69.5 与 libclang 19；宿主 bindgen 0.72.1 会把 Rust 字段 `gen`
改名为 `gen_`，影响 Rust 符号版本。旧 bindgen 配 libclang 22 会生成不完整
的 opaque bindings，不能仅检查编译器版本。

`toolchain.sh` 默认 libclang 文件为
`/usr/lib/x86_64-linux-gnu/libclang-19.so.1`。
`BINDGEN_EXTRA_CLANG_ARGS` 仅降低旧解析器不认识的新警告选项的诊断级别，
不修改内核 C 编译参数。C 编译仍保留错误检查。

`KBUILD_GENDWARFKSYMS_STABLE=1` 必须应用于内核和所有模块。否则 ACK
的 kABI 规则不会用于生成 CRC。仅改变这个环境变量不会使已有 C 对象自动
重编译。新构建入口记录工具链指纹，指纹变化时清理对应输出中的构建产物。

## 构建与检查

```bash
python3 kernel/xaga/scripts/setup-gki-host-tools.py
bash kernel/xaga/scripts/gki-reference.sh config
JOBS=16 bash kernel/xaga/scripts/gki-reference.sh build
python3 kernel/xaga/scripts/gki-abi-check.py
JOBS=16 bash kernel/xaga/scripts/gki-device-build.sh
OUT="$PWD/out/gki-device" bash kernel/xaga/scripts/build-vendor-one.sh drivers/misc/mediatek/aee
OUT="$PWD/out/gki-device" MODULE_TARGET=mtk-mbox.ko bash kernel/xaga/scripts/build-vendor-one.sh drivers/soc/mediatek
OUT="$PWD/out/gki-device" MODULE_TARGET=mtk_rpmsg_mbox.ko bash kernel/xaga/scripts/build-vendor-one.sh drivers/rpmsg
OUT="$PWD/out/gki-device" MODULE_TARGET='mtk-mbox.ko mtk_tinysys_ipi.ko' bash kernel/xaga/scripts/build-vendor-one.sh drivers/soc/mediatek
OUT="$PWD/out/gki-device" bash kernel/xaga/scripts/build-vendor-one.sh drivers/gpu/mediatek/gpueb
OUT="$PWD/out/gki-device" bash kernel/xaga/scripts/build-vendor-one.sh drivers/misc/mediatek/mcupm/v3
OUT="$PWD/out/gki-device" bash kernel/xaga/scripts/build-vendor-one.sh drivers/soc/mediatek/devapc
OUT="$PWD/out/gki-device" bash kernel/xaga/scripts/build-vendor-one.sh drivers/clk/mediatek
python3 kernel/xaga/scripts/gki-abi-check.py --out out/gki-device
```

下载的宿主工具使用固定 Git 提交和 SHA256 验证，存于 `out/host-tools`。
系统还需提供上述 Clang/LLD、Rust/rust-src 和 libclang。
参考输出为 `out/gki-reference`，设备输出为 `out/gki-device`。
`build.sh defconfig/kernel` 也已转接到新配置、构建入口；它保留原来的默认
`out` 路径，使用时应显式设置 `OUT`。

参考配置不导入厂商头文件、CFLAGS 或配置覆盖。设备配置只提取由厂商
Kconfig 独有的符号，Kconfig 解析导致的核心配置变化另存报告。目前 MEMORY 菜单由 n 变为 y，两个
IIO buffer 选项由 n 变为 m；需要用实际核心符号 CRC 核对是否影响 KMI。

ABI 检查读取官方 STG 中的接口符号，并从实际 vmlinux/模块重新提取图。
允许增加接口和补全原先 opaque 的类型定义，仍检查已有类型布局与 CRC。
`--strict-type-definitions` 可进一步报告类型定义的增加。不得忽略 CRC
差异后宣称通过官方 KMI 检查。

设备构建在结束时与参考构建核对所有 vmlinux 导出符号 CRC。
这项内部一致性检查不能替代官方 STG 检查，也不能替代实机测试。

厂商平台选项为 `DEVICE_MODULES_ARCH_MEDIATEK=y`。厂商 Kconfig 与三个
平台条件分支使用此选项，官方 `ARCH_MEDIATEK` 保持关闭；这样不会因平台
依赖而静默丢失 DVFSRC、SCPSYS 等模块，也不会选入核心的 MTK builtin timer。

## 厂商边界

内核运行时代码保持官方版本。当前只有宿主工具
`tools/lib/bpf/libbpf.c` 的两个局部指针改为 const，以适配宿主 libc。
补丁由参考入口校验并应用，不影响目标内核运行时代码。

厂商 SMC 扩展声明使用 `mtk_sip_svc_vendor.h`，包含官方 SMC 头文件并补充
厂商调用号。厂商消费者显式引用这个名称，避免依赖同名头文件的搜索顺序。
AEE 中的 WDT 调用使用原有固件调用号，不增加内核导出或修改内核 SMC 接口。
同样，邮箱 RPMSG 扩展使用 `mtk_tinysys_rpmsg.h` 并包含官方 RPMSG 头文件，
避免误用官方同名头文件后只得到不完整声明。

单目录模块构建默认严格检查 modpost。依赖尚未产出时会失败；必须编出真实
提供者，不能用空实现、给核心补导出或放宽最终校验来替代。

本阶段没有执行刷写、清除数据或实机启动验证。编译成功的 Image 也不能
直接当成已验证可刷的 boot/vendor_boot 成品。

## 已完成的验证

| 检查 | 结果 |
|---|---|
| 参考内核 Image + modules，Rust/BTF/CFI 开启 | 通过 |
| 参考产物与官方 STG：9,751 个接口 | 退出码 0，差异文件为空 |
| 设备侧 Image + modules | 通过 |
| 设备侧与参考：18,283 个核心导出 CRC | 无缺失、无变化 |
| 设备侧与官方 STG：9,751 个接口 | 退出码 0，差异文件为空 |
| AEE、邮箱、RPMSG、IPI、GPUEB、MCUPM v3、DEVAPC、CLK | 29 个模块严格编译通过 |
| 上述模块版本与核心/厂商提供者 | 757 个导入 CRC 核对，无错误 |
| 完整厂商模块集、实机开机 | 尚未验证 |

构建记录在 `logs/gki-rebuild/ack58-verified-build.log`、
`device58-verified-build.log`、`official-abi-check.log`、
`device-official-abi-check.log`、`vendor-clk-verified-build.log`。
设备输出中的 `core-crc-audit.json`、`vendor-clock-crc-audit.json` 保存完整核对结果。
构建指纹文件 `.xaga-gki-tools` 记录当前工具环境。

当前 kernel release 为 `6.12.58-4k-g67fe3c9df146-dirty`。
`-4k` 来自官方配置；`dirty` 来自已说明的宿主 libbpf 补丁。
所有已验证模块的 vermagic 与本次设备内核相同；这不是 Google 的发布签名或认证。

## 2026-12-05 boot 内核测试包

打包入口为 `scripts/pack-gki-boot.py`（路径相对于 `kernel/xaga`）。
使用 ROM 的 `boot/stock_boot.img` 和设备侧 Image。普通 gzip -9 为
16,241,617 字节；Zopfli 0.4.3（5 次迭代）为 15,647,850 字节，仍超出
原厂 15,536,608 字节槽位。因此本次显式使用 `--resize-kernel-slot`：
仅修改原厂 header 的 kernel_size，将原厂 ramdisk、GKI 签名和 AVB 元数据
按 v4 对齐规则后移，更新 AVB footer 位置字段，分区文件仍为 64 MiB。
没有重新签名；原厂 AVB 哈希和签名不能验证新内核。

最终文件位于桌面 `6.12成品镜像/镜像/GKI-6.12.58-KMI6-基线测试-20261205`。
已检查 gzip 解压结果与 Image 相同、ramdisk 原样保留、头部其余参数未变、
签名/元数据区边界正确、归档 CRC 正常。目录含 SHA256SUMS 和打包 manifest。
本轮补齐 boot、dtbo、vendor_boot、vendor_dlkm 四张配套测试镜像，尚未实机验证。

vendor_boot 使用 `scripts/pack-gki-vendor-boot.py`，原样保留原厂 cpio 中
所有非模块记录（包括 init、属主、权限、软链接），替换 lib/modules。
保持 v4 单个 platform fragment 和 dt_table 格式 DTB，更新 VRT 长度。
显式增加 `androidboot.hardware=mt6895 fw_devlink=permissive`；未重新做 AVB 签名。

发布集为第一阶段 161 个、第二阶段 269 个模块，共 430 个。联合核对实际
ELF 导出、导入 CRC、命名空间、GPL 限制、vermagic，无错误和缺失弱符号。
Rust 模块的长符号 CRC 从扩展 modversions ELF 节直接读取，避免旧宿主
kmod 漏报。模块池只读取本次 modules.order 中的核心产物及明确选择的
厂商实现，不把诊断目录中的副本重新导入；CM manager 选择 legacy_v1，
两个 Botai 触摸驱动不与 GTP1151/ILITEK 旧实现同时发布。

完整厂商移植仍未完成：Wi-Fi 主模块缺 cfg80211，部分传感器、FPSGO 和
相机模块尚不满足依赖。未通过模块不进入镜像，具体清单随包提供。
这只说明发布集合通过静态加载检查，不能证明硬件 probe、用户态接口或开机成功。

## 2026-12-05 Recovery 看门狗补齐

实机运行 161 模块版时出现 AP_WDT 重启。配置启用了厂商看门狗，
但 watchdog/Makefile 没有 obj 规则，mtk_wdt.ko 未生成。按已有
BUILD.bazel 恢复规则，并将看门狗放到模块加载清单最前。模块池与
vendor_boot 打包器增加配置启用但模块缺失的失败检查。

临时加载对照中，同一次启动从 9.09 秒持续至至少 142.76 秒，
可见约 15.5 秒间隔的硬件喂狗，期间 ADB 在线且 boot_id 不变。
新全模块镜像含 431 个模块，通过联合 ABI、加载顺序、LZ4/VRT 和
回读校验，仍严格为 64 MiB；新镜像整体尚未刷写验证。

## WDT 打包失败复查：不可混淆临时加载与全模块启动

用户报告 431 模块 WDT 包无法启动。与可进入 recovery 的 161 模块版比较，
该包不只添加 WDT，还一次增加了 269 个自动加载模块和字体静态化。
因此先前的临时 WDT 成功记录不能证明这个全模块包能开机。

从实际 ELF 重定位读取 DPEDriver/ccu_driver 内 device_driver.name：
camera_dpe_isp60 与 camera_dpe_isp70 同名 camera-dpe；ccu_isp4 与
ccu_isp6s 同名 ccu。驱动核心拒绝同一总线上的同名驱动（-EBUSY），
这些模块 init 会传播错误。这是确定的加载清单错误，不能用导入 CRC
匹配来排除。没有故障包启动日志，暂不声称锁定了实机首个崩溃点。

打包器已增加上述冲突检查，并允许显式保存额外模块而不在第一阶段
自动加载；该模式会分别核对早期子集和全部模块的闭包。生成了两个
未实机验证的隔离版本：431 个模块保存在 ramdisk、仅 162 个提前加载；
以及原版 Skyward 所有非模块记录不变、只在原 161 项前增加 WDT 的
162 模块单项对照。后者避免同时改变字体和加载 269 个其他模块。

AOSP 第一阶段模块加载失败处理参考：
https://android.googlesource.com/platform/system/core/+/b7da236617420bcd168623c1aabf24f8c1d4e0dc/init/first_stage_init.cpp

## KernelSU 3.3.1 LKM 测试

用户要求尝试官方 KernelSU 获取正常 Android root。使用 v3.3.1/32680，
保留现有 GKI 核心，官方 ksud boot-patch 修补 generic ramdisk。
官方 6.12.76 预编译 LKM 的符号与 module 结构大小静态检查通过，
但 recovery 晚加载后用户反馈卡死。该方式未写分区；其 late-load 路径
会主动切 enforcing，真实卡死原因无 pstore，尚未确定。

改为同版本源码在当前 ACK 6.12.58 输出树下外置编译，Clang22、
CFI/BTF 配置保持一致；全部 225 个引用在当前 System.map 中存在。
KernelSU 使用官方 ksuinit/ksud 按 kallsyms 解析私有符号加载，
普通厂商模块的导出闭包检查不能直接用于这类 LKM。核心代码未改，
新增模块未被加入厂商模块池。

测试 boot 的压缩内核字节保持不变，镜像 64 MiB；allow_shell=1，
没有关闭 ADB 鉴权。已备份手机 boot_a，SHA256 与桌面基线相同。
用户自行刷入后，recovery 中确认早期加载成功：KernelSU version32680、
shell allowed，内核模块存活；未触发晚加载的强制 enforcing 路径。
正常 Android 已验证：shell uid2000 经 ksud debug su 及常规 su 转为 uid0、
u:r:ksu:s0，SELinux 仍 Enforcing。官方 install 更新了 /data/adb/ksud，
原有工具已备份到电脑；管理器尚未安装。

## 正常 Android GPU 最小栈修复

KernelSU root 获取后，在正常模式逐个加载 16 个 GPU 依赖模块。
GPUEB 返回 legacy ABI init ret=0、GPU/STACK OPP=6/40、shader=0x130013。
Mali r54 正确识别 GPU 并创建 /dev/mali0，SurfaceFlinger 从 EGLConfig
崩溃恢复运行，sys.boot_completed=1，system_server/zygote 均运行，
用户确认已出现开机动画。

由 live DT 对照确认 LK 只在正常模式传入 gpueb_mem_addr/size，
recovery 不传。实验性 DMA fallback 在 recovery 超时，未纳入最终源码。
修复 MT6895 平台 probe 必须等待 wrapper 成功，wrapper 失败记录明确日志。
不再把 recovery 的 IPI 超时当作正常启动固件不工作的证据。

打包策略：431 个 ko 均保存在 vendor_boot；正常加载原稳定162+GPU16=178，
recovery 保持162；两个模式分别核验闭包与顺序。新镜像里的 GPU 模块
字节与实机临时测试集合一致，未混入 DPE/CCU 冲突自动加载集合。
备份当前 vendor_boot_a 后写入新镜像，读回 SHA256 一致。首次重启验证成功：
GPUFREQ 3.75 秒完成握手、Mali 3.86 秒创建 mali0，约44秒完成系统启动。
recovery 分模式回归通过：原162个模块全部存在，mali_kbase 与
mtk_gpufreq_mt6895 不在 recovery 的加载集合。已再次重启返回正常系统。

持久化加载列表为 scripts/modules-normal-gpu.txt。它追加在稳定早期集合
（包括 WDT）之后，仅用于 modules.load；modules.load.recovery 保持原集合。
pack-gki-vendor-boot.py 的 --allow-deferred-modules 和
--allow-distinct-recovery-list 必须显式指定；会分别核验两个模式的 ABI、
符号闭包及实际加载顺序，并拒绝已知相机/DPE/CCU 注册冲突。

Recovery 回归后再次正常启动成功：sys.boot_completed=1，SurfaceFlinger/zygote
运行、bootanim stopped，KernelSU su 保持 uid0；未清除用户数据。


### 2026-12-05：CPU 调频加载修复

实机 `/sys/devices/system/cpu/cpufreq` 为空，`mediatek-cpufreq-hw.ko`
虽然已编译并放进 vendor_boot，却未列入正常模式的 modules.load。
只加载该模块后立即注册 policy0（CPU0–3）、policy4（CPU4–6）、policy7（CPU7）。
依赖审计确认它只依赖核心导出，无需为了恢复调频额外加载 MCUPM、FDVFS 或厂商调度器。
驱动按实际设备树选择原有 CSRAM 调频接口；本机没有 FDVFS 节点属于正常情况。

短时切换 powersave/performance 后，硬件回读频率分别达到：
policy0 450000/2000000 kHz，policy4 200000/2850000 kHz，
policy7 500000/2850000 kHz；完成后均恢复原来的 schedutil。
没有修改核心内核、设备树、频率表、电压或温控限制。

正常启动使用稳定162 + GPU16 + CPU调频1 = 179 个模块，recovery 保持162。
全部431个 ko 仍保留。连接驱动197模块实验集合不纳入此次 CPU 调频对照镜像。
完整加载顺序已保存为 scripts/modules-load-normal.txt 和
scripts/modules-load-recovery.txt；scripts/modules-normal-cpufreq.txt 是此次新增项。
打包前将前两个清单分别复制为模块 staging 目录的 modules.load 和
modules.load.recovery，再使用前述 pack-gki-vendor-boot.py 参数打包。
两个模式都必须通过独立 ABI/闭包/顺序检查，不能只检查 ko 是否存在。

新镜像已备份原 vendor_boot_a、刷入并回读 SHA256 一致，重启后约3.15秒
自动加载 CPU 调频模块；sys.boot_completed=1，三个策略均存在，默认 schedutil，
KernelSU root 和 SELinux Enforcing 保持正常。Android 的开机升频及后续频率限制
仍由原有 init/PowerHAL 决定，没有为了测试强行清除限频请求。
原厂 init 选择 sugov_ext 会报 Invalid argument，因为该厂商 governor 尚未移植；
当前保留 ACK 的 schedutil，不添加冒充 sugov_ext 的别名。


### 2026-12-05：全量厂商驱动构建核验（尚未全部完成）

对设备模块和外部模块做全量严格构建，而不是仅检查 .ko 文件存在。
设备树构建脚本原先脱离父目录配置扫描，误编 sensor/1.0、TEE510 和未选定的
SWPM 调试版本；现按当前传感器架构、TEE 版本和平台配置过滤这些目录。
202 个有效设备构建目录首次严格构建 191 个通过、11 个失败；随后修复其中
8 个目录，并额外恢复 perf_ioctl 的两个独立入口模块。15 个外部构建目标
经 HBT 和 mtkcam 定点重试后均通过。

恢复了 MT6895 AFE/声卡、MT6368 codec/accdet、TFA98xx、DSP/SCP 音频、
超声、APUSYS/电源、CCIF/DPMAIF/CLDMA、原生 MT6895 MDP 复合模块、
SWPM PMU/ISP wrapper、LPM retention sysfs 和触摸提频入口。
没有把 cmdq_device.o/cmdq_helper_ext.o 这类私有对象错误拆成独立 .ko。
APU 继续使用原生 BUILD.bazel 源文件列表，修正生成器的仓库根路径和私有 SIP 头。

mtkcam 恢复 MT6895 实现，排除 ISP8 等后续平台的聚合构建；保留 MT6895
私有曝光结构的布局，资源格式操作适配当前 controls 头的内联 sensor_res。
这项修改没有改变核心 V4L2/media ABI，也不证明旧相机 HAL 已兼容或能出流。
发布候选选择外部原生 CCU/HCP/ISP71/CMDQ 组合，避免与设备树中的替代提供者
同时导出同一符号；构建符号表同样按消费方所属源码树选择提供者。

当前候选集合为 473 个 .ko，真实 ELF 校验零缺失提供者、零 CRC/命名空间/
GPL 错误、零重复导出、零未解析弱符号。候选列表保存在
scripts/modules-release-candidates.txt；它不是自动加载列表。
可复现收集命令（前置为上述各驱动已成功构建）：

```sh
python3 kernel/xaga/scripts/collect-gki-modules.py --out out/gki-device \
  --pool out/gki-device/release473 \
  --module-list kernel/xaga/scripts/modules-release-candidates.txt \
  --prefer-external-camera
python3 kernel/xaga/scripts/audit-modules.py out/gki-device/release473 \
  out/gki-device/Module.symvers --report out/gki-device/release473-audit.json
```

自动加载仍保留已经验证的正常179/recovery162清单；本轮没有刷写新镜像。
473个模块尚未整体验证 probe、联网、声音、相机或基带握手。
UART hub 只在 vendor 8250 提供真实 callback 接口时允许初始化，否则返回 ENODEV；
PowerHAL 的 DSU 模式在 vendor governor 不存在时返回 EOPNOTSUPP 并传回 ioctl，
其他已可构建控制接口保留。没有使用空函数伪造功能成功。

仍有三个明确未完成项目，不能把全量构建报告标成成功：

- FPSGO：缺少 pd_X2Y、VIP/VVIP 等厂商调度器接口，需驱动侧适配标准接口。
- PELT hint：缺少 __set_task_uest_weight_shift 和 MAGT 回调提供者。
- Elliptic：SCP 固件 IPI/保留内存定义缺失；旧39/40编号与当前 AOV 冲突，不能猜编号。

核心 Image 的 SHA256 仍为
`d31cc0e9542dc8f57ec62d3286a17e8dd25e402de6cd7eedd38ad763d5a9345c`。
没有为消除 modpost 错误添加核心导出、改变结构体、关闭 CFI/BTF，或清除用户数据。


### 2026-12-05：473 模块镜像打包（GZIP，正常启动已验证）

完整候选按原 LZ4 legacy 打包为71,217,152字节，超过64MiB上限；
没有删除模块或recovery文件，改用显式 --ramdisk-compression gzip。
入口默认仍为lz4；gzip选项要求目标.config含CONFIG_RD_GZIP=y。
ACK init/initramfs.c 的解包循环支持按各段magic选择解压器，当前generic ramdisk
保持原LZ4，vendor ramdisk使用gzip -n -9；这项压缩组合已通过实机正常启动验证。

新vendor_boot保留473个ko、正常179/recovery162加载顺序，严格64MiB，
实际布局占用62218240字节，剩余4890624字节。
独立解压回读验证每个模块与原审计产物相同，非模块CPIO记录除已有静态字体
替换外保持原样，DTB、VRT和零填充通过。未更改boot/dtbo或核心Image。
配套目录包含原KernelSU boot、原dtbo、原CPU调频179版vendor_boot回退文件和SHA256。
用户刷入后，读回 vendor_boot_a SHA256 与镜像一致，sys.boot_completed=1，
KernelSU root、SELinux Enforcing、Mali/SF 和 CPU policy0/4/7 均正常。
这份完整473模块镜像尚未回归 recovery，也不作为全量自动加载集合。

### 2026-12-05：CCIF/DPMAIF 基带链路实机验证

在上述正常179/recovery162镜像上，临时按真实ELF依赖顺序加载
rps_perf、ccmni、ccci_util_lib、ccci_auxadc、smpu、ccci_md_all、
ccci_ccif、ccci_dpmaif，全部成功。设备树 mdhif-type=0x6 使用
CCIF+DPMAIF，未加载不适用的CLDMA。CCIF/DPMAIF平台设备均绑定原生驱动。

启动原厂 ccci_mdinit/ccci_rpcd 后，CCIF中断正常收包，MD握手状态2→3→4，
vendor.mtk.md1.status=ready。RIL仍等待时，用短时strace确认反复打开
/sys/kernel/ccci/boot返回EACCES：临时晚加载错过原厂post-fs-data的chown。
只补执行原厂同一条chown radio:radio后，RIL继续启动，基带版本读出
MOLY.NR16.R1.MP3.TC8.PR1.SP.V1.P80.T1，SIM状态LOADED,ABSENT，
SIM1语音和数据注册均为IN_SERVICE。没有改SELinux、伪造状态或清除数据。
此结果不等同于已验证通话、移动数据吞吐或所有基带场景。

将上述8个模块追加到 scripts/modules-load-normal.txt，新增列表片段
scripts/modules-normal-baseband.txt；正常加载变为187，recovery仍为162。
通过在first-stage加载CCCI，恢复原厂init对节点的权限处理时机，
不新增chmod规则或init服务。473个模块内容及核心Image保持不变。
新清单镜像须单独回归冷启动，临时加载成功不能替代该项验证。

### 2026-12-05：连接驱动补齐与基带启动延迟修复

187版在配套6.12.58上开机回归通过，但MD初始化约16.86秒开始，
NVRAM等待到32.38秒，MD约48.64秒ready，RIL约66秒读到版本。
原厂libnvram.so的wait_connsys_ready每轮100ms、最多150轮，
等待vendor.connsys.driver.ready=yes。CCCI和NVRAM服务各自初始化该库，
连接驱动缺失导致连续等待，不能通过伪造ready属性跳过硬件初始化。

先在配套6.12.58上逐个临时加载13个连接模块，原厂conninfra_loader自行
报告ready=yes、ADIE=0x6637，Wi-Fi/BT预校准成功。随后将同一集合追加到
scripts/modules-load-normal.txt（正常200，recovery162），完整473模块保留。
列表片段见scripts/modules-normal-connectivity.txt，Wi-Fi注册先于BT，
避免BT发起预校准时Wi-Fi回调尚未注册。conninfra使用已恢复的配置重试，
允许first-stage尚未挂载vendor时失败、挂载完成后在真正power-on前重读配置。

另将mtu3_xaga强制-DDEBUG改为CONFIG_DYNAMIC_DEBUG_CORE下的
-DDYNAMIC_DEBUG_MODULE，逐包dev_dbg默认关闭，保留按需动态调试描述符。
原逐包日志会覆盖内核环形缓冲，ADB传输时尤其严重；此项只改驱动Kbuild。
严格编译和473模块ELF审计通过，USB模块BTF仍保留，核心Image SHA256仍为
d31cc0e9542dc8f57ec62d3286a17e8dd25e402de6cd7eedd38ad763d5a9345c。

新镜像严格64MiB，占用62963712字节、剩余4145152字节。
备份187版后刷入，读回SHA256为
ea03550f03801e8c3cd99f685dc51e222f29d45f6133431e9ae1f087aa36296e。
配套6.12.58开机回归：MD初始化19.494秒，NVRAM只等约0.501秒，
20.020秒开始MD启动，21.360秒握手完成ready；约31秒基带版本可读，
34秒内sys.boot_completed=1，SIM1语音/数据IN_SERVICE、蓝牙ON、
SF运行、CPUFreq正常、SELinux Enforcing。USB队列/完成逐包日志计数为0，
内核日志仍保留从0秒开始的启动记录。未清除数据或改核心内核。
这不代表Wi-Fi框架联网、通话、吞吐和完整镜像recovery已验证。

排查中发现手机曾运行6.12.69 Nanally boot；该阶段日志仅用于辅助对照。
确认后已备份该boot，恢复本目录配套6.12.58并读回校验，以上最终验证均为6.12.58。

### 2026-12-05：MT6895 原厂 DSP 固件 ABI 与双扬声器

正常200版没有加载音频运行时闭包，ALSA无声卡。新增独立清单片段
scripts/modules-normal-audio.txt：正常启动增加19个真实依赖模块，机器驱动最后，
正常219/recovery162；补回已有CONFIG_MEDIATEK_SPMI_PMIC_ADC的Kbuild接线，
候选模块由473变为474。未改变核心配置、Image、核心符号导出或KMI。

按硬件路径逐项修复：

- LK读取ADSP的core_num而6.12 DTS只有core-num，导致LK把DSP禁用，
  占位的保留内存没有被替换。保留新属性并补旧属性，恢复旧core节点名及
  snd_audio_dsp兼容串。真机LK随后分配程序区0x7a000000/0x900000和
  共享区0xf8000000/0xa90000，ADSP正常启动。
- 两颗TFA9873共享GPIO213复位线。驱动用带锁、引用计数、devm释放的共享
  所有权管理，最后一个客户端退出才释放GPIO；不忽略其他资源错误。
  删除devm组件的重复注销，延后probe时不清理未初始化的work。
- TFA组件同步请求真实tfa98xx.cnt，/vendor尚未挂载时返回EPROBE_DEFER，
  代替异步失败后留下未初始化功放；机器驱动保留原始defer返回值。
  功放类型字符串按实际枚举指定索引，TFA不会再被标为RT5512。
- 6.12音频任务枚举与本机5.10时代固件不同。仅MT6895在DSP发送/接收边界
  转换任务号，内核队列及任务索引不变：AUDPLAYBACK为固件9，控制任务26–30。
  固件没有的新增任务返回EOPNOTSUPP，不把新DYNAMIC误发给旧播放任务。
  共享内存初始化只遍历DT声明的任务，避免为缺失任务反复等待ACK。
- DSP ASSERT定位到audio_sw_mixer.c:2501。原厂固件audio_hw_buffer使用
  audio_buffer加5个32位字段（共104字节），新驱动改为char字段并加入counter。
  在实际共享缓冲边界显式编解码旧格式，内核原结构与counter语义保留。
  该差异依据MiCode xaga-s-oss的audio_buf.h/audio_task.h核对；新格式不能
  直接memcpy给旧固件。非MT6895维持原格式。

临时加载上述修复后，ADSP模块初始化从约3秒降至约0.06秒，不再反复播放崩溃；
用户确认“双扬声器正常出声”。证据保存在本机logs/audio200/live-buffix/。
此结论只覆盖普通扬声器播放，不等同于通话、录音、压缩offload或超声接近均通过。
旧固件不支持的新Capture Process/Playback Echoref任务仍显式报不支持。

验证：相关驱动严格编译通过；全部474个实际ELF对未改动的核心Module.symvers
审计，无缺失提供者、CRC/namespace/重复导出错误。独立回读CPIO逐个核对模块字节，
验证DT表、VRT、零填充和恢复162清单保持。镜像实际占用62976000字节，
剩余4132864字节；SHA256为
440eeb3dc71d6767a36c16f3419dc372a81cd6cb5e40be4639a518ccff8e7d23。

可复现的主机ABI回归测试：

```sh
python3 kernel/xaga/tests/test-audio-firmware-abi.py
```

测试从当前源码提取实际编解码函数和类型，使用独立的5.10固件任务号及104字节
布局作为期望，覆盖往返、counter保留、缺失任务拒绝、非MT6895原样透传。

音频219完整镜像已刷入并读回SHA256一致。重启不做手动insmod：
ADSP约5.43秒启动，两颗TFA9873均识别，5.50秒首次声卡probe因固件尚不可用
返回EPROBE_DEFER；15.62秒自动重试时两颗功放固件均初始化完成，
15.65秒声卡注册成功。约36秒sys.boot_completed=1，MD ready、
conninfra ready=yes、SELinux Enforcing，19个新增模块全部已自动加载。
用户再次确认重启后“双扬声器正常”。完整镜像recovery启动及其他音频场景仍待测。
