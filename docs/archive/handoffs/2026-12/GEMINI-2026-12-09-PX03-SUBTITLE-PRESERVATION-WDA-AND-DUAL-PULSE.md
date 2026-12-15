# 2026-12-09 PX-03 手动切档字幕保持、KSPlayer AX 节流与 `1 Mbps`／双脉冲调试路径

- 依据回执：[MUSE-2026-12-09-PX03-QUALITY-AND-BUFFER-DEVICE-RETEST.md](./MUSE-2026-12-09-PX03-QUALITY-AND-BUFFER-DEVICE-RETEST.md)（`iPhone 13` Debug `33a6a083…`）
- 当前状态：**代码修正与离线／双端模拟／通用 Release 构建通过；已保留 `33a6a083…` 通过的固定 12 Mbps 限速隔离、AVPlayer 缓冲释放及 `20 → 12 Mbps → 原画` 升档落地行为，零放宽门槛与证书策略。启用字幕保持、同会话 `original → auto`、`1 Mbps` 累计入账与 `120s` 双脉冲防回荡待 Muse 基于完整工作树重签保数据覆装 `iPhone 13` 复验；暂不动 `iPhone 18`**

## 1. 真机已验 vs 遗留问题归因

1. **已通过真机行为（保留不退化）**
   - `2937281C → 91C41C5C` 固定 12 Mbps 在 `~30.09s` DEBUG 限速窗内无自动升降档请求与切换；
   - 自动链 `DA4D6C7A → DEE0ADD4 → A4168DCB` 落地 `20 → 12 Mbps → 原画`（`parentTraceID` 全链完整、`preferredForwardBufferSeconds` 交接 `.playing` 后即归 `0`、19s 健康窗 `upshiftReserveResetCount=0`、三端实屏 + 显式 Off 保持）。
2. **手动切档丢字幕根因（`7EF9D045 → F6906462` 与 `F6906462 → AC623299` 提交 `subtitleStreamIndex=none`）**
   - `GreenfieldVideoPlayerView` 的 `qualityCallback` 虽收到 `SharedBuiltInPlayerView.runtimeStateForSourceChange()`，却只转发 `orientation` 而丢弃了菜单选中的音轨／字幕；
   - `prepareSourceChange` 随后重采 `oldControls.runtimeState(orientationMode:)`，且在 `keepPlayingDuringPreparation` 阶段对 `.quality` 误调用 `applyingRuntimePreferences(liveState)`（非 `applyingSourceTrackRuntimePreferences`）；
   - [GreenfieldKSPlayerRenderer.swift](../../../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift) 的 `connectControls()` 未像 `connectAVControls` 那样从 `plan.tracks` 预种 `sourceRuntimeTracks` 与 `sourceRuntimeStreamIndexes`，当 `selectedSourceSubtitleTrackID = 2`（中文 PGS）且字幕尚在加载/未选中时，`selectedSubtitleTrackID < 0` 与 `automaticallySelectsEmbeddedSubtitles = false` 合谋使 `runtimeState` 报告 `subtitlesDisabled = true`、`subtitleSelectionKnown = true`，把「尚未加载/未呈现」误判成「用户显式关闭」。
3. **切回 KSPlayer 原画后两次 WDA/AX 查询超时**
   - `KSPlayerLayer` 以 `0.1s`（10 Hz）回调 `onPlay` 刷新 `GreenfieldPlaybackControls.updateClock`，高频发布 `@Published currentSeconds` 导致 SwiftUI 重建播放器 chrome 与 timeline slider 的 AX 树；同时 `KSVideoPlayer` 底层视图未标记 `.accessibilityHidden(true)`，容易拖慢或阻塞 iOS 16 XCTest/WDA 的 AX 快照与 quiescence 判定。

## 2. 本轮代码与回归改动

1. **[PlaybackPlanningPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift)**
   - `PlaybackSourceChangeCoordinator.Change.quality(String, Tracks? = nil)` 与 `Target.qualityTracks` 独立携带发起清晰度切换时的权威 `(audio, subtitle)` 选择，不被 `live.tracks` 去重逻辑清零，且支持 `.tracks(...)` 排队更新。
2. **[GreenfieldKSPlayerRenderer.swift](../../../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift)**
   - `connectControls()` 按 `plan.tracks` / `plan.subtitles` 预种 `sourceRuntimeTracks` 与 `sourceRuntimeStreamIndexes`；`selectSourceSubtitle(_:externalURL:)` 同步更新 `sourceRuntimeTracks` 与 `sourceRuntimeStreamIndexes`。
   - `updateClock(_:)` 保持 `didObserveResumeTimeline` 与 `observeClock` 实时精确，在播放中将 `@Published currentSeconds` 节流至约 `~2 Hz`（`>= 0.45s` 或跨秒/暂停/seek 立即刷新），并在 `KSVideoPlayer` 渲染包装层添加 `.accessibilityHidden(true)`。
3. **[GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) & [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)**
   - `qualityCallback` 从 `runtimeStateForSourceChange()` 精确解析 `audio`、`subtitle`（覆盖 PGS、外置 SRT `activeExternalSubtitleURL` / `sourceSubtitleTrackID(forExternalURL:)`、显式 Off 与尚未呈现菜单选中），日志输出 `audioStreamIndex` / `subtitleStreamIndex` 并传入 `.quality(qualityID, resolvedTracks)`。
   - `prepareSourceChange` 使用 `target.tracks ?? target.qualityTracks` 构造请求 state，并在 `keepPlayingDuringPreparation` 对 `target.tracks != nil || target.qualityID != nil` 统一调用 `applyingSourceTrackRuntimePreferences(liveState)`；`qualityRequestLoader` 额外支持 `sourceSubtitleStreamIndex` 与 `activeExternalSubtitleURL` 反查；清晰度面板调整行高与高度（`42pt` / `maxHeight: 288`）并增加 `playback.qualityList` 标识，改善横屏下 `auto`/`original`/`12 Mbps` 可达性。
   - **仅对 `#if DEBUG` 测试进程生效的受控复现开关**：
     - [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)：`NASTART_TEST_STARTUP_HLS_BPS` 下限放宽至 `1_000_000...20_000_000`；新增 `NASTART_TEST_DOWNSHIFT_TARGET_BPS`（仅 `#if DEBUG` 且在策略降档启动后、校验位于 `ladder` 内才选定降档目标如 `1_000_000`，以复现 `original → 1 Mbps` 真实小分片 `.accumulated → .recorded` 链路）。
     - [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)：`DebugMediaDeliveryThrottle` 支持可选第二脉冲环境变量（`NASTART_TEST_MEDIA_SECOND_CAP_BPS`、`NASTART_TEST_MEDIA_SECOND_DELAY_SECONDS`、`NASTART_TEST_MEDIA_SECOND_DURATION_SECONDS`），日志区分 `pulse=1`/`2`，用于在恢复高档后复现短时二脉冲回落与 `120s` 防回荡锁定（无环境变量时不生效）。
4. **[PlaybackNextCoreTests.swift](../../../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift)**
   - 新增 `testQualitySwitchPreservesPGSExternalExplicitOffAndUnrenderedSubtitlesAndClockThrottling`：覆盖 PGS、外置 SRT、显式 Off、KSPlayer 未渲染 PGS、`original → auto` 协调、`62,471 B + 6,740,364 B` 清桶不冒充复合累计、以及 `KSPlayer` `updateClock` ~2 Hz UI 节流。

## 3. 最终编辑后验证

1. **iPhone 13 模拟器五套件（`Nastart`）**：`AudioLyricsTests`（`52`）、`MediaPlaybackQueueTests`（`21`）、`MiniPlayerTests`（`16`）、`PlaybackNextCoreTests`（`513`，含 1 跳过 `testPiPRestoreAndCloseHaveDifferentSessionLifetimes`）、`SFTPTransportTests`（`4`），共 **`606` 测执行、1 跳过、0 失败**（`** TEST SUCCEEDED **`）。
2. **Apple TV 4K 模拟器（`NastartTVTests`，`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）**：**`126` 测执行、0 失败**（`** TEST SUCCEEDED **`）。
3. **双端通用 `Release` 构建（`CODE_SIGNING_ALLOWED=NO`）**：`generic/platform=iOS` 与 `generic/platform=tvOS` 均 **`** BUILD SUCCEEDED **`**。
