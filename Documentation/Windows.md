# Windows + iPhone 安装 LIQUID

仅需 iOS 26 或更高版本的 iPhone、Windows 电脑、数据线、Wi-Fi 和普通 Apple 账户。两条路线任选一条。无需付费开发者会员，不需要在 Windows 编译项目。

## 1 · 取得设备包

1. 下载 [Liquid-unsigned.ipa](https://raw.githubusercontent.com/reikaa0721/LIQUID-A-Study-in-Matter/main/Downloads/Liquid-unsigned.ipa) 和 [SHA256SUMS](https://raw.githubusercontent.com/reikaa0721/LIQUID-A-Study-in-Matter/main/Downloads/SHA256SUMS)，保存在同一目录。如果校验文件在浏览器里显示为文字，请另存为 SHA256SUMS，不加 .txt 后缀。
2. 也可登录 GitHub，打开 [LIQUID 构建记录](https://github.com/reikaa0721/LIQUID-A-Study-in-Matter/actions/runs/51250195009)，下载 **LIQUID-iPhone-macos-26-intel** 压缩包并在 Windows 右键“全部解压”。保留里面的 IPA 原样。源码 ZIP 和 Simulator 附件都不能安装。
3. 在保存两个文件的文件夹里打开 PowerShell，执行下列命令。结果为 True 才继续。若为 False，重新下载该次构建的压缩包。

```powershell
$actual = (Get-FileHash -Algorithm SHA256 -LiteralPath .\Liquid-unsigned.ipa).Hash
$expected = ((Get-Content -LiteralPath .\SHA256SUMS -Raw).Trim() -split '\s+')[0]
$actual -eq $expected
```

4. 通过 iCloud 云盘或局域网文件共享将 IPA 保存到 iPhone 的“文件”中。也可以在 iPhone 的 Safari 登录 GitHub 下载同一 ZIP 并点一下解压。

## 2A · 使用 AltStore Classic

1. 按 [AltStore 官方 Windows 指南](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) 安装 Microsoft Store 中的 iTunes 和官网的 AltServer。以管理员身份启动 AltServer，允许专用网络访问。
2. 用数据线连接并解锁 iPhone，点“信任”。在 iTunes 登录，打开设备摘要，勾选“通过 Wi-Fi 同步此 iPhone”并应用。
3. 右下角托盘打开 AltServer，选 Install AltStore，再选自己的设备，使用 Apple 账户完成签名。使用的是 Classic 版本。
4. 在手机上完成下方的信任和开发者模式步骤。保持电脑运行 AltServer，两台设备连同一 Wi-Fi。打开 AltStore，进入 My Apps，按 +，选择 Liquid-unsigned.ipa。若电脑无法被发现，保持 USB 连接并检查专用网络防火墙权限。
5. 免费签名通常 7 天到期。到期前保持 AltServer 在线，在 My Apps 中选 Refresh All，连同 AltStore 一起刷新。

## 2B · 使用 SideStore

1. 按 [SideStore 准备指南](https://docs.sidestore.io/docs/installation/prerequisites) 在 Windows 安装 iTunes 和 iloader，在 iPhone 从 App Store 安装 LocalDevVPN。该路线的 iloader 不支持 32 位 Windows 或 Windows 10 ARM。
2. 用 USB 连接并信任电脑。在 iloader 登录 Apple 账户，选择自己的 iPhone，点击 Install SideStore (Stable)。参照 [官方安装指南](https://docs.sidestore.io/docs/installation/install) 完成配置。
3. 完成下方的信任和开发者模式步骤。手机连接 Wi-Fi 并打开 LocalDevVPN。打开 SideStore，登录同一个 Apple 账户。在 My Apps 中点击 SideStore 旁的剩余天数，完成首次刷新。
4. 在 My Apps 按 +，选择 Liquid-unsigned.ipa。此后通常只需手机连 Wi-Fi 并开启 LocalDevVPN，即可在有效期内刷新 SideStore 和 LIQUID。

## 3 · iOS 信任和开发者模式

首次安装签名工具后，在“设置 → 通用 → VPN 与设备管理”中选择自己 Apple 账户对应的开发者应用，按提示允许并重新启动。然后进入“设置 → 隐私与安全性 → 开发者模式”，打开并重启，解锁后确认。若没有该选项，先确认签名工具已成功安装。只信任自己的开发者身份。

如果提示应用数量超限，停用不需要的个人签名应用再试。免费账户通常允许同一设备同时启用三个这类应用，签名工具本身也占用名额。不需要将 Apple 密码、验证码或设备配对文件发给他人或上传到仓库。
