# 2026-12-07 统一音频第 3C 批回执登记与同曲转码封面 / TLS 关联 / 缓冲暂停修补

> 基于 `/Users/lagransun/workspace/Nastart` 完整工作树接续 [MUSE-2026-12-07-BATCH-03C-SEEK-DEVICE-RECEIPT.md](MUSE-2026-12-07-BATCH-03C-SEEK-DEVICE-RECEIPT.md)；保留已通过批次（iPad A16 队列旋转与输出、第 3 批全曲库切换、第 3B 批四层流规格独立展示）；未覆装真机，未修改真实 NAS 文件、歌单、凭据、端点或证书策略。

---

## 1. 第 3C 批真机通过项登记（iPhone 13 · iOS 16.3.1）

- **签装与偏好核对**：`main@9f6f095ceeb536ad1a2071d2000c45e148f57093` + 工作树构建（主程序 / ZIP / IPA 同为 `a9f281b18332c5fcc8e549408126eed3823b28e3c2be42c7b13157a29120aef7`），15:28:38 保数据覆盖安装完成并无参数启动，44 个偏好键保持一致，收尾恢复原 `transcodeMP3` 偏好。
- **Audio Station《夜曲》拖条实时预览与歌词定位**：
  - `320k MP3`（`206 audio/mpeg` / `44.1 kHz / 2 ch / 320 kbps`）：拖拽 `00:25 → 02:18 → 02:38` 松手继续，歌词跳 `03:08 → 03:13` 保持播放，**`vlcClockSettleOnly` 10 / 37 ms**；
  - `直通 FLAC`（`206 audio/x-flac` / `44.1 kHz / 2 ch`）：拖拽 `00:19 → 02:16 → 02:37` 松手落 `02:38`，暂停态歌词 `02:43 → 02:32` 保持暂停，**`vlcClockSettleOnly` 6 / 0 ms**。
  - 上述结果仅代表手势预览取样及 VLC 时钟落地，不作物理扬声器实际出声延迟。

---

## 2. 本轮实机差异根因定位与最小修补

1. **同曲转码占位图 vs 直通有封面（同曲同授权、禁止跨歌/跨授权兜底）**
   - **根因**：`AudioStation` 在 `transcodeMP3` / `transcodeWAV` 下实时转码输出不携带原 FLAC `METADATA_BLOCK_PICTURE`，`cover.cgi`（`getsongcover` / `getcover`）缺图或因目录缺 `albumArtist` 返回 `nil`/404 时即落为占位；既有 `playedAlbumArtwork` 亦受专辑版次校验阻挡而未复用单曲已解码封面。
   - **修补**：
     - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)（`AudioStationPlaybackMetadata`）与 [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)（`AudioStationStore`）新增按 `(session.baseURL, username, authorizationGeneration, songID)` 严格隔离的同曲缓存 `playedSongArtwork`，以及仅在 `mode != .directPassthrough` 时注入、指向同授权同一 `songID` 直通流的 `embeddedTagFallback`；切账号或重授权立即随 `invalidatePlayedArtworkProofs()` 失效，绝不跨歌或跨授权兜底。
     - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)（`AudioPlaybackTrack`）扩展 `onFirstPlaybackClock` 触发条件（兼容单曲缓存），当转码流自身无内嵌图且 `artwork-song` / `artwork-album` 均未命中时依次核对同曲同授权缓存及 `embeddedTagFallback`（仅读原流文件头元数据前缀），并输出 `artwork-route-source` / `artwork-same-song-fallback` 轨迹。

2. **Wi-Fi 同窗 `pin_mismatch` 与两路 `206` 探针请求关联（不放宽校验、不预判绕过）**
   - **根因**：`CertificatePinStore.acceptPresentedCertificate` 此前仅记录 `details["target"] = host:port`（未脱敏主域名且无阶段与 `requestID`），无法区分是后台连接、`DSMClient` 还是媒体流探针拒绝；同时 `MediaProbeTrustDelegate`、`ISOPlaybackAdapter` 与 `JellyfinCertificateTrustDelegate` 在 `allowsSelfSignedCertificates == true` 时若固定指纹校验返回 `nil`，曾误落回 `.performDefaultHandling`。
   - **修补**：
     - [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)：新增 `TLSPinDiagnosticsContext`，在 `diagnostics.certificate.pin_mismatch` 记录脱敏 `target`（经 `DiagnosticLogStore.redactedURL` 处理）、`stage`、`requestID`、`systemTrusted` 与 8 位十六进制 `storedPinPrefix` / `presentedPinPrefix`。
     - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)、[AudioTrackMetadata.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioTrackMetadata.swift)、[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)、[DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift)、[AgentClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/AgentClient.swift)、[ISOPlaybackAdapter.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/ISOPlaybackAdapter.swift)、[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)、[Localizable.strings (en)](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) & [Localizable.strings (zh-Hans)](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)：全链路透传 `stage` 与 `requestID`，`MediaProbeTrustDelegate`（以及 `ISOPlaybackAdapter` / `JellyfinCertificateTrustDelegate`）在 `allowsSelfSignedCertificates == true` 且校验失败时严格调用 `.cancelAuthenticationChallenge` 并记录脱敏 `diagnostics.media.probe_tls_decision`。

3. **缓冲中暂停与恢复保护及指标分层回归**
   - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：`AudioPlaybackSession.syncState()` 新增 `if isPausedByUser && player.isPlaying { player.pause() }`，防止 `MobileVLCKit` 在 `.opening` / `.buffering` 忽略早先 `pause()` 后在首包到达时偷播；恢复后正常推进时钟。
   - [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift)：为 `AudioMultiFormatHTTPFixtureServer` 增加确定性响应门控 `holdsResponsesUntilReleased`，新增：
     - `testPauseDuringInitialBufferingKeepsDecoderPausedThenResumesCleanly`（含 `clockMetric=vlcClockSettleOnly` 与 `audioOutputLatencyMeasured=no` 断言）；
     - `testAudioStationTranscodeUsesSameSongEmbeddedArtworkWithoutCrossSongOrCrossAuthFallback`；
     - `testCertificatePinMismatchLogsRedactedRequestCorrelationWithoutBypass`。

---

## 3. 最终验证结果（最后一次代码改动后执行）

| 检查项 | 环境 / 目标 | 结果与实测明细 |
| :--- | :--- | :--- |
| iPhone 13 单元测试 (`NastartTests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` (iOS 26.5) | **100/100 通过（0 失败）**：`AudioLyricsTests` **49/49**、`MediaPlaybackQueueTests` **21/21**、`MiniPlayerTests` **16/16**、`TaskNotificationTests` **11/11**、`CertificatePinStoreTests` **3/3** |
| iPhone 13 音频 UI (`OfflineMediaUITests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` | 定向 **4/4 通过（0 失败）** |
| iPad 音频与旋转 UI (`OfflineMediaUITests`) | Simulator `3488A178-6D7D-41ED-9A65-04D473854CE0` (iOS 27.0) | 定向 **3/3 通过（0 失败）** |
| `Nastart` Generic iOS Release 编译 | `generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |
| `NastartTV` Generic tvOS Release 编译 | `generic/platform=tvOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |

---

## 4. 继续保持待验项（未改动/不重做既有已过项）

- **真机**：自然私网 `Wi-Fi(private) → 4G` 三态选路与 `pin_mismatch` 请求关联、同曲 `320k` 转码封面显示与轨迹、缓冲中暂停/恢复、实际扬声器出声；
- **Navidrome**：有效原生授权会话下真实 `timeOffset` 转码跳转、服务端喜欢与可写/只读歌单边界；
- **Apple TV / iPhone 18 Pro Max**：当前均为 CoreDevice `4016` 环境阻塞（不作产品定位失败），恢复连接后按同源码补齐 TV 三入口/实体遥控/实声与 iPhone 18 验收；
- **真实高码率长无损与冷门真实格式（`APE`/`WMA`/`DSF`/`DTS`/非 faststart `M4A`）**：仍缺授权目录真样本。
