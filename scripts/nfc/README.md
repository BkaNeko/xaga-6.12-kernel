# xaga NXP NFC / eSE first-stage modules

v4 真机在临时挂起两个 eSE 服务时可显示锁屏/桌面，boot_completed=1，
HWC 的 atomic 提交连续成功。单独恢复 vendor.secure_element 后再次整机卡住。

syscall 跟踪确认该服务两次打开 /dev/p73 均返回 ENOENT，随后首次
TEE_IOC_INVOKE 没有返回。TA 的 OPEN_SESSION 已成功。现有 p73 驱动
实现 ENBLE_SPI_CLK / DISABLE_SPI_CLK，并调用 MTK SPI 时钟接口；
nxp_i2c 提供其导入的 nfc_ese_pwr 等符号。

朋友版配套 DTBO 包含 spi1 下的 nxp,p61，以及 I2C 下的 qcom,nq-nci，
与这两个驱动及 pinctrl 属性匹配。此前配置已启用两模块，但镜像的
modules.load 没有包含它们。因此把两模块加入第一阶段，保留原设备树、
TEE 固件和解密代码。先加载 nxp_i2c，再加载 p73。

p73 原先把 qcom,nq-nci 当作 I2C 设备名查找，但实际设备名为 N-0028。
现在按 DT compatible 匹配，控制器缺失或未绑定时返回 ENODEV，避免
后续供电操作使用空指针；remove 时释放缓存的设备引用。

```sh
CLANG=<LLVM22 根目录> bash scripts/build-nfc.sh
python3 tests/test-xaga-p73-open.py
```

手工制作朋友版布局镜像时，还需把本目录的 xaga-nfc-stage.names 追加到
Android 的 modules.load，并重新生成 modules.dep，不能只拷贝 ko 文件。
常规分层打包已通过两个 first-stage 白名单固定这两模块。

v5 真机验证通过：两模块在约 2.4 秒加载，/dev/p73 与 /dev/nq-nci 的
属主及 nfc_device 标签正确。约 56.9 秒记录到 SPI 时钟开关 ioctl 和
eSE 的 SEND/RECV、会话关闭成功；boot_completed=1，运行超过两分钟，
两个 eSE 服务均保持运行，没有挂起任何服务。用户确认画面和触摸正常。

本次启动锁死由缺失的 NFC/eSE 发布链触发；保留服务后已跨过原故障点。
没有禁用 eSE，也没有改动用户数据。
