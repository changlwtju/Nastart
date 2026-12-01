# 播放器基础功能第 5 件 — 视频手势与画面比例 · 代码实现与离线验证

2026-11-29 · 负责：Antigravity（Codex 角色） · 需求基线：[PLAYER-BASICS-BREAKDOWN.md](../../../project/PLAYER-BASICS-BREAKDOWN.md)

## 实现内容

1. **视频交互与画面比例策略（[VideoPlayerInteractionPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/VideoPlayerInteractionPolicy.swift)）**
   - `VideoPictureMode` 统一三档画面比例：`fit`（适应，`resizeAspect` / `.scaleAspectFit`）、`fill`（填充，`resizeAspectFill` / `.scaleAspectFill`）、`stretch`（拉伸，`resize` / `.scaleToFill`），并提供向后兼容扩展保持已有 `fillsScreen` 接口与 tvOS 调用不破损。
   - `VideoDoubleTapZone` 与 `VideoPlayerGesturePolicy.doubleTapZone(at:playerWidth:)`：将播放器宽度对半划分，左半屏双击快退 10 秒、右半屏双击快进 10 秒，连续同侧双击在 `0.9s` 窗口内累加 HUD 提示与目标时间。
   - `VideoPlayerGesturePolicy.panMode(startX:translation:playerWidth:)` 与 `clampedLevel(...)`：横向滑动定位时间；纵向滑动按起点横坐标分左右半屏——左半屏调亮度、右半屏调系统音量，共用归一化夹紧计算。
   - `VideoPlayerGesturePolicy.allowsDragStart(...)`：屏蔽顶部/底部 24pt 系统边缘手势区，并在控制栏可见时自动排除实际测量的顶部与底部控制栏区域，防止手势与按钮或进度条滑动冲突。
2. **KSPlayer / Subtitle / AVPlayer 三端比例兼容（兼顾 iPhone / iPad / tvOS）**
   - [SubtitleViewportGeometry.swift](../../../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/Subtitle/SubtitleViewportGeometry.swift) 与 [KSVideoPlayerView.swift](../../../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/SwiftUI/KSVideoPlayerView.swift)：新增 `SubtitlePictureMode`（`fit` / `fill` / `stretch`），`.stretch` 返回满屏 `viewport` 矩形以保持外挂字幕与位图字幕（`SubtitleBitmapLayer`）非等比拉伸对齐；保留原有 `fillsScreen: Bool` 重载与默认参数，保证 `tvos/NastartTV` 零破坏。
   - [KSVideoPlayer.swift](../../../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/AVPlayer/KSVideoPlayer.swift)：`KSVideoPlayer.Coordinator` 新增 `@Published public var videoContentMode: UIViewContentMode`，与 `isScaleAspectFill` 双向同步，并在 `makeView` 创建或复用 `KSPlayerLayer` 时立即应用。
   - [GreenfieldKSPlayerRenderer.swift](../../../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift) 与 [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)：`GreenfieldPlaybackControls` 升级为 `pictureMode: VideoPictureMode`；`AVPlayerLayer.videoGravity` 按 `controls.pictureMode.avVideoGravity` 切换适应/填充/拉伸。
3. **内置视频播放器手势、音量调节、HUD 与设置面板（[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)）**
   - `SharedBuiltInPlayerView` 使用 `SpatialTapGesture(count: 2).exclusively(before: SpatialTapGesture(count: 1))` 实现单击显隐控制栏、双击左右半屏快退/快进 10 秒，并显示左右侧跳转 HUD（`-10s` / `+10s` 累加）。
   - 接入 `PlaybackSystemVolumeBridge`（1x1 无交互透明 `MPVolumeView` + `AVAudioSession.sharedInstance().outputVolume` 初始读数），右半屏上下滑动同步调节系统音量并展示中心百分比 HUD；横向拖动新增实时时间预览 HUD。
   - `settingsPanel` 画面比例分段选择器由「适应/填充」升级为「适应 / 填充 / 拉伸」三选切换与对应说明文案；横屏/宽屏模式在底部工具栏同步提供一键循环切换按钮（iPhone 窄竖屏保留更多栏位以免挤压传输按钮）。
   - 更新中英文词条（[zh-Hans Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)、[en Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)）。

## 离线测试与四端真机安装、实测验证

| 项目 | 验证结果 |
| --- | --- |
| `iPhone 17e` 模拟器（iOS 27.0，Xcode 27.2） | `VideoPlayerGestureAndPictureTests`（4/4，含 `fill -> stretch` 切换回归）、`MiniPlayerTests`（10/10）、`MediaPlaybackQueueTests`、`AudioLyricsTests` 与 `PlaybackNextCoreTests/testSubtitleViewportTracksPortraitLandscapeAndFill` 合计 **49/49 通过，0 失败** |
| `iPad (A16)` 模拟器（Xcode 27.2） | `VideoPlayerGestureAndPictureTests`（4/4）与 `testSubtitleViewportTracksPortraitLandscapeAndFill`（1/1）**5/5 通过** |
| iOS 真机签名 Debug 构建（Xcode 26.6，覆盖 iPhone 13 / iPad A16 / iPhone 18） | `~/Library/Logs/Nastart-Piece5-20261129/DeviceDerivedData/Build/Products/Debug-iphoneos/Nastart.app` (`BUILD SUCCEEDED`，`codesign --verify --deep --strict` 通过；`Nastart` SHA-256 `15daf88be65a3138d086a586ee137c5c388af6ace2a1c69ba10adbe02d1f11a1`，`Nastart.debug.dylib` SHA-256 `bfd6a76beedc7642647a09778e4108c6c4b935046cd41c1b0ab10600bf7b853d`；Profile `7e652294-a74e-435a-872b-a50ec7e671b7` 至 `2026-12-02`) |
| tvOS 真机签名 Debug 构建（Xcode 27.2，Apple TV `AppleTV14,1`） | `~/Library/Logs/NastartTV-20261129/DerivedData/Build/Products/Debug-appletvos/NastartTV.app` (`BUILD SUCCEEDED`，`codesign --verify --deep --strict` 通过；`NastartTV` SHA-256 `2f4c7e401cdb236845dd00a8dc9c01c5b350b0a76115b0c57b12d127a345dc58`，`NastartTV.debug.dylib` SHA-256 `1582ec1c5ac57848af1cc4be4da399a66b593f454356c193711e5b9498facf2d`；Profile `250ea825-e981-4d73-b64a-c3c8d19c49fe` 至 `2026-12-02`) |
| iPhone 13（`00008110-001E543122E0401E`，iOS 16.3.1，USB） | 已保留数据安装 `15daf88b…`；经 WDA `8168` 实播 NAS `-214394167985113968.MP4` 验证：右半屏双击 `+10s`、左半屏双击 `-10s`、左滑亮度 HUD（`48%`）、右滑音量 HUD（`53%`）、横向进度拖放、锁定/解锁控制栏，以及更多设置与横屏底部按钮「适应 / 填充 / 拉伸」三档切换（实屏截图复核并修复首版「填充→拉伸」因 `isScaleAspectFill` 回弹为适应的缺陷后复验拉伸画面通过） |
| iPad A16（`00008120-000865400C920032`，iPadOS 26.6，USB） | `devicectl` 保留数据安装 `15daf88b…`（`databaseSequenceNumber: 3116`）并正常拉起；具体手势交互待补真机 WDA/实点 |
| iPhone 18 Pro Max（`00008160-001468D401A0000A`，iOS 27.0，Wi-Fi） | `devicectl` 保留数据安装 `15daf88b…`（`databaseSequenceNumber: 6248`），安装前后 31 项非诊断偏好完全一致（未打扰前台屏幕） |
| Apple TV（`00008110-000235903E99801E`，tvOS 27.2，Wi-Fi） | `devicectl` 保留数据安装 `2f4c7e40…`（`databaseSequenceNumber: 880`），18 项非诊断偏好安装前后全等并正常拉起 `NastartTV`（PID `5019`） |

## 待续与 Apple TV 端音频 / 画面比例适配缺口

- **Apple TV 端现状核查（`tvos/NastartTV/Sources/`）**：
  1. **音频播放能力缺口**：在 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 中点击音频文件（`file.isAudio`）直接进入视频播放壳 `TVNASPlayerView` / `TVUnifiedPlaybackView`，**未适配**独立大屏音频播放页、文件夹音频队列（上/下一曲、自动推进）、循环/随机/正在播放列表、LRC/内嵌/LRCLIB 歌词与封面元数据展示，以及音频断点续播「继续播放 / 从头播放」入口。
  2. **画面比例三档缺口**：[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) `TVPlaybackPresentation` 的更多设置中当前仅保留「适合画面 / 填满屏幕（裁切）」两档（尚未把本次 `KSPlayer` / `AVPlayerLayer` 已支持的「拉伸」三档开放到 tvOS 菜单）。
