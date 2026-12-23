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
