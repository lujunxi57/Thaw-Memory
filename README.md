<img align="right" width="88" alt="Thaw 应用图标" src="Thaw/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" />

# Thaw for macOS 15

专为 **macOS 15 Sequoia** 优化的开源菜单栏管理器。基于 [Thaw 2.2.0-rc（c01fd99）](https://github.com/thaw-app/Thaw/commit/c01fd99)，适配 Apple Silicon、外接显示器和 MacBook 刘海屏。

**[下载 DMG](https://github.com/lujunxi57/Thaw-Memory/releases)** · [从源码构建](#从源码构建) · [GPL-3.0](LICENSE)

## 重启应用，图标回到原位

**Token Monitor** 这样的 Electron 应用重启时会重新注册菜单栏窗口。macOS 可能把图标放到图标区最左端，菜单栏管理器也可能把这次错位当作手动调整，覆盖原布局。Thaw 会记住它的邻居，例如左侧的 **Stats CPU** 和右侧的 **QQ / 微信**，在图标重新出现后把它移回原来的相对位置。

`SavedOrderGate` 阻止暂态错位写入已保存顺序。跨分区移动前会二次确认，恢复时还会按需重新定位离屏分隔符。

在 macOS 15.8.1 的三次实测中，图标注册后 **2.05–3.92 秒**归位，三次均保留原有记录。

![Token Monitor 重启后位于图标区最左侧，随后自动回到 Stats CPU 右侧](docs/assets/token-monitor-order-restore.png)

## 一套布局，两种展开方式

| 外接宽屏 | MacBook 刘海屏 |
| --- | --- |
| 在主菜单栏原地展开，沿用默认间距，保留应用菜单。 | 紧凑的 **Thaw Bar** 以原生像素显示「隐藏项 + 被刘海挡住的常驻项」，自动去重。「永久隐藏」单独展开。 |

开启「布局 → 根据菜单栏空间自动展开」即可按屏切换呈现方式。两块屏幕共享同一份 `savedSectionOrder`，刘海遮挡识别只读，打开 Thaw Bar 时立即从另一块屏幕重抓被挡图标。

![外接显示器在原菜单栏展开，MacBook 刘海屏以原生分辨率显示悬浮 Thaw Bar](docs/assets/dual-display-thaw-bar.png)

点按被挡图标时，Thaw 会避开控制中心的 `BentoBox`，将图标临时移到刘海右侧的可见槽位并打开菜单，关闭后自动归位。这也修复了 macOS 15 上 `teleport` / `parkedTeleport` 误报 `staleDestination` 导致的点击失败。

## 安装

1. 在本仓库的 [GitHub Releases](https://github.com/lujunxi57/Thaw-Memory/releases) 下载 Apple Silicon `.dmg`，把 **Thaw.app** 拖入「应用程序」。
2. 此安装包使用本地 Ad-hoc 签名。首次打开前，在终端运行以下命令。
   ```bash
   xattr -cr /Applications/Thaw.app
   ```
3. 打开 Thaw，在「系统设置 → 隐私与安全性」授予 **辅助功能** 和 **屏幕录制** 权限。此分支的更新在本仓库 Releases 发布。

## 从源码构建

使用 **Xcode 16.3**（macOS 15.4 SDK）。在仓库根目录执行：

```bash
xcodebuild -project Thaw.xcodeproj -scheme Thaw -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath ./build \
  -disableAutomaticPackageResolution ARCHS=arm64 \
  DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=- build

codesign --force --sign - --options runtime \
  --entitlements scripts/LocalSigning.entitlements \
  ./build/Build/Products/Release/Thaw.app
```

感谢 [Thaw](https://github.com/thaw-app/Thaw) 作者 Toni Förster、[Ice](https://github.com/jordanbaird/Ice) 作者 Jordan Baird，以及所有[贡献者](CREDITS.md)。本分支沿用 [GPL-3.0](LICENSE)。
