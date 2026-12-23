# LIQUID — A Study in Matter

为 iOS 26 及以上 iPhone 设计的实时物质实验。竖屏，离线，无账号，无第三方运行时依赖。

|Crystal|Mercury|Prism|Phantom|
|---|---|---|---|
|![Crystal](Documentation/Simulator/Crystal.png)|![Mercury](Documentation/Simulator/Mercury.png)|![Prism](Documentation/Simulator/Prism.png)|![Phantom](Documentation/Simulator/Phantom.png)|

上图为 GitHub Actions 上的 iPhone 17 Pro 模拟器实测截图。为降低无显示器环境的负载，模拟器版本将 Metal 画布宽度限制在 360 像素，原生控件使用屏幕分辨率。设备版根据屏幕、帧间隔与热状态调节画布。

[下载 iPhone 版 Build 2](https://raw.githubusercontent.com/reikaa0721/LIQUID-A-Study-in-Matter/ef982bd3e3012fe4caebfbf41747e4cc0397ec28/Downloads/Liquid-unsigned.ipa) · [Windows 个人签名](Documentation/Windows.md) · [测试记录](Documentation/Tests.md)

## 开始实验

- 倾斜改变重力方向，轻晃施加惯性冲量。拖住液体移动，两指反向牵引分离。触摸画布唤醒控制栏。
- 左下角切换材质。Crystal 用清透折射，Mercury 加强镜面反射和内聚力，Prism 叠加薄膜干涉，Phantom 使用内部光流。切换保留当前粒子位置与动量。
- 滑杆按钮调整重力、黏度、表面张力、光照和触摸强度。百分比相对材质默认值，求解器对极端参数限幅。
- 右上角菜单切换深浅环境、声音和触觉，或重置液滴。相机折射默认关闭，需授权后置相机。当前帧仅在内存中参与着色，不录像或上传。
- 月亮按钮进入 Reverie。双引力中心缓慢牵拉液滴，合成音由不同音高的长包络叠加。可继续触摸，双击画布退出。环境音遵循系统静音设置。

## 下载和签名

**[Windows 和 iPhone 安装指南](Documentation/Windows.md)** · SideStore 与 AltStore Classic 二选一，包含 PowerShell 文件校验。

[直接下载 Liquid-unsigned.ipa](https://raw.githubusercontent.com/reikaa0721/LIQUID-A-Study-in-Matter/main/Downloads/Liquid-unsigned.ipa) · [SHA256SUMS](Downloads/SHA256SUMS) · [GitHub Actions 产物](https://github.com/reikaa0721/LIQUID-A-Study-in-Matter/actions/runs/51253369433/artifacts/17630370102)

**Liquid-unsigned.ipa 需要个人签名。** 可使用电脑上的 [AltServer](https://altstore.io/) 给自己的 iPhone 安装 AltStore Classic，再将 IPA 传至手机，在 My Apps 中按 + 选择文件并完成个人签名。按 iOS 提示启用开发者模式并信任自己的开发者证书。免费个人签名通常有效 7 天，到期前刷新。请只在可信设备和工具上使用 Apple 账号，无需把证书或密码提交到此仓库。

也可在 Mac 安装 Xcode 26.3、iOS SDK、Metal Toolchain 和 XcodeGen，连接手机后执行以下命令。

```sh
brew install xcodegen
xcodebuild -downloadComponent MetalToolchain
xcodegen generate
open Liquid.xcodeproj
```

在 Liquid target 的 Signing & Capabilities 选择自己的 Personal Team，改为唯一的 Bundle Identifier，勾选自动签名，选择手机并运行。若只需要未签名包，执行 `bash Scripts/package.sh`，生成文件位于 build/。工程配置以 project.yml 为准，重新生成工程会覆盖 Xcode 中的手动修改。

## 技术与测试

- Core 使用 Swift 实现二维弱可压缩粒子系统，固定 120 Hz 子步、网格邻域搜索、成对压力与黏性冲量、自由边界内聚力。折射厚度来自密度估计，没有进行三维体积求解。
- Metal 将粒子核和斜率累加到半浮点纹理，重建法线并计算反射、折射、菲涅尔项、色散和光照。根据帧间隔、低电量模式和热状态调整分辨率与目标刷新率。
- `swift test -c release` 可在 Linux 或 macOS 运行。安装 Python 的 moderngl、numpy、Pillow 并提供 EGL 和 swiftc 后，运行 `python3 Tools/Preview/preview.py materials.png` 复现材质图。
- macOS 上先构建设备包，再运行 `bash Scripts/simulator.sh`。脚本选用两种不同大小的 iPhone，截图和包含测试附件的 xcresult 位于 build/。
- [测试记录](Documentation/Tests.md) 说明已验证的范围和待验证事项。
