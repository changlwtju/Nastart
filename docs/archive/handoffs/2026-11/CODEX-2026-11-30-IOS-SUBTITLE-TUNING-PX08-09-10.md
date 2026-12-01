# Codex 交接：iOS / iPadOS 视频字幕大小缩放、垂直偏移与时间微调（PX-08 / PX-09 / PX-10）与既有 Range 单测对齐

- 日期：2026-11-30
- 负责人：Codex
- 基线源码：`aa35948e` + 工作区未提交改动
- 背景：对标 Apple TV 第 7 号大目标已上线的字幕样式/延时调节能力，补齐 iPhone / iPad 视频播放器（`SharedBuiltInPlayerView` + `GreenfieldKSPlayerRenderer` + `CJKSubtitleOverlayModel` + PiP 合成器）对 `PX-08`（字号缩放）、`PX-09`（垂直位置偏移）与 `PX-10`（`±0.5s` 提前/延后时间微调与按视频保存）的完整实现；并顺带修正 `NonPlaybackPolicyTests` 中与已加固 `MediaRangePolicy.boundedRange` 行为脱节的 1 条既有旧断言。

## 改动文件

- [VideoPlayerInteractionPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/VideoPlayerInteractionPolicy.swift)
  - 新增 `PlaybackSubtitleScalePreset`（`偏小 0.82x / 标准 1.0x / 放大 1.25x / 特大 1.5x`）、`PlaybackSubtitleAppearance`（字号与归一化垂直偏移 `-0.02...0.16`，步进 `0.02`）与 `PlaybackSubtitleAppearanceStore`（持久化至 `playback.subtitle.appearance.v1`，并通过 `PlaybackSubtitleAppearanceSnapshotCache` 提供锁保护的跨线程只读快照给 PiP 视频帧合成器）。
  - 新增 `PlaybackSubtitleLayoutPolicy`：统一计算全屏缩放字号（`10...34pt`）、全屏底部偏移（上限 `45%` 视频高度，防双语/多行上顶裁切），以及 PiP 字幕字号与垂直位置比例映射。
  - 新增 `PlaybackSubtitleDelayStore`：按视频维度（`localResumeKey` 优先，兜底 `source:title`）持久化字幕延时（`-10.0...10.0s`，`0.5s` 步进对齐，上限 `200` 条，`0s` 自动清理），并提供明确方向文案（「提前 X.X 秒 / 延后 X.X 秒 / 同步」）。
- [GreenfieldKSPlayerRenderer.swift](../../../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift)
  - `GreenfieldPlaybackControls` 新增 `subtitleDelaySeconds` 与 `setSubtitleDelay(_:)`，同步 `coordinator.subtitleModel.subtitleDelay` 与 `pipExternalSubtitle`。
  - `connectControls`、`didComplete` seek 回调、`subtitleAction`、`externalSubtitleAction` 与 `subtitleDelayAction` 全链路保持同一视频延时，暂停态调整延时即刷新当前字幕显示，seek 与切轨后不丢失。
  - `GreenfieldPiPSubtitleCompositor.subtitleOverlay` 读取 `PlaybackSubtitleAppearanceStore.currentSnapshot` 并在渲染缓存键中包含字号档位与垂直偏移比例，保证画中画文字字幕与全屏调节同步生效。
- [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)
  - `CJKSubtitleOverlayModel` 新增 `delaySeconds` 与 `setDelay(_:)`（`effectiveTime = currentTime - delaySeconds`，正值延后、负值提前，与 KSPlayer 方向一致）。
  - `PlaybackSubtitleViewport` 接入 `PlaybackSubtitleAppearanceStore.shared` 与 `PlaybackSubtitleLayoutPolicy`，同时驱动 KSPlayer 内置文本字幕（`GreenfieldSubtitleOverlay`）与外置旁路字幕（`CJKSubtitleOverlay`）。
  - `PlaybackUIEngineSession` 增加 `setSubtitleDelay(_:)`；`SharedBuiltInPlayerView` 在 `.subtitles` 面板底部增加可滚动「字幕大小 / 垂直位置 / 时间微调」控制区（含各自一键重置，调节时保持面板开启即时预览，切轨/重进保留按视频延时）。
- [zh-Hans Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) / [en Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)
  - 补充 `action.reset` 及 `player.subtitles.size.*`、`player.subtitles.position.*`、`player.subtitles.delay.*` 中英词条。
- [MiniPlayerTests.swift](../../../../ios/Nastart/NastartTests/MiniPlayerTests.swift)
  - `VideoPlayerGestureAndPictureTests` 新增 `testSubtitleAppearanceScaleOffsetPiPParityAndReset` 与 `testSubtitleDelayPerVideoPersistenceAndEngineSync`。
- [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)
  - 修正 `testMediaRangePolicyDoesNotTurnMalformedRangesIntoAnOpenResponse` 中过时的 `"bytes=0-33554431"` 旧断言，对齐 `MediaRangePolicy.boundedRange` 对畸形/未知总长后缀统一返回 `nil` 的安全加固实现。

## 离线测试与构建（Xcode 26.6）

- 离线测试（Xcode 26.6 / `iPhone 17e`）：
  - 本批最终修改后重跑 `VideoPlayerGestureAndPictureTests`（6/6）、`MiniPlayerTests`（10/10）、`MediaPlaybackQueueTests`、`TaskNotificationTests`（6/6）、`LaunchpadAgentHealthTests`（8/8）：**47/47 通过（0 失败）**。
  - 上一轮 `NonPlaybackPolicyTests`（含修正的 `MediaRangePolicy` 断言）：**198 执行（1 既跳过，0 失败）**。
- 真机签名 Debug 构建（`Debug-iphoneos`，`2026-12-01 00:27:13`，`codesign --verify --deep --strict` 通过）：
  - 包路径：`/Users/lagransun/Library/Logs/Nastart-iOS-20261129/Build/Products/Debug-iphoneos/Nastart.app`
  - `Nastart` SHA-256：`0761620a874a3dad278035e59c673ac1f2857d1d22bad1d63776dedd63504e8f`
  - `Nastart.debug.dylib` SHA-256：`ef82031084a3904e846f42c35af620b116eecf9d8cfa82e071400ba5b0cca5c3`

## 面板优化与三端部署结果（2026-12-01 00:28）

- 针对 `iPhone 13` 验收（包 `335e34cc`）中 `PX-08/PX-09` 通过但 `PX-10` 延后/提前读数落到横屏可视区外（`y=446`）且误触「关闭字幕」问题：
  - 将 [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) `.subtitles` 面板拆分为顶栏双页签「`轨道` | `样式与微调`」（[zh-Hans](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) / [en](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) 新增 `player.subtitles.tab.tracks` 与 `player.subtitles.tab.tuning`），并收紧 `subtitleTuningSection` 行高使「字幕大小 / 垂直位置与读数 / 时间微调与读数」在横屏 `276pt` 面板内免滚动完全可见，避免误触「关闭字幕」。
  - 核查 `iPhone 13` 偏好：`playback.subtitle.delays.v1` 无残留（`《功夫》`延时已清零），`playback.subtitle.appearance.v1` 为 `scalePreset=extraLarge, verticalOffsetFraction=0`。
- 三台 iOS/iPadOS 真机保留数据覆盖（证据目录 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-01-subtitle-tabs/`）：
  - `常立文的iPad`（`00008120-000865400C920032`）：已覆盖并拉起，27/27 非诊断偏好完整保留。
  - `iPhone`（`iPhone 18 Pro Max`，`00008160-001468D401A0000A`）：已无线覆盖并拉起，35/35 非诊断偏好完整保留，`connect.remembered.host` 保持不变。
  - `iPhone`（`iPhone 13`，`00008110-001E543122E0401E`，USB）：已保留数据安装完成（`InstallComplete`），34/34 非诊断偏好完整保留。
