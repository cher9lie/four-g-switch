## 修复 Mac 切换卡住的问题

之前，模块可能已经切回 Windows，菜单栏却一直显示“正在切换”。新版在 USB 重连期间复用 libusb 上下文，避免设备接入与关闭操作互相等待。程序仍会核对 USB 模式和自动联网设置，确认后才提示可以拔下网卡。

在 Intel Mac（macOS 15.8.4）上使用第一代 DJI 4G 模块完成双向切换及菜单栏手动测试。Apple Silicon 和 Windows ARM64 仍待实体模块验证。

## 新图标与下载

Mac 和 Windows 应用已内置新图标。也可单独下载 FourGSwitch.png、FourGSwitch.icns 或 FourGSwitch.ico。SHA256SUMS.txt 包含安装包与图标的校验值。

- Mac M 系列请选择 macos-arm64，Intel 请选择 macos-x86_64。退出旧版后打开 DMG，将应用拖入“应用程序”。
- Windows Intel / AMD 请选择 win-x64，ARM 设备请选择 win-arm64。解压后运行 FourGSwitch.exe。Windows 设备控制逻辑未变。

本版为公开测试版。Mac 采用临时签名，未经 Apple 公证。Windows 需另备适配设备的驱动。切换前请退出 DJOneHub，切换期间请保持 USB 连接。
