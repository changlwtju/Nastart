# 2026-12-09 PX-03 `localHLS` 媒体段吞吐累计与跨 Trace 关联修复

- 依据回执：[MUSE-2026-12-09-PX03-REAL-HLS-DOWNSHIFT-AND-RECOVERY.md](./MUSE-2026-12-09-PX03-REAL-HLS-DOWNSHIFT-AND-RECOVERY.md)（`iPhone 13` Debug `a1a43a65…`）
- 当前状态：**代码修正与离线／模拟器／通用 Release 编译已通过；源码已更新于既有装机 `a1a43a65…` 之上，真机实测待 Muse 基于当前工作区重签保数据装机后复验**

## 1. 现场问题与根因定位

在《冰与火之歌S01》S1E1《凛冬将至》真机限速实验中，`iPhone 13`（`a1a43a65…`）触发并落地了真实的 `20 → 1 Mbps` `localHLS` 降档（原片 `584710D5` → 降档 `7311D7F3`）。于 `09:23:25.527` 触发 `debugThrottleRestored` 撤限后持续播放约 `85s`（AVPlayer 时钟推进至 `127.5s`、前向缓冲约 `8s`、冷却已结束且 `predictiveEligible=true`），但 `deliveryCapacity` 与 `predictiveDeliveryCapacity` 始终维持 `unknown`，未触发任何升档申请或替换。

排查源码与现场传输统计确认四处根因：

1. **单段 HLS 切片低于全局吞吐记录门槛且无分轨拒绝日志**：`7311D7F3` 撤限后共有 `22` 次 `hlsRole=segment` HTTP `200` 传输完成，单段体积 `498,952–584,492` 字节（约 `0.5 MB`）、主动传输时长 `96–185 ms`。`PlaybackRecentThroughputStore.record` 对单次传输要求 `bytes >= 1_048_576` 且 `seconds >= 0.25`，而 `bodyWindowSampler` 又明确跳过 `isHLSChildRequest`，导致全部媒体段被静默丢弃、新 `traceID` 零吞吐入账。
2. **多段累计证据新鲜度时间戳偏差**：`Estimate.predictionEvidenceUptime` 取首条样本时间 `observations.first?.uptime`。在每 ~`12s` 一批的复合 HLS 采样节奏下，连续多批达到策略检查窗口时首样本时间易超过既定时间窗。
3. **AVPlayer 无 `bufferTargetSeconds` 导致缓冲区余量检查缺口**：`GreenfieldVideoPlayerView` 的 `readRuntimeTelemetry` 仅能给出 `bufferedAheadSeconds`，`bufferTargetSeconds` 为 `nil`，旧逻辑在无 target 时未作具体余量门槛校验。
4. **未区分缓存/回环/非 2xx/Debug 限速及缺少跨 Trace 关联字段**：`urlSession(_:task:didFinishCollecting:)` 未显式识别 `localCache`、回环宿主、非 `2xx` HTTP 状态及 `DebugMediaDeliveryThrottle.isCurrentlyThrottling`；同时 `584710D5 → 7311D7F3` 切换前后缺少显式父子 `traceID` 关联字段。

## 2. 本轮代码改动（未放宽升档与全局单段门槛）

1. **`ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift`**
   - 保留 `PlaybackRecentThroughputStore.record(...)` 全局单次传输硬门槛（`>= 1_048_576 B` 且 `>= 0.25 s`、`backpressure < 0.1 s`），新增 `@discardableResult TransferSampleOutcome`（`recorded` / `accumulated` / `rejected`）。
   - 新增 `recordHLSSegment(traceID:bytes:seconds:backpressureSeconds:now:isLoopbackHost:isLocalCacheHit:httpStatusCode:)`：显式拒绝回环宿主、`localCache`、非 `2xx` HTTP 状态以及 `backpressure >= 0.1 s`；在通过校验的同 `traceID` 媒体段上仅累计主动传输 `bytes` 与 `seconds`（排除段间播放空闲间隔，超过 `60s` 陈旧桶清空），当累计达到 `segmentCount >= 2 && totalBytes >= 1_048_576 && totalActiveSeconds >= 0.25` 时记为复合样本 `.recorded(bitrate:)`，并按 `isLowerBound: true` 仅提升 `routeLowerBound`（不污染 `routeCapacity` 绝对峰值）。
   - `PlaybackRecentThroughputStore.Estimate` 新增 `latestEvidenceUptime: TimeInterval?`。
   - `PlaybackAdaptiveUpshiftPolicy.sample` 维持高稳定门槛：检查 `now - evidenceUptime <= 15`（且 `>= startedAt`），且要求 `aheadSeconds != nil`（存在 `targetSeconds` 时 `>= targetSeconds * 1.25`，`AVPlayer` 无 target 时须 `>= 5.0 s`）。
2. **`ios/Nastart/Nastart/Features/Devices/DevicesView.swift`**
   - 新增 `DebugMediaDeliveryThrottle.isCurrentlyThrottling`（`#if DEBUG`）。
   - `urlSession(_:task:didFinishCollecting:)` 显式区分并记录 `networkLibraryBridge`、`startupPrimer`、`preparedOriginalWindow`、`debugThrottleActive`、`clientFinishedOrSuperseded`、`playlistManifest`、`nonSegmentHLSChild_\(hlsRole)`、`loopbackOrigin`、`localCache`（`transaction.resourceFetchType == .localCache`）、`nonSuccessStatus_\(status)`、`missingHTTPStatus`、`missingTiming`；将合法 `isHLSSegment` 路由至 `recordHLSSegment(...)`，并在 `diagnostics.media.proxy_transfer_finished`（`stage: "urlSessionTaskMetrics"`）补充 `httpResourceFetchType` 与 `throughputOutcome`。
3. **`ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift`、`LaunchpadView.swift`、`GreenfieldVideoPlayerView.swift`**
   - `MediaPlaybackRequest` 新增 `parentPlaybackTraceID: String?` 及 `applyingParentTraceID(_:)`；`adaptiveFallbackRequest` 与 `adaptiveUpgradeRequest` 写入 `parentPlaybackTraceID: sourceTraceID`。
   - `playback_downshifted`、`playback_upshifted`、`playback_upshift_failed` 记录 `parentPlaybackTraceID`；`automatic_downshift_requested` / `automatic_upshift_requested` 记录 `playbackTraceID` 并将 `latestEvidenceUptime ?? predictionEvidenceUptime` 传入 `upshiftPolicy.sample`；`replacement_committed` 补充 `fromTraceID`、`toTraceID`、`parentTraceID`。
4. **`ios/Nastart/NastartTests/PlaybackNextCoreTests.swift`**
   - 新增 `testHLSSegmentThroughputAccumulationExclusionsAndParentTraceCorrelation`：回放 `498,952–584,492 B` / `0.096–0.185 s`（含 `6s` 段间空闲）的 Muse 真实段序列、排除回环/本地缓存/`503`/高背压、校验全局 `record` 门槛未被放宽、`targetSeconds == nil` 时 `8.0 s` 通过与 `4.5 s` 拒绝，以及 `parentPlaybackTraceID` 串联保持。

## 3. 最终编辑后离线／模拟器／编译验证

1. **iPhone 13 模拟器过滤单测**：`xcodebuild test -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -destination "id=FB419079-E9C7-40A0-97D9-7F884CED5777" -only-testing:NastartTests/PlaybackNextCoreTests -only-testing:NastartTests/MediaPlaybackQueueTests -only-testing:NastartTests/MiniPlayerTests -only-testing:NastartTests/AudioLyricsTests -only-testing:NastartTests/SFTPTransportTests`
   - 结果：`Executed 604 tests, 1 skipped (testPiPRestoreAndCloseHaveDifferentSessionLifetimes), 0 failures`（`PlaybackNextCoreTests` `511` 含 1 跳过、`AudioLyricsTests` `52`、`MediaPlaybackQueueTests` `21`、`MiniPlayerTests` `16`、`SFTPTransportTests` `4`）。
2. **Apple TV 4K 模拟器单测（`NastartTVTests`）**：`Executed 126 tests, with 0 failures`（`** TEST SUCCEEDED **`）。
3. **双端通用 `Release` 编译（`CODE_SIGNING_ALLOWED=NO`）**：`generic/platform=iOS` 与 `generic/platform=tvOS` 均 `** BUILD SUCCEEDED **`。

## 4. 真机待验边界（保持未关闭）

- 当前真机 `iPhone 13` / `iPad A16` 装机版本为 `a1a43a65…`（先于本次修改），须由 Muse 基于当前工作区重新签名保数据覆装后，重测 `PX-03`：
  1. `20 → 1 Mbps` 降档、撤限后 `localHLS` 媒体段吞吐写入新 `traceID`（`recordHLSSegment` 累计入账与 `httpResourceFetchType` / `throughputOutcome` 字段）、升档申请与实际升档落地、以及原片→降档→升档跨 trace `parentPlaybackTraceID` / `fromTraceID` / `toTraceID` 完整串联；
  2. 降/升档全流程音轨与字幕保持、固定清晰度锁定不触发自动升降档、波动限速 `120s` 锁顶防回荡；
  3. 其余既有真机项（Apple TV 多来源队列/3 秒规则/片尾/HDMI、真实 SMB 重解析点/生产 NAS、以及音频现场实声/Navidrome 跨端）继续待 Muse，不得凭离线单测关闭。
