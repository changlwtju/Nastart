# 2026-12-07 统一音频第 3C 批：转码 `timeOffset` 寻址、交互定位流畅度与冷门格式/非 faststart M4A 验证

> 基于 `/Users/lagransun/workspace/Nastart` 完整工作树接续；保留已通过的 iPad A16 队列旋转与「更多 → 音频输出」、第 3 批全曲库切换与第 3B 批 iPhone 13 四层流规格实屏结果；未自动部署真机、未改动真实 NAS 文件/账号/端点/歌单/证书策略。

---

## 1. 核心改动

1. **Subsonic / Navidrome 实时转码 `timeOffset` 寻址（双端打通）**
   - [SubsonicClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SubsonicClient.swift)：`streamURL(_:songID:mode:timeOffset:salt:)` 新增可选 `timeOffset: Int? = nil`，仅在 `mode != .raw` 且 `timeOffset > 0` 时追加 `timeOffset` 查询参数（`.raw` 与 `<= 0` 不污染请求参数）。
   - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift) & [NavidromeStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeStore.swift)：`MediaPlaybackRequest` 新增 `audioTranscodeSeekURL`，`NavidromeStore` 在转码模式下注入按秒偏移构造的请求。
   - [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) & [TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift)：`TVAudioTrackRequest` 同步接入 `transcodeSeekURL`；`TVAudioPlaybackSession` 当引擎判定不可 seek（或回跳至当前 `timeOffset` 之前）且具 `transcodeSeekURL` 时自动重载转码段并保持 `streamBaseOffsetSeconds` 时钟对齐与原始播放/暂停意图。

2. **音频交互定位响应、滑块实时预览与缓冲/时钟节流优化**
   - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：
     - **进度条拖拽实时预览**：`DedicatedAudioPlayerView.progressControls` 在拖拽中实时显示 `scrubPosition * session.durationSeconds` 时间，无需松手并等待底层缓冲落地即可获得即时时码反馈。
     - **实时转码与起播未就绪兜底**：`AudioPlaybackSession` 新增 `httpProbeSummary?.statusCode == 206` 识别；当服务器仅返回无 `Range` 的实时转码 `HTTP 200 chunked` 流时（即使 VLC 将缓存误报为 `isSeekable`），优先走 `audioTranscodeSeekURL`（`timeOffset`）跳转并保持 `streamBaseOffsetSeconds` 及暂停状态；起播 `.opening` / `.buffering` 期间点击歌词或拖拽也会排队并在可寻址时自动补投（不改变无数据 `--audio-unseekable` 禁用状态）；同时修复 `togglePlayback()` 在缓冲中按暂停无响应的问题。
     - **纯音频缓存与调度降噪**：将 `AudioPlaybackSession` 纯音频 `:network-caching` / `:file-caching` 从 `250 / 400 / 800 ms` 调优至本地 `150 ms` / 内网 `250 ms` / 外网 `500 ms`，`TVAudioPlaybackSession` 纯音频 `probesize` 调优为 `512 KB` / `maxAnalyzeDuration 800 ms`；iOS 主线程 `updateNowPlaying()` 在常规计时回调改为最低 1 秒节流，Seek/状态变化时仍即时同步。
   - [MediaPlaybackQueue.swift](../../../../ios/Nastart/Nastart/Playback/Core/MediaPlaybackQueue.swift)：`AudioSeekCoordinator.recommendedHoldDuration(isLocalFile:isPrivateNetwork:)` 为本地 `1.5s` / 内网 `2.5s` / 外网 `4.0s` 提供自适应乐观保持窗口，消除远端 HTTP Range 定位超过 1.5s 时时钟与歌词高亮回弹闪烁。

3. **冷门格式与非 `faststart` `M4A` 离线解码/定位回归**
   - [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift)：新增 `AIFF`（`s16b`）、`WMA`（`WMA2` in ASF）、`DTS`（`dca`）、**非 `faststart` `M4A`**（`moov` 位于 `mdat` 之后）与 `DSF`（DSD64 `352.8 kHz`）合成夹具的本地 HTTP `206` 解码与歌词 Seek 回归；并升级 `AudioMultiFormatHTTPFixtureServer` 支持真实 `Transfer-Encoding: chunked` 流式无 Range 响应以验证 Navidrome 实流 `timeOffset=42` 与暂停态 `timeOffset=95` 保持意图。
   - [SubsonicClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/SubsonicClientTests.swift)、[MediaPlaybackQueueTests.swift](../../../../ios/Nastart/NastartTests/MediaPlaybackQueueTests.swift)、[TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：补齐 `timeOffset` URL 参数规则、自适应 hold 窗口及 tvOS `transcodeSeekURL` 回归。

---

## 2. 本轮实跑验证（最后一次代码改动后执行）

| 检查项 | 环境 / 目标 | 结果与实测明细 |
| :--- | :--- | :--- |
| `swift test --package-path ios/Nastart/Packages/NetworkMedia --no-parallel --filter "Subsonic\|Audio\|Discovery\|LocalMetadata\|Service"` | macOS SwiftPM | **78/78 通过（0 失败）**（含 `testSubsonicStreamURLIncludesTimeOffsetOnlyWhenTranscodingAndPositive`） |
| iPhone 13 单元测试 (`NastartTests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` (iOS 26.5) | **94/94 通过（0 失败）**：`AudioLyricsTests` **46/46**（`testAudioColdFormatsAndNonFaststartHTTPDecodeAndSeek` 5 种格式 `0 ms` VLC 时钟落地 + `testAudioMultiFormatHTTPDecodeAndSeekLatencyBenchmarks` 7 格式全过 + `testLiveTranscodeStreamSeeksViaSubsonicTimeOffsetAndPreservesPauseIntent` 通过）、`MediaPlaybackQueueTests` **21/21**、`MiniPlayerTests` **16/16**、`TaskNotificationTests` **11/11** |
| iPhone 13 音频 UI (`OfflineMediaUITests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` | 定向 **4/4 通过（0 失败）** |
| iPad 音频与旋转 UI (`OfflineMediaUITests`) | Simulator `3488A178-6D7D-41ED-9A65-04D473854CE0` (iOS 27.0) | 定向 **3/3 通过（0 失败）** |
| tvOS 单元测试 (`NastartTVTests`) | Simulator `79C34677-305D-44BD-9D8F-61D404FA3C13` (`tvOS 27.2`, `ARCHS=arm64`) | **112/112 通过（0 失败）**（含 `testTVNavidromeTranscodeSeekURLWiringAndDisabledWhenRaw`） |
| tvOS 音频 UI (`NastartTVUITests`) | Simulator `79C34677-305D-44BD-9D8F-61D404FA3C13` | 定向 **4/4 通过（0 失败）** |
| `Nastart` Generic iOS Release 编译 | `generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |
| `NastartTV` Generic tvOS Release 编译 | `generic/platform=tvOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |

> 注：未加过滤运行全量 `swift test --package-path ios/Nastart/Packages/NetworkMedia` 时，与音频无关的 `TransportIntegrationTests.testRealHTTPBasicChallengeAndDepthOne` 在本机回环窗口超时卡滞（已取消，未计入通过）；音频与 Subsonic 全部 78 项通过。

---

## 3. 仍待真机与后续条件

- **iPhone 13 (`iOS 16.3.1`) / iPhone 18 (`iOS 27.0`, 当前 `4016`) / Apple TV (`tvOS`, 当前 `4016`)**：真实 Wi-Fi(private) → 4G 选路、失信证书阻断、真实 NAS/Navidrome 实测定位延迟与扬声器实际出声；
- **Navidrome 原生授权曲库**：服务端喜欢/歌单边界与真实转码 `timeOffset` 跳转体验；
- **真实样本补充**：真实高码率长无损、`APE` 与实文件 `DSF`/`WMA`/`DTS`/非 faststart `M4A`；
- **CarPlay（第 4 批）**：仍待 `com.apple.developer.carplay-audio` Entitlement 获批与 Provisioning Profile 配妥后接入（未擅自修改 `.entitlements`）。
