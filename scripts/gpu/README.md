# xaga GPU 栈（MT6895 / Mali-G610）

当前 Mali 内核驱动取自 OPPO Android 16 / Linux 6.12 开源树的完整 MT6895
r54p1-11eac0 实现，替换先前的 CIX 通用驱动和临时平台代码。
来源和本地适配见 `vendor/mediatek/kernel_modules/gpu/mali-r54/SOURCE.md`。

驱动、手机现有的 `libGLES_mali.so` 和 `mali_csffw.bin` 均对应 r54p1 / UK 1.38。
构建使用 MT6895 的原始配置片段，包含 MTK 电源回调、GED 调频、内存跟踪和诊断接口。
MGM、受保护内存分配器也来自同一份源码，使用相同的公共 ABI 头文件。

先完成内核及 vendor 模块构建，再运行：

```bash
CLANG=<llvm-22 根> bash scripts/build-gpu.sh
```

脚本将 `ged.ko`、`mtk_mdpm.ko`、`mtk_qos.ko`、`mali_kbase.ko`、
`mali_mgm.ko`、`mali_prot_alloc.ko` 收集到 `out/vb-modules/`。
GPUFREQ wrapper 和 MT6895 平台模块也由此脚本重编并收集。
其余 GPUEB、SSPM、PBM 等依赖来自同一内核的完整 vendor 构建。
外部模块的配置同时以 make 变量和 C 预处理定义传入。
Mali 与支持模块使用当前内核和 vendor 的 Module.symvers，缺少导出符号时构建失败。

`xaga-gpu-stage.names` 给出 Android 启动时的 GPU 模块顺序。
测试镜像沿用已验证的内核、ISEE 解密及朋友版 DTB/DTBO/ramdisk 布局，
recovery 维持原先的 163 个模块，GPU 模块只追加到 Android 列表。

本地编译和符号校验不能代替真机验证。
仍需通过新镜像启动，确认 GED/Mali 绑定、`/dev/mali0`、固件加载和 SurfaceFlinger。

## xaga 原有 GPUEB 固件的协议兼容

真机日志显示 GPUFREQ 的共享状态和 OPP 数均为 0，GED 随后延迟探测，
重试时 `/proc/ged` 已注册，最终阻止 Mali 绑定。
手机 GPUEB 固件继续使用原有 5.10 / r32 协议。
`gpufreq_xaga_legacy.c` 将这份协议转换到 6.12 GPUFREQ API：

- 32 字节无 magic 的 IPI 帧，以及重新映射的指令和限频器编号。
- 0x400 字节状态区加独立 debug 区，读取旧状态、工作表及 signed 表。
- 内核中的新格式 shadow 状态与实时状态读取，PDCA 使用 AP 平台回调。
- 校验 ACK、OPP 数和数组边界，未支持的新固件命令返回错误。

仅在根节点带 `xaga,dt-ver` 的 MT6895 设备树上启用。
GED 在创建 proc/sysfs 入口前等待非零 OPP 表，避免这条延迟重试路径遗留入口。
Mali r54p1 / UK 1.38、CSF、MTK 平台代码及手机现有固件保持原实现。

协议布局参考：
https://github.com/XagaForge/android_kernel_xiaomi_mt6895/tree/HEAD/drivers/gpu/mediatek/gpufreq/v2/include

可在主机上运行模拟旧 GPUEB 的协议测试：

```bash
python3 tests/test-gpufreq-xaga-legacy.py
```

模拟测试覆盖协议和失败路径；新镜像还需要真机确认 OPP 数据、GPU 上电和固件启动。

## 第二轮真机结果及后续修正

旧协议兼容实测成功：GPU/STACK 的 working OPP 数为 6/40，signed OPP 数为 6/42，
GED 完成绑定；Mali 识别 GPU 并成功初始化 CSF 固件。

随后定位到两处独立问题并修正：

- 可选带宽统计缺少 GPU QoS 共享区，返回 -1 覆盖了核心 probe 的成功值。
  保持核心初始化返回值，让 Mali 完成设备绑定。
- 手机 `libgralloc_extra.so` 的 `ge_alloc` 反汇编明确发送 18 个区域。
  GED 的 gralloc_extra 区域数恢复为 18，匹配现有用户态；Mali UK ABI 仍为 1.38。

上述修正已编译，新的真机效果仍待刷入验证。

## 显示 ioctl 的 5.10 用户态兼容

v2 真机已经确认 Mali 与 GED 均绑定，gpuinfo 可读，gralloc_extra 的区域数错误消失。
当前 HWC 在 setupHwcLayers 崩溃，内核先报 `invalid layer num -1`。
手机 HWC 的 queryValidLayer 反汇编确认使用 ioctl `0xc0806445`，
即 128 字节的旧版 layering 头；旧图层为 60 字节，6.12 还改变了 MML 数据布局和模式编号。

显示驱动为 xaga 这一个旧 ioctl 增加转换入口：将三显示头、图层数组及 MML
转换为内核原有结构，调用原生 layering 算法，再转换回用户态。
6.12 原生 ioctl 继续走原入口。DRM_AUTH / DRM_RENDER_ALLOW 权限检查保留。
构建符号表也按 CONFIG_MTK_MMPROFILE_SUPPORT 选择 src/dummy 实现，避免错误的导入 CRC。

```bash
python3 tests/test-xaga-layering-abi.py
CLANG=<llvm-22 根> bash scripts/build-vendor-one.sh drivers/gpu/drm/mediatek/mediatek_v2
```

该协议测试运行实际转换和分发代码，覆盖双图层步长、MML、回传、错误路径及释放。
v3 真机中 HWC、SurfaceFlinger 保持运行，系统到达 `sys.boot_completed=1`，
但屏幕只有背光。短时启用 DRM atomic 日志后，确认 HWC 的 atomic 提交反复
返回 EINVAL：`AB24` 携带的 modifier `0x0a00000000000001` 未在 plane 上声明。

## xaga 旧 HWC 的 framebuffer modifier

手机 HWC 的 `DrmModeResource::addFb` 反汇编确认其使用私有 vendor byte 0x0a，
低两位分别为 premultiplied 和 secure；OVL 与 framebuffer 代码已处理这两位。
6.12 的 `drm_universal_plane_init` 将 NULL modifier 列表默认为仅支持 LINEAR，
所以 framebuffer 虽创建成功，atomic 校验仍拒绝显示。

`mtk_drm_plane.c` 仅在带 `xaga,dt-ver` 的 MT6895 上声明这四种旧标记组合，
同时保留 LINEAR。没有更改 DRM 核心校验，其他板子的列表保持原样。
0x0a 与上游 AMLOGIC 命名空间重叠，因此不修改公共 fourcc 头。

```bash
python3 tests/test-xaga-plane-modifiers.py
```

测试运行实际 `drm_plane_has_format` 和驱动列表/板级选择代码，复现原拒绝，
确认 xaga 接受已实现的组合，并继续拒绝未知格式、modifier 和其他板级组合。
v4 真机已确认 HWC atomic 提交连续成功，可显示锁屏/桌面，boot_completed=1。
这次在暂时挂起 eSE 服务后完成启动，单独恢复 vendor.secure_element 后整机
再次卡住。后续 eSE / NFC 发布遗漏的排查见 scripts/nfc/README.md。

本次还临时挂起两个 eSE 服务做对照，系统得以完成启动；逐个恢复后，eSE SPI
通信成功且系统继续运行。因此暂不认定 eSE 为重启根因，镜像未屏蔽任何 eSE 服务。

## xaga 旧版 PQ HAL（v6）

v5 实机的 PQ HAL 四线程（tile-init/comp-config/AAL/HDR）持续调用
0xc1d05700/01、0xc1c05702/03，被 native ioctl 分发表返回 ENOTTY。
四线程共占用约 255% CPU；strace 对单个 comp-config 线程在一秒内捕获上万次失败。

MML 驱动现在仅在 MT6895 且根节点有 xaga,dt-ver 时识别这四个旧命令。
转换 464/448 字节任务、288 字节帧信息、68 字节 PQ 参数以及旧结果前缀，
不向旧用户缓冲区写入 size_info / FG / 扩展视频元数据；新 ioctl 和其他板卡路径保留。
旧结果 padding 中的新 clarity/DC 标志显式清零。

验证：tests/test-xaga-pq-abi.py 使用紧贴不可访问页的旧缓冲区检查输入/输出边界、
结果指针、参数步长、板卡限制和 native 分发；原 layering 测试也通过。
Clang 22 编译及实际打包模块符号和 CRC 检查通过。
v6 实机四线程均阻塞于 wait_next_sub_task，无 PQ 重试日志；用户确认显示、触摸正常且明显流畅。
