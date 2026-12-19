<img align="right" width="84" alt="Thaw 图标" src="Thaw/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" />

# Thaw-Memory

基于 [Thaw 2.2.0-rc](https://github.com/thaw-app/Thaw/commit/c01fd99) 维护的 **macOS 15 Sequoia** 分支（Apple Silicon）。

日常在 macOS 15 上双屏使用原版 Thaw 时，最常遇到三个痛点：**部分应用重启后图标位置乱跑、外接屏和刘海屏布局互相打架、以及被刘海挡住的图标点不开**。这个分支就是冲着这三件事改的。

**[下载安装包 (DMG)](https://github.com/lujunxi57/Thaw-Memory/releases)** · [从源码构建](#从源码构建) · [GPL-3.0](LICENSE)

---

## 图标顺序强记忆：重启也不乱跑

像 **Token Monitor** 这类 Electron 或启动后重新注册状态栏窗口的应用，每次重启都不会被 macOS 记住位置，经常直接被甩到最左侧；更麻烦的是，不少菜单栏工具会把这次错位当成“你刚手动拖过”，反手把原顺序覆盖掉。

Thaw-Memory 会记住每个图标原本的左右邻居，并拦截重启瞬间的异常写回。等应用图标重新出现后，自动把它拉回原位（如下图回到 **Stats CPU** 右侧），原有的分区和顺序记录保持不变。

> macOS 15.8.1 连续 3 次重启 Token Monitor 实测：图标重新注册后 **2.05–3.92 秒**自动归位，3 次均未破坏原顺序。

![Token Monitor 重启后被放到最左侧，随后自动回到 Stats CPU 右侧](docs/assets/token-monitor-order-restore.png)

## 多屏自适应 & 刘海屏优化

外接大屏和 MacBook 内建刘海屏共用同一套布局顺序，在设置里开启 **布局 → 根据菜单栏空间自动展开** 后，按屏幕各自展示：

| 外接宽屏 | MacBook 刘海屏 |
| --- | --- |
| 在原菜单栏直接展开，默认图标间距，不挡左侧应用菜单。 | 弹出 1:1 清晰度的 **Thaw Bar**，仅显示「普通隐藏项 + 被刘海遮住的常驻项」（自动去重）；「始终隐藏」单独触发，不混显。 |

- **不破坏共享顺序**：刘海屏只检测当前哪些常驻项被挡住，不会为了迁就窄屏去改写外接屏排好的布局；打开 Thaw Bar 时直接从另一块屏实时抓图标，避免模糊或空白。
- **被挡图标正常可点**：点击刘海后的图标时，会自动避开系统控制中心，把它临时挪到刘海右侧可见位置打开菜单，关闭后送回原位——同时修掉了原版在 macOS 15 上拖拽校验误判导致「图标移出来了却点不开菜单」的问题。
- **编辑器与「始终隐藏」细节修复**：补齐了布局编辑器里离屏项的真实图标预览，修复了连续拖动被误拦、以及移入「始终隐藏」后重启丢记忆的问题。

![外接宽屏原地展开，MacBook 刘海屏显示 1:1 悬浮 Thaw Bar](docs/assets/dual-display-thaw-bar.png)

## 安装与使用

1. 前往 [Releases](https://github.com/lujunxi57/Thaw-Memory/releases) 下载最新的 Apple Silicon `.dmg`，将 **Thaw.app** 拖入「应用程序」。
2. 安装包采用本地 Ad-hoc 签名，首次打开前需在终端清除隔离属性：
   ```bash
   xattr -cr /Applications/Thaw.app
   ```
3. 启动后，在 **系统设置 → 隐私与安全性** 中授予 **辅助功能** 和 **屏幕录制** 权限即可。

## 从源码构建

环境要求：**Xcode 16.3**（macOS 15.4 SDK），在仓库根目录执行：

```bash
xcodebuild -project Thaw.xcodeproj -scheme Thaw -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath ./build \
  -disableAutomaticPackageResolution ARCHS=arm64 \
  DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=- build

codesign --force --sign - --options runtime \
  --entitlements scripts/LocalSigning.entitlements \
  ./build/Build/Products/Release/Thaw.app
```

---

本项目基于 [Thaw](https://github.com/thaw-app/Thaw)（Toni Förster）与 [Ice](https://github.com/jordanbaird/Ice)（Jordan Baird）二次开发，感谢原作者及所有[贡献者](CREDITS.md)，继续遵循 [GPL-3.0](LICENSE) 协议开源。
