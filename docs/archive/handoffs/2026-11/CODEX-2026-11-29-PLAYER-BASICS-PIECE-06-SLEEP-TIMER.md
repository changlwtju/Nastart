# 2026-11-29 播放器基础功能第 6 件：睡眠定时（全端实现与真机部署）

## 实现内容

1. **共享睡眠定时模型（`NetworkMedia`）**：
   - 新增 [PlaybackSleepTimer.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/PlaybackSleepTimer.swift) 与单测 [PlaybackSleepTimerTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/PlaybackSleepTimerTests.swift)：
     - 支持 `off`（关闭）、`afterCurrentItem`（播完当前曲目/本片后停止）与 `minutes(15 | 30 | 60)` 倒计时模式。
     - 倒计时每秒刷新剩余秒数，并提供带持有者 `owner` 令牌的 `registerPauseHandler(owner:handler:)` / `clearPauseHandler(owner:)`，确保旧播放器退出清理不会误删新播放器的暂停回调。
     - 到时后或当前曲目自然播完命中 `.afterCurrentItem` 时自动复位为 `.off`、暂停当前音频/视频并清空 `MPNowPlayingInfoCenter.default().nowPlayingInfo`。
2. **iOS / iPadOS 全端接入**：
   - [FolderPlaybackPresentation.swift](../../../../ios/Nastart/Nastart/Playback/FolderPlaybackPresentation.swift)：`FolderPlaybackSession.finished(itemID:)` 在推进下一首前优先调用 `PlaybackSleepTimer.shared.handleCurrentItemCompleted()`；命中「播完当前后停止」时直接停止队列自动切曲。
   - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：`AudioPlaybackSession` 新增 `pauseForSleepTimer()`（暂停、注销锁屏远程命令并清除 `PlayerNowPlaying`，再次点击播放时重新安装并声明 Now Playing）；`DedicatedAudioPlayerView` 工具栏新增不随秒级倒计时整页刷新的独立 `AudioSleepTimerToolbarBadge` 胶囊与「更多菜单」内的「睡眠定时」子菜单。
   - [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 与 [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)：为 `PlaybackUIEngineSession` 提供 `pauseForSleepTimer()` 默认实现；视频播放页在 `topControls` 显示倒计时徽标、在「更多设置」面板接入「睡眠定时」档位选择，并对非文件夹入口（如 Jellyfin 剧集 / 直链视频）接入自然播完停止判定；配套中英文文案写入 [Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) / [English](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)。
3. **Apple TV（tvOS）全端接入**：
   - [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)：`TVAudioPlaybackSession`（支持注入独立 `sleepTimer` 实例）在启动/结束时注册/注销 `pauseForSleepTimer()` 并在 `handleNaturalTrackCompletion()` 拦截「播完当前曲目后停止」；底栏新增「定时」胶囊，打开 10-foot 专属 `.fullScreenCover` 睡眠定时面板。
   - [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)、[TVUnifiedPlayback.swift](../../../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift) 与 [TVPlaybackSession.swift](../../../../tvos/NastartTV/Sources/TVPlaybackSession.swift)：`TVPlaybackControlling` 增加 `pauseForSleepTimer()` 默认实现，`TVPlaybackPresentation` 顶部增加倒计时徽标、「更多设置」面板加入睡眠定时选项；KSPlayer 与 AVPlayer 视频结束回调同步校验 `handleCurrentItemCompleted()`。

## 验证结果

1. **`NetworkMediaTests`（SwiftPM macOS）**：全量运行 **372 项执行（6 项既跳过，0 失败）**，其中新增 `PlaybackSleepTimerTests` 3/3 通过。
2. **iOS `NastartTests`（`iPhone 17e` Simulator，`Xcode 26.6`，`arm64`）**：运行 `AudioLyricsTests`（21 项）+ `MediaPlaybackQueueTests`（16 项，含 `testFolderPlaybackSleepTimerAfterCurrentItemStopsWithoutAdvancingQueue`）+ `MiniPlayerTests`（10 项）+ `VideoPlayerGestureAndPictureTests`（4 项），**51/51 全过，0 失败**。
3. **tvOS `NastartTVTests`（临时 `Apple TV 4K 3rd gen` Simulator，`tvOS 27.2`，`arm64`）**：**78/78 全过，0 失败**（含新增 `testTVAudioSleepTimerStopsAtEndOfCurrentTrackAndCancelsOnExpiration`；测毕已清理临时模拟器）。
4. **真机签名与四台设备安装**：
   - `Nastart.app`（`com.changliwen.nastart`，主二进制 SHA-256 `a476253f86af5b2ca7865566951ac9f426c3593eeb9c051288d37ef5aa81bc2b`，`Nastart.debug.dylib` `5f30866fa55001927f810059447eb0a1b475bacb53d9053324dd26c89ee34ed1`）与 `NastartTV.app`（`com.changliwen.nastart.tv`，主二进制 SHA-256 `f892a5754a3dc41de1ecb774cdb2b2050da55adfbbe956e53bbbe4d3f931dd59`，`NastartTV.debug.dylib` `1236ce302b936d71dffe8d86d6aa802488297a9f77121ce23d65bb5b5c65ab5a`）均通过 `codesign --verify --deep --strict`。
   - **Apple TV**（`00008110-000235903E99801E`，Wi-Fi `devicectl`）：保留数据覆盖成功（`beforeKeys=18 afterKeys=18 equal=True`）并已拉起。
   - **iPad A16**（`00008120-000865400C920032`，USB `devicectl`）：保留数据覆盖成功（`beforeKeys=28 afterKeys=28 equal=True`）并已拉起。
   - **iPhone 18 Pro Max**（`00008160-001468D401A0000A`，Wi-Fi `devicectl`）：保留数据覆盖成功（`beforeKeys=31 afterKeys=31 equal=True`）并已拉起。
   - **iPhone 13**（`00008110-001E543122E0401E`，USB `ios-deploy`）：保留数据覆盖成功（`beforeKeys=32 afterKeys=32 equal=True`）；设备锁屏暂缓自动前台拉起（解锁点开即用）。

## 待现场复核与后续安排

- 「播放器基础功能 6 件套（队列 / 循环随机列表 / 迷你条 / 音频续播 / 手势画面比例 / 睡眠定时）」已全部代码落地并覆盖安装至四台真机；请在实际锁屏听歌/看片场景核验 15 分钟或「播完当前后停止」的真实暂停与锁屏卡片清除效果。
- 后续按「Muse 下周接手真机调试验收、Codex/Antigravity 专注代码与架构推进」安排，可切入 **3 号（Plus 商店发布收尾）/ 4 号（其他媒体源）/ 音频后台播放与离线缓存等既有路线优先级**。
