# 2026-12-07 iPad 横屏快捷 AirPlay 与 Audio Station Wi-Fi → 4G 切网选路及解码遥测修正

> 基于工作树 `main@9f6f095c` + 第 3 批未提交修改最小化修补；未自动部署或改动任何真机，未修改用户保存端点、DSM 域名/端口、歌单、NAS 文件或放宽证书校验。第 3 批已通过的 Audio Station 全曲库上下曲切换与专辑边界行为保持不变。

---

## 1. 根因定位与最小代码改动

1. **iPad 横屏主播放器快捷 AirPlay 与状态/控件位置保持**
   - 根因：[AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) `DedicatedAudioPlayerView.body` 在横屏宽屏（`wide == true`）时隐藏 `compactBottomBar`，仅在 `!wide` 分支渲染 `audio.player.airplay_quick`，导致 iPad 横屏只能退入 `⋯`（`audio.player.more_menu`）二级菜单寻找音频输出。
   - 改动：
     - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：抽取共享 `quickAirPlayButton`（`44×44` 圆形胶囊，同时服务 `toolbar(wide: true)` 与 `compactBottomBar`），在 iPad 横屏顶栏 `歌词` / `队列` 旁与 `audio.player.more_menu` 之前直出快捷 AirPlay；底部 `trackDetails` / `progressControls` / `transportControls` 位置不变，切换歌词/队列及横竖屏旋转时不丢失状态且保留 `audio.player.more_menu`。
     - [FolderPlaybackPresentation.swift](../../../../ios/Nastart/Nastart/Playback/FolderPlaybackPresentation.swift)：为 `PlaybackAirPlayRouteButton` 增加可选 `accessibilityID`，将标识符同步绑定至 `AVRoutePickerView` 及其内部 `UIButton` 子视图以便无障碍与 UI 回归稳定命中。

2. **iPhone 13 Wi-Fi → 4G 后新起播仍走 `sourceURL / routePrivate=yes` 卡 `00:00` 的根因与修复**
   - 根因链条：
     1. `PlaybackNetworkObserver`（[LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)）在网络接口由 `.wifi` 切至 `.cellular` 时未发出主线程变更通知，[NastartApp.swift](../../../../ios/Nastart/Nastart/App/NastartApp.swift) 仅依赖 15 秒轮询或前后台切换才执行 `monitorConnectivity` / `pruneStaleLANAddressIfNeeded`。
     2. [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift) `sessionByClearingStaleLANIfNeeded` 原条件要求 `!NetworkHostClassifier.isPrivate(session.baseURL.host)`，当会话在 Wi-Fi 下以局域网地址为 `baseURL`、同时在 `endpoints.primaryDomain` / `publicAddress` 存有外网域名+端口时，切离 Wi-Fi 不会将 `baseURL` 切回已保存的外网端点；且 `pruneStaleLANAddressIfNeeded` 只比较 `endpoints` 而忽略 `baseURL` / `actualRoute` 变化。
     3. [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift) 仅凭 `authenticationGeneration` 且仅在 `store.session == nil` 时调用 `verifyUsingNAS`，网络或 `dsmSession.baseURL` 变化后不会失效 `cachedURLSessions` 或重选外网 `domain:port` 重建 `AudioStationStore.session`，`playbackQueue` 也直接沿用旧私网 `session.baseURL`。
     4. [LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift) 未在网络切换或切至蜂窝时为 Audio Station 重算运行时外网候选。
   - 改动（不修改用户保存端点，不放宽 TLS 证书校验）：
     - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)：新增 `Notification.Name.playbackNetworkDidChange`，在 `PlaybackNetworkObserver` 路径或网络类型变化时异步广播。
     - [NastartApp.swift](../../../../ios/Nastart/Nastart/App/NastartApp.swift)：在前台激活状态下收到 `.playbackNetworkDidChange` 立即触发 `appDataStore.monitorConnectivity(using: connectionStore)`。
     - [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)：扩展 `DSMSession.replacingConnection(baseURL:endpoints:actualRoute:)`；完善 `sessionByClearingStaleLANIfNeeded` 与 `pruneStaleLANAddressIfNeeded`，当当前为私网 `baseURL` 且存在非私网 `primaryDomain`/`publicAddress` 时恢复回原外网域名+端口（保留原 `sid`/`allowsSelfSignedCertificates` 与 `authenticationGeneration`）并清除过期 LAN。
     - [AudioTrackMetadata.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioTrackMetadata.swift)：新增纯决策器 `AudioStationEndpointResolver.resolveTarget`，在 `.cellular`（或 DSM 已退出 LAN 并切换至外网端点）且当前目标仍为私网时回选 `primaryDomain ?? publicAddress`，在 `.wifi`/`.wired` 保持原有选路。
     - [LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift) 与 [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)：监听 `.playbackNetworkDidChange`、DSM `baseURL`/外网端点变化及 `preferredServer`；触发 `AudioStationStore.refreshEndpointIfNeeded` 清理 `cachedURLSessions`、中止过期 LAN 校验并以 `ServiceCertificatePolicy.allowsBypass` 按目标端点重新核验重建 `AudioStationSession`；`playbackQueue` 亦在起播前核对若当前会话仍为私网但已解析出非私网外网目标则即时同步失效旧连接并切至外网路线（`routePrivate=no`）。

3. **脱敏且诚实区分「请求策略 / 实际 HTTP 响应 / 解码器音轨」规格遥测**
   - [AudioTrackMetadata.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioTrackMetadata.swift)：新增 `AudioDecodedTrackSnapshot` 与 `AudioStreamSpecTelemetry`：
     - `requestedDetails` 仅记录配置策略与脱敏目标（`requestedExtension`、`requestedDelivery`、`requestedPolicyBitrateKbps` 仅在 `.transcodeMP3` 标为策略 `"320"`、`network`、`routePrivate`、`target` 经 `DiagnosticLogStore.redactedURL` 脱敏、`cacheMs`）。
     - `decodedDetails` 仅读取真实解码器音轨字段（`decodedCodec`、`decodedSampleRateHz`、`decodedChannels`、`decodedBitrateBps`、`bitrateSource`）；当解码器未提供或为 `0` 时显式记录 `"unknown"` 与 `"unavailableInDecoder"`，绝不以 `320k` 策略或 `.mp3` 扩展名冒充实测码率。
   - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift) & [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) & [Localizable.strings (en)](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) / [Localizable.strings (zh-Hans)](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)：
     - `AudioPlaybackSession.play()` 对非 `127.0.0.1` 的 HTTP/HTTPS 音频流后台启动轻探针 `MediaPlaybackProbe.run`，记录实际 HTTP `status`、`mime`、`contentLength`、`acceptRanges`、`contentRange`、`originChanged`；首次进入播放时钟推进时读取 `player.media?.tracksInformation` 上报 `diagnostics.media.audio_stream_decoded`；
     - `diagnostics.media.audio_seek_settled` 显式附加 `clockMetric=vlcClockSettleOnly` 与 `audioOutputLatencyMeasured=no`，区分 VLC 播放时钟落地与真实扬声器出声延迟。

---

## 2. 本轮实跑验证（均在最后一次产品代码改动后执行）

| 检查项 | 环境 / 目标 | 结果与实测明细 |
| :--- | :--- | :--- |
| `swift test --package-path ios/Nastart/Packages/NetworkMedia` | macOS SwiftPM | **450 项执行（6 跳过，0 失败）** |
| iPhone 13 定向单元测试 (`AudioLyricsTests` + `MediaPlaybackQueueTests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` (iOS 26.5) | **62/62 通过**（含新增 `testWiFiToCellularPrunesLANAndRebuildsAudioStationSessionWithoutMutatingEndpointsOrCertPolicy` 与 `testAudioStreamSpecTelemetrySeparatesRequestedPolicyFromDecodedTrack`） |
| iPhone 13 关联切网单测与音频 UI (`TaskNotificationTests` + `OfflineMediaUITests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` | `TaskNotificationTests` **11/11 通过**；`OfflineMediaUITests` **3/3 通过**（`testAudioNowPlayingKeepsControlsAndQueuePosition`、`testAudioMainStageQuickControlsAndFavoriteAction`、`testAudioNowPlayingOutputUsesLocalizedLabels`） |
| iPad 音频 UI 测试 (`OfflineMediaUITests`) | Simulator `3488A178-6D7D-41ED-9A65-04D473854CE0` (iOS 27.0) | **2/2 通过**：横屏核验 `audio.player.airplay_quick` 与 `audio.player.more_menu` 可点击存在、切换歌词/队列时底部 `play` Y 坐标偏移 ≤ 2pt、`.landscapeLeft → .portrait → .landscapeRight` 旋转保持状态与按钮可见；`testAudioMainStageQuickControlsAndFavoriteAction` 通过 |
| `Nastart` Generic iOS Release 编译 | `generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |
| `NastartTV` Generic tvOS Release 编译 | `generic/platform=tvOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |

---

## 3. 待 Muse 真机后续验收项（未实测项不标通过）

- **iPhone 13（iOS 16.3.1）**：使用最新工作树重签保数据安装后，实测从家用 Wi-Fi 切到 4G 新起播《夜曲》，核对日志中端点重选为原保存 DSM `domain:port`、`routePrivate=no`、`MediaPlaybackProbe` 实际 HTTP 响应与 `audio_stream_decoded` 解码规格（验证起播不再停在 `00:00`）。
- **iPad（iPadOS 26.6）**：核对横屏主播放器顶栏快捷 AirPlay 按钮位置/可点击性、切换歌词/队列及横竖屏旋转时主控不变位、更多菜单入口完整。
- **既有未覆验项（保持未测状态）**：iPhone 18（iOS 27.0）、Navidrome 服务端喜欢/歌单边界、长无损音轨、冷门格式（`APE`/`WMA`/`DSF`/`DTS`/非 faststart `M4A`）真机实声、Apple TV（待 4016 恢复后验三入口与实体遥控）。
