# 2026-12-09 `PX-12` 播放器内部选季选集与 `PX-15` 视频章节显示跳转实现

- 当前状态：**双端（iOS / iPadOS + tvOS）代码实现、本地化、离线／双端模拟器回归与通用 `Release` 构建已通过；真机装包与实操验收仍待 Muse（注意 `iPhone 18` 已带回家里并保持原 DSM 域名＋端口，不得改写或擅自重配）**

## 1. 已实现能力（`PX-15` + `PX-12`）

1. **共享模型与多服务器协议扩展（[PlaybackChapterAndEpisodePolicy.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/PlaybackChapterAndEpisodePolicy.swift)）**
   - `PlaybackChapter` 与 `PlaybackChapterCatalogPolicy.normalize(_:totalDuration:)` / `activeChapter(in:at:)`：统一排序、按 `0.25s` 容差去重（优先保留非空标题）、补齐 `endSeconds`、无标题章节回退 `章节 N` 并格式化 `MM:SS` / `H:MM:SS`。
   - `PlaybackEpisodeOption`、`PlaybackSeasonSection` 与 `PlaybackEpisodeCatalogPolicy.seasons(from:)`：统一季排序（正季升序、第 0 季特别篇置后）与集排序、`SxxEyy · 标题` 格式化与观看进度表达。
   - [EmbyClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/EmbyClient.swift)：补充 `SeriesId` / `SeasonId` / `ParentIndexNumber` / `IndexNumber` / `Chapters` 与 `episodes(_:seriesID:)`（`Shows/{id}/Episodes`），暴露 `playbackChapters`。
   - [PlexClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/PlexClient.swift)：补充 `PlexChapter`、`parentRatingKey` / `grandparentRatingKey`、`metadata(..., includeChapters=1)` 与 `showEpisodes(_:showRatingKey:)`（`/library/metadata/{id}/allLeaves`），暴露 `playbackChapters`。
2. **`PX-15` 视频章节显示与跳转（不阻塞首帧、无真实章节不显示入口）**
   - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)：`MediaPlaybackRequest` 新增 `chapters: [PlaybackChapter]` 并透传于 `playbackRequest(using:)`、`applyingRuntimePreferences`、`applyingParentTraceID` 与 `applyingEpisodePreferences`。
   - [GreenfieldKSPlayerRenderer.swift](../../../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift) & [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)：`KSPlayer` 在 `isReadyToPlay` 时从 `layer.player.chapters` 同步内嵌章节并在 `disconnect()` 清空；`AVPlayer` 仅在 `handleItemStatus(.readyToPlay)` 之后于独立 `Task` 异步加载 `AVAsset.load(.availableChapterLocales)` / `loadChapterMetadataGroups`（绝不阻塞 `playImmediately` 首帧）。
   - [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)：`SharedBuiltInPlayerView` 仅在 `!availableChapters.isEmpty` 时渲染工具栏章节入口与 `...` 面板内「章节」按钮；`chaptersListPanel` 高亮当前章节，点击后经 `seekToAbsoluteSeconds`（支持直连精准寻址与 `serverSeek` 服务端 HLS 寻址）跳转。
   - tvOS（[TVModels.swift](../../../../tvos/NastartTV/Sources/TVModels.swift)、[TVJellyfinClient.swift](../../../../tvos/NastartTV/Sources/TVJellyfinClient.swift)、[TVPlaybackSession.swift](../../../../tvos/NastartTV/Sources/TVPlaybackSession.swift)、[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)、[TVUnifiedPlayback.swift](../../../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift)、[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)）：单视频底栏保持既有 6 键遥控焦点不变，仅在 `!controls.chapters.isEmpty` 时于 `更多设置` 面板呈现「章节（N）」入口，打开章节面板高亮当前章节并跳转。
3. **`PX-12` 播放器内部选季、选集（快速连击不串源、保偏好不覆写目标断点）**
   - [PlaybackPlanningPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift)：`PlaybackSourceChangeCoordinator` 新增 `ItemTarget`（支持 `.step(Int)` 兼容整数与 `.episode(String)`）及 `.episode(String)` 变更类型，确保 `E2 → E4 → E7` 快速连选直接取代取消前序未提交加载、消除跨集串源。
   - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift) & [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)：新增 `MediaPlaybackEpisodePreferences`、`MediaPlaybackEpisodeItem` 与增强版 `MediaPlaybackEpisodeNavigation`，选集时保持当前清晰度（`selectedQualityID`）、倍速（`playbackRate`）与屏幕方向（`orientationMode`），而不覆盖目标集自身断点位置。
   - [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[EmbyLibraryStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryStore.swift)、[PlexStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/PlexStore.swift)：全部打通 Jellyfin / Emby / Plex 季集菜单与播放器 `episodesListPanel`（多季横向季签 + 当前集「在播」标识 + 时长 + 观看进度条），并对非文件夹队列底栏补齐 `ViewThatFits(in: .horizontal)` 防竖屏按钮挤压。
   - tvOS（[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)、[TVEmbyView.swift](../../../../tvos/NastartTV/Sources/TVEmbyView.swift)、[TVPlexView.swift](../../../../tvos/NastartTV/Sources/TVPlexView.swift)）：播放器 `播放列表` 面板在包含 2 季以上剧集时自动按季筛选（保留「全部剧集」与单季列表）。

## 2. 最终编辑后测试与构建

1. **`NetworkMedia` 离线全套（`swift test --package-path ios/Nastart/Packages/NetworkMedia`）**：
   - `NetworkMediaTests.xctest`：`455` 测执行（`6` 跳过、`0` 失败）；
   - Swift Testing `PlaybackChapterAndEpisodePolicyTests`：`4` 测（`1` 套件）全过。
2. **iPhone 13 模拟器五套件（`NastartTests`）**：
   - `PlaybackNextCoreTests`：`514` 测执行（`1` 跳过 `testPiPRestoreAndCloseHaveDifferentSessionLifetimes`、`0` 失败），含新增 `testRapidEpisodeSelectionReplacesPendingSwitchAndPreservesPreferencesWithoutOverwritingResume`；
   - 指定 5 套件（`AudioLyricsTests` / `MediaPlaybackQueueTests` / `MiniPlayerTests` / `PlaybackNextCoreTests` / `SFTPTransportTests`）共 **`607` 测执行、`1` 跳过、`0` 失败**（`** TEST SUCCEEDED **`）。
3. **Apple TV 4K 模拟器（`NastartTVTests`，`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）**：
   - **`127` 测执行、`0` 失败**（`** TEST SUCCEEDED **`），含新增 `testTVChapterMetadataAndMultiSeasonQueueGrouping`。
4. **双端通用 `Release` 构建（`CODE_SIGNING_ALLOWED=NO`）**：
   - `generic/platform=iOS` 与 `generic/platform=tvOS` 均 **`** BUILD SUCCEEDED **`**。

## 3. 待 Muse 真机验收

1. **前置**：`PX-03` 既待验四项（启用字幕保持、同会话 `original → auto`、`1 Mbps` 小段累计、双脉冲 `120s` 防回荡）可与本轮 `PX-12` / `PX-15` 一并重签保数据装机复验；注意 `iPhone 18` 已带回家中，需保持原 DSM 域名＋端口与已有配对状态。
2. **`PX-15` 真机核对**：带章影片（Jellyfin / Emby / Plex / 内嵌 MKV 或 MP4）首帧速度不受影响、章节列表显示实际标题与时刻、高亮跟随播放进度、点击章节准确跳转（含 HLS 服务端寻址与直连定位），无章节影片不展示假章节按钮，Apple TV 通过「更多设置 → 章节」验证遥控跳转且单视频 6 键焦点不变。
3. **`PX-12` 真机核对**：Jellyfin / Emby / Plex 多季剧集播中开启播放器选集面板切换季/集，核实不退出详情页、保持原倍速/清晰度/方向、不误覆写目标集断点、快速连点多集仅最后选中集生效不串源。
