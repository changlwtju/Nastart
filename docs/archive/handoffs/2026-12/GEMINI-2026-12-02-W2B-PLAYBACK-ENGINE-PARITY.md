# 2026-12-02 Phase 2 Wave 2B（`T11`：`A-P1-07` + `A-P1-08` iOS/iPadOS 音视频播放器核心与交互收口）月度交接

## 一、本批范围与代码改动（10 处文件）

本批基于 `c85065be` 完成 `T11`（`A-P1-07` 与 `A-P1-08`）及真机遗留附带项收口：

1. **AVPlayer 暂停调速、动态字幕样式与片尾重播**
   - [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)：`connectAVControls` 初始化并持续写入 `player.defaultRate`（暂停调速不再丢失并在恢复时生效）；`applyAVSubtitleAppearance` 绑定 `PlaybackSubtitleAppearanceStore.shared` 的缩放比例与 `kCMTextMarkupAttribute_OrthogonalLinePositionPercentageRelativeToWritingDirection` 实时更新 `item.textStyleRules`；同步驱动 `avControls.pipExternalSubtitle` 时钟；`togglePlaybackAction` 在片尾按播放时自动 seek 回 `0` 重播。
   - [GreenfieldKSPlayerRenderer.swift](../../../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift) & [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)：`handleKSPlayerFinished` 正常结束时同步复位 `isPlaying = false` / `isTransportBuffering = false`，`togglePlaybackAction` 在片尾触发 `seekPlayback?(0)` 从头播放。

2. **PiP 关闭衔接目录队列与 `PlayerNowPlaying` 所有权收口**
   - [FolderPlaybackPresentation.swift](../../../../ios/Nastart/Nastart/Playback/FolderPlaybackPresentation.swift) & [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)：新增 `FolderPlaybackSession.handleVideoPictureInPictureClosed(itemID:)`；`pipDidClose` 保存当前进度后先调用 `handleVideoPictureInPictureClosed` 消化 PiP 期间挂起的 `deferredEnd`，有下一项待推进时恢复呈现继续播队列，避免直接清掉整个文件夹会话。
   - [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) & [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)：独立视频通过 `PlayerNowPlaying.set(..., owner: uiRequest.id)` 写入锁屏信息并在退出/休眠定时代按 owner 精确清理；`SharedBuiltInPlayerView` 睡眠定时器清理改走 `PlayerNowPlaying.clear(owner: request.id)`，不再裸清全局 `MPNowPlayingInfoCenter.default().nowPlayingInfo`。

3. **字幕面板交互、VLC 延时、WebUI/直连入口统一与图标对齐**
   - [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)：`VLCMediaPlayerSession` 实现 `setSubtitleDelay(_:)` 写入 `player.currentVideoSubTitleDelay`（微秒）；`SharedBuiltInPlayerView` 出错态在 `allowsExternalHandoff` / `useSystemPlayer` 分支补全「完成」关闭按钮；点选 `.subtitles` 轨道保持面板打开并 `revealControls()` 便于直接切换「样式与微调」；`settingsPanel` 增加可执行「从头播放」指令。
   - [LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift) & [LaunchpadDirectMediaSetupView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadDirectMediaSetupView.swift)：`ServiceWebUIView` 与 `DirectMediaPlayerSetupView` 统一经 `.greenfieldPlaybackCover` 启动视频播放，清理失效的 `usesGreenfieldPlayer = true` 与旧 `BuiltInMediaPlayerView` 分支。
   - [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)：将文件详情「从头播放」图标由 `backward.end.fill` 统一为 `PlaybackControlDesign.restartSymbol`（`arrow.counterclockwise`），避免与播放器上一项图标混淆。

4. **音频倍速跨曲保持、AirPlay 路由、单曲/队列布局统一与队列编辑边界**
   - [FolderPlaybackPresentation.swift](../../../../ios/Nastart/Nastart/Playback/FolderPlaybackPresentation.swift) & [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：`FolderPlaybackSession` 维护 `audioPlaybackRate`，切曲新建 `AudioPlaybackTrack` / `AudioPlaybackSession` 时保留并应用当前倍速；`AudioPlayerMoreMenu` 复用 `PlaybackControlDesign.rates`；共享 `PlaybackAirPlayRouteButton`（`AVRoutePickerView`）并分别接入 `DedicatedAudioPlayerView` 顶栏与 `SharedBuiltInPlayerView` 顶栏；`DedicatedAudioPlayerView` 在单曲与队列入口保持一致的进度条 `-15/+15` 与控制栏对齐。
   - [NowPlayingListView.swift](../../../../ios/Nastart/Nastart/Playback/NowPlayingListView.swift) & [FolderPlaybackPresentation.swift](../../../../ios/Nastart/Nastart/Playback/FolderPlaybackPresentation.swift)：新增 `canChangeModes`，补齐 `.moveDisabled(!playback.canEditQueue)` 与 `.deleteDisabled(!playback.canEditQueue)`。

5. **新增单元测试（[MiniPlayerTests.swift](../../../../ios/Nastart/NastartTests/MiniPlayerTests.swift)）**
   - `testFolderQueuePreservesAudioPlaybackRateAcrossTrackChanges`
   - `testVideoPictureInPictureClosedAdvancesDeferredEndWhenQueued`
   - `testPlayerNowPlayingClearRespectsOwner`

## 二、模拟器回归、构建产物与真机实装核对

所有验证均在最终代码编辑完成后执行：

- **`NastartTests`（`iPhone 17e` 模拟器 `AA9731E7-B98F-4721-914C-7BFD0337FD33`）**：
  - 定向播放与核心套件：**56/56 通过，0 失败（`** TEST SUCCEEDED **`）**（`MiniPlayerTests` 16/16、`VideoPlayerGestureAndPictureTests` 6/6、`ServiceVisibilityIdentityTests` 2/2，以及同批执行的 `MediaPlaybackQueueTests`、`AppearanceStoreInjectionTests`、`CloudSyncStatusTests`）。
  - `PlaybackNextCoreTests`：**505 项执行，1 项既跳过，0 失败（`** TEST SUCCEEDED **`）**。
- **签名安装包核对（`2026-12-02`）**：
  - `Nastart.app`（`Debug-iphoneos`，`ENABLE_DEBUG_DYLIB=NO`，`IOS_CODESIGN_OK`）：SHA-256 `00b44ffeba1b477d5d9ff52570bc0e65ee18cb9f747e531bc73e179b9a4913a0`
  - `NastartTV.app`：本批未改动 `tvos/` 与 `NetworkMedia/`，Apple TV 4K 沿用 Wave 2A 已装包 `09f076ad7545e1d282b177c08c112865f69a61b8ec56ad76c8785f983d876c00`。
- **保留数据覆装与偏好零漂移核对**（私有证据目录：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/20261202-w2b/`）：
  - **iPad (A16)**（`00008120-000865400C920032`，`iPad15,7`，`iPadOS 26.6`）：PID `7381` -> `7487`，偏好 `29 -> 29`（`diff_keys=[]`），首屏截图 `post-install-launch.png`（`1640×2360`）视觉核对正常。
  - **iPhone 13**（`00008110-001E543122E0401E`，`iPhone14,5`，`iOS 16.3.1`）：PID `30461` -> `30711`，偏好 `38 -> 38`（`diff_keys=[]`），首屏截图 `post-install-launch.png` 视觉核对正常。
  - **iPhone 18 Pro Max**（`00008160-001468D401A0000A`）：随用户外出（`unavailable`），未触碰。
- **iPhone 13 WDA 实机检验**：
  - 启动并进入 `存储与媒体 → Audio Station → 周大侠` 播放器，AX 确认 `audio.player.airplay`（`AVRoutePickerView`）、`audio.player.more_menu` 与 `audio.player.play_pause` 全部就位，实拍 `wda_audio_player_airplay.png` 与 `wda_audio_more_menu.png` 验证顶栏 AirPlay 按钮与 6 档倍速 + 睡眠定时菜单正常显示，随后收起并退出播放器返回。
