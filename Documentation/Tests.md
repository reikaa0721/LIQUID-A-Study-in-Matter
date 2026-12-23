# 验证记录

## Linux x86_64 · Swift 6.0.3

| 实际执行 | 结果 |
|---|---|
| swift test -c release | 5 项 XCTest 通过，0 失败 |
| swift test --filter FluidTests | Debug 下 4 项流体测试通过 |
| swiftc -frontend -parse App/*.swift Core/*.swift UITests/*.swift | 语法检查通过，未加载 Apple SDK |
| python3 Tools/Preview/preview.py | 720 × 1560 每格，8 组输出均有限且非空 |
| 多分辨率离屏回归 | 750 × 1334、1179 × 2556、1320 × 2868 各 8 组均通过相同检查 |

测试覆盖 60 与 120 Hz 一致性、拖拽动量传递、墙面碰撞衰减、异常输入与宽高比变化。Reverie 连续演化 3,600 帧，每秒检查质量和位置边界，并检查质心位移。测试用高度与宽度比包括 1.78、2.16、2.18，以及 0.5 和 5 两个边界值。

离屏评审使用实际 Swift 粒子位置及由 Metal 源码转换的 GLSL 片元程序，不包含摄像头或 iOS UI。第一轮发现高光带有噪点，浅色场景下边缘偏淡。第二轮使用解析核斜率和更深的边缘衰减，再次检查四种材质及两种光照。

## Apple 平台

构建与测试日志以 [Actions](https://github.com/reikaa0721/LIQUID-A-Study-in-Matter/actions/workflows/ios.yml) 的实际步骤为准。工作区没有连接 iPhone。需在真机验证高刷新率、长时间热负载、运动传感器、相机权限与预览、触觉和音频路由，60/120 FPS 均为目标值。

## Build 2 · iPhone 设备包

[实际构建日志](https://github.com/reikaa0721/LIQUID-A-Study-in-Matter/actions/runs/51253369433/job/158317870860) 对应提交 e90c30f。GitHub 标准 macOS 26 Intel 主机使用 Xcode 26.3 和 iPhoneOS 26.2 SDK 编译 Swift、Metal 与应用资源。设备包构建、完整性检查、上传、5 项 XCTest 全部通过。该任务随后因 UI 测试失败而整体标红。

- 归档内包含 Payload/Liquid.app、arm64 Mach-O、default.metallib 与 Assets.car。最低 iOS 26.0，设备族 1，版本 1.0 (2)。
- IPA 无签名，下载到 Linux 后再次通过 unzip -tq、SHA-256、可执行文件架构和 plist 检查。仓库固定版本链接也已重新下载校验。
- SHA-256 为 `52e6f7629e9469f06f8a6d6e584fa92de569e4b36c497ff885d057af2e4568de`。

## 模拟器回归

第一轮在两台云端主机上分别遇到启动超时疑点、控件自动隐藏干扰 UI 测试的问题。检查录屏还发现画面持续降采样。第二版设备渲染比例改用屏幕特征值，避免尺寸变化反馈到下一帧。模拟器改为 360 像素渲染宽度、15 FPS 目标，跳过声音及触觉初始化，自动化期间禁用闲置隐藏。模拟器测试不覆盖设备版的动态分辨率或声音、触觉路径。

Build 2 在 iPhone 17 Pro 模拟器执行拖拽和四种材质切换，已逐张检查 [原始截图](Simulator)。画面保持清晰。随后实验室按钮点击后未找到 panel.done，未执行本轮的 Reverie 检查。另一台宿主机未获分配。

## 独立场景复测

[复测日志](https://github.com/reikaa0721/LIQUID-A-Study-in-Matter/actions/runs/51258143794/job/158333497196) 对应 5917a16。此轮只修改了 UI 测试及运行时限，应用代码与交付包相同。已将实验面板、材质、Reverie 设计为三个独立的测试。设备编译、打包、5 项 XCTest 和模拟器测试目标编译成功。模拟器在启动交互测试之前达到任务时限，日志最后记录了 simctl 进程清理。另一个免费 macOS 主机在排队后未获分配。

尚未通过验收的项目包括实验面板关闭和调整、Reverie 双击退出、Max 机型适配、真实设备签名安装及硬件交互。尚无证据区分面板操作失败是应用问题还是自动化环境问题。Windows 安装步骤参照两款工具的官方文档整理，本次没有使用用户 Apple 账户。
