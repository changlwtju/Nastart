# 2026-12-07 统一音频第 3B 批：实测流规格证据显示与 tvOS 全曲库/繁简/Navidrome 对齐

> 基于 `/Users/lagransun/workspace/Nastart` 完整工作树接续第 3B 批开发；保留此前已通过的 iPad A16 队列旋转与「更多 → 音频输出」真机结果、iOS 第 3 批全曲库与专辑边界，未自动部署真机、未改动真实 NAS 文件/账号/端点/歌单/证书策略。

---

## 1. 本批核心改动

1. **双端共享实测流规格证据显示（[MediaPlaybackQueue.swift](../../../../ios/Nastart/Nastart/Playback/Core/MediaPlaybackQueue.swift)、[LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)、[AudioTrackMetadata.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioTrackMetadata.swift)、[AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)）**
   - 将 `AudioDecodedTrackSnapshot`、`AudioHTTPProbeSummary` 与 `AudioStreamFormatEvidence` 收敛进跨端共享文件 `MediaPlaybackQueue.swift`，同时服务 iOS/iPadOS 与 tvOS。
   - **iOS**：`MediaPlaybackProbe` 抽取复用的 `probeAudio(_:)` 返回 `AudioHTTPProbeSummary`（保留非 `127.0.0.1` 的 HTTP/HTTPS 探针日志）；`AudioPlaybackSession` 发布 `decodedTrackSnapshot`（读取 `VLCMedia.tracksInformation`）与 `httpProbeSummary`，在 `DedicatedAudioPlayerView.audioFormat` / `AudioPlayerOptionsPanel` 分栏展示 `请求 ...（策略）`、`实测解码 ...`（仅在解码器报告时展示真实 `kbps`，绝不将 `320k` 策略冒充实测码率）及 `HTTP ...`。
   - **tvOS**：`TVAudioPlaybackSession` 在 `KSPlayerState.readyToPlay` / `.bufferFinished` 采样 `layer.player.tracks(mediaType: .audio)` 的 `formatDescription`（FourCC / 采样率 / 声道）与 `bitRate`，写入 `decodedTrackSnapshot` 并通过 `AudioStreamFormatEvidence.summary` 刷新 `formatBadge`。

2. **tvOS 统一音频第 3 批能力对齐（[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)、[TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)、[TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift)、[TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)）**
   - **设置项同步**：`TVPlayerSettingsView`「音频播放」分组新增「上下曲切换范围（`AudioQueueSwitchingScope`: `按整个曲库` / `仅当前列表`）」，与 iOS 共用 `AudioQueueSwitchingPreferences.defaultsKey`。
   - **tvOS Audio Station 全曲库切歌**：`TVAudioStationStore.buildPlayback` 与 `TVAudioStationPlaybackSelection` 接入共享 `AudioLibraryQueueBuilder` 与 `songs`；专辑/单曲/艺人/搜索默认衔接全曲库，歌单与文件夹传入 `keepCollectionScoped: true` 保持列表作用域。
   - **tvOS Navidrome 「歌曲」页签与全曲库切歌**：`TVNavidromeTab` 新增 `songs`（「歌曲」），`TVNavidromeStore.loadOverview()` 并行加载 `librarySongs`（支持 `loadMoreLibrarySongs()` 翻页），`buildPlayback` 接入 `AudioLibraryQueueBuilder` 并在 `TVNavidromePlaylistView` 保持 `keepCollectionScoped: true`。
   - **tvOS 繁简/原文显示对齐**：将 `TVAudioPlayerView`、`TVAudioStationView`、`TVNavidromeView` 展示文本切换至 `AudioDisplayText.display`，并在 `TVAudioPlayerView` 监听 `AudioTextDisplayPreferences.storageKey` 即时刷新标题/副标题/演职员信息（不改变检索参数或版本匹配键）。

3. **新增回归**
   - [MediaPlaybackQueueTests.swift](../../../../ios/Nastart/NastartTests/MediaPlaybackQueueTests.swift)：`testAudioStreamFormatEvidenceSeparatesRequestedPolicyHTTPProbeAndDecodedTrack`。
   - [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：`testTVAudioStationWholeLibraryVsCollectionSwitchingAndTextDisplayMode`。

---

## 2. 最终改动后实跑验证

| 检查项 | 环境 / 目标 | 结果与实测明细 |
| :--- | :--- | :--- |
| `swift test --package-path ios/Nastart/Packages/NetworkMedia` | macOS SwiftPM | **450 项执行（6 既有跳过，0 失败）** |
| tvOS 单元测试 (`NastartTVTests`) | Simulator `79C34677-305D-44BD-9D8F-61D404FA3C13` (`tvOS 27.2`, `ARCHS=arm64`) | **111/111 通过（0 失败）**（含新增 `testTVAudioStationWholeLibraryVsCollectionSwitchingAndTextDisplayMode`） |
| tvOS 音频 UI 回归 (`NastartTVUITests`) | Simulator `79C34677-305D-44BD-9D8F-61D404FA3C13` | 定向 **4/4 通过（0 失败）**（`testOfflineAudioStationAlbumGridAndPlaybackOptions`、`testOfflineAudioStageCentersTwoBottomGroupsAndKeepsPlayCenteredOnFirstMiddleLast`、`testOfflineAudioSongActionsInOptionsPanel`、`testOfflineNavidromeAlbumGridKeepsQueueOrder`） |
| iPhone 13 单元测试 (`NastartTests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` (iOS 26.5) | **76/76 通过（0 失败）**：`AudioLyricsTests` **44/44**、`MediaPlaybackQueueTests` **21/21**（含新增 `testAudioStreamFormatEvidenceSeparatesRequestedPolicyHTTPProbeAndDecodedTrack`）、`TaskNotificationTests` **11/11** |
| iPhone 13 音频 UI (`OfflineMediaUITests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` | 定向 **3/3 通过（0 失败）** |
| iPad 音频 UI (`OfflineMediaUITests`) | Simulator `3488A178-6D7D-41ED-9A65-04D473854CE0` (iOS 27.0) | 定向 **3/3 通过（0 失败）** |
| `Nastart` Generic iOS Release 编译 | `generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |
| `NastartTV` Generic tvOS Release 编译 | `generic/platform=tvOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |

---

## 3. 仍待真机与后续批次处理项（保持未测状态）

- **iPhone 13（iOS 16.3.1）**：待自然进入真实私网会话（`routePrivate=yes`）后再由 Muse 验收 Wi-Fi→4G 三态选路（`route-kept`/`route-reselection`/`route-reselection-failed`）、不受信任证书阻断、真实扬声器出声，以及在「更多」中核对实测流规格标签（区分请求策略、HTTP 探针响应与解码器字段）。
- **Apple TV (`Appletv`)**：待开发连接（此前 `4016`）恢复后由 Muse 覆装当前最新工作树，验收第 1–3B 批全部 tvOS 音频交互（全曲库上下曲、Navidrome「歌曲」、繁简设置切换、实体 Siri Remote 遥控、实测格式展示与真实出声）。
- **iPhone 18、Navidrome 服务端喜欢／歌单边界、长无损与冷门真实格式（`APE`/`WMA`/`DSF`/`DTS`/非 faststart `M4A`）**：继续按原规划由 Muse 验收；**CarPlay 第 4 批**仍需等待苹果开发者账号配置 `com.apple.developer.carplay-audio` Entitlement 后另批接入。
