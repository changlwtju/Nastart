# 2026-12-09 PX-03 逐门槛诊断、AVPlayer Handoff 缓冲释放与 Greenfield 清晰度恢复

- 依据回执：[MUSE-2026-12-09-PX03-HLS-CAPACITY-DEVICE-RETEST.md](./MUSE-2026-12-09-PX03-HLS-CAPACITY-DEVICE-RETEST.md)（`iPhone 13` Debug `34535cdc…`）
- 当前状态：**代码修正、159s 真机波形与 1 Mbps 小段累计单测、及双端模拟／通用 Release 构建已通过；源码已更新于 `34535cdc…` 之上，真机升档落地／固定档隔离／音字幕保持／防回荡待 Muse 重签保数据装机复验，不关闭 `PX-03` 或任何真机待验项**

## 1. 对本窗三项真机现象的核查归因

1. **旧 trace `70E5E366` 含 `42,305,199 bps` 样本为何选到 `20 -> 12 Mbps`**
   - 原片直放起点 `70E5E366` 的回退预算 `compatibilityFallbackInitialBitrate` 取 `min(assessedRendition == nil ? maxBitrate : renditionCeiling, 20_000_000) = 20_000_000`（[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift#L9163-L9165)）。
   - `PlaybackAdaptiveBitratePolicy.target(currentCeiling: 20_000_000, capacity: ..., networkKey: ...)` 计算 `limit = min(currentCeiling - 1, safeCapacity ?? unknownCapacityLimit)`（[PlaybackPlanningPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift#L1440-L1446)）。即使旧 trace `samples` 中仍保留限速前的 `42,305,199 bps` 合格完成样本（`safeCapacity = 21,152,599`），`limit` 仍被强约束为 `currentCeiling - 1 = 19_999_999`，其在 `ladder`（`30M / 20M / 12M / ...`）中的下一档即为 **`12_000_000`（12 Mbps）**；这是「每次重试必须选中更低一档、即使旧容量样本偏高」的设计保证。
2. **撤限后 159s 容量恢复但无升档申请的真实机制**
   - `41` 个 `networkLoad` 媒体段（`4,598,104–5,819,728 B`）已全部正常 `recorded`，使 `deliveryCapacity` 与 `predictiveDeliveryCapacity` 脱离 `unknown`；但这些单段已超越 `1 MiB` 门槛，均直接走单传 `recorded`，**并未覆盖 `1 Mbps` 小片段 `accumulated -> recorded` 累计支线**。
   - 同时发现两重直接导致 AVPlayer 前向缓冲周期性跌破 `5.0 s` 的代码锁闭与可观测缺口：
     1. [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) `installPlayerItem` 在采纳预热后的 `preparedPlayer` 时设 `avRetainsHandoffBuffer = true` 及 `item.preferredForwardBufferDuration = 3`（3 秒交接保护），而 `handleTimeControlStatus(.playing)` 仅在 `!avRetainsHandoffBuffer` 时才将 `preferredForwardBufferDuration` 恢复为 `0`（自动策略），导致交接后整个 `159s` `localHLS` 播放期间 `AVPlayer` 被持续锁在 `3` 秒前向缓冲上限。`AVPlayer` 在缓冲超出 `3s` 后停止预取，每约 `4–9s` 回落至 `3–4.8s` 后再拉取下一个 ~4s 分片，使 `107` 条 `predictiveEligible=true` 巡检中出现 `20` 条 `< 5.0 s`、最长连续达标仅 `~9.524 s`，不断打断 `18s` 健康窗。
     2. 原 `readRuntimeTelemetry` 未输出 `loadedRangeCount`、`nextRangeGapSeconds` 与 `preferredForwardBufferSeconds`，且 `PlaybackAdaptiveUpshiftPolicy.sample` 未结构化返回每轮阻断门槛，现场无法区分是分段缝隙、采样新鲜度、冷却、持续健康重置还是候选选择或 120s 防回荡锁顶。
3. **Greenfield 播放页缺少「清晰度」入口**
   - [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 两条 `SharedBuiltInPlayerView` 分支（KSPlayer 与 AVPlayer）均显式传入 `qualityChange: nil`，导致共享 UI `qualityChange != nil && !request.qualityOptions.isEmpty` 条件不成立，隐藏了菜单内 `4k.tv`（「清晰度」）入口。

## 2. 本轮代码与回归改动（所有既定门槛零放宽）

1. **[PlaybackPlanningPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift)**
   - **逐门槛结构化诊断（不降低任何门槛）**：`PlaybackAdaptiveUpshiftPolicy` 新增 `GateFailureReason`（区分 `dwellNotMet`、`cooldownActive`、`capacityUnknown` / `evidenceMissing` / `evidencePredatesStream` / `evidenceStale`、`reserveUnknown` / `reserveBelowTarget` / `reserveBelowFloor`、`runtimeDemandExceedsCapacity`、`noUpgradeCandidate`、`sustainingHealthWindow`、`triggered` 等）与 `Evaluation`（包含 `dwellElapsedSeconds`、`cooldownRemainingSeconds`、`evidenceAgeSeconds`、`requiredAheadSeconds`、`healthyElapsedSeconds`、`previousHealthyRunSeconds`、`reserveResetCount`、`candidate`、`maxAllowedCeiling`）。原有 `sample(...)` 直接委托 `evaluate(...).target`；保留 `45s` 驻留/冷却、`18s` 健康窗、`<= 15s` 新鲜度、`5.0s` / `1.25x` 缓冲门槛与 `120s` 防回荡锁顶不变。
   - **手动切换清晰度协调**：`PlaybackSourceChangeCoordinator` 新增 `Change.quality(String)`、`Target.qualityID: String?` 与 `Live.qualityID: String?`，保持当前流连续播放完成候选预热与对齐（`holdsPlayback == false`），支持与当前 `selectedQualityID` 去重、返回当前档取消、及打断 `.automatic` 升降档任务。
2. **[GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) & [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)**
   - **释放 Handoff 后的 3 秒缓冲锁定**：`handleTimeControlStatus(.playing)` 在 `!avInitialSeekPending` 时清除 `avRetainsHandoffBuffer = false` 并恢复 `item.preferredForwardBufferDuration = 0`，同时在 `handleItemStatus(.readyToPlay)` 完成 `afterResume` 快照后同步补检 `handleTimeControlStatus(player.timeControlStatus)`，防止预热前已处于 `.playing` 状态时漏失恢复；`readRuntimeTelemetry` 补充输出 `loadedRangeCount`、`nextRangeGapSeconds` 与 `preferredForwardBufferSeconds`（不把 `3.0s` 伪造为 `bufferTargetSeconds`）。
   - **1 Hz 逐门槛日志**：`#if DEBUG` 下 `automatic_prediction_decision` 增加 `upshiftGate`、`upshiftCandidate`、`upshiftDwellElapsedSeconds`、`upshiftCooldownRemainingSeconds`、`upshiftEvidenceAgeSeconds`、`upshiftRequiredAheadSeconds`、`upshiftHealthyElapsedSeconds`、`upshiftPreviousHealthyRunSeconds`、`upshiftReserveResetCount`、`upshiftMaxAllowedCeiling`、`loadedRangeCount`、`nextRangeGapSeconds`、`preferredForwardBufferSeconds`、`selectedQualityID`。
   - **恢复 Greenfield 固定档清晰度入口**：`GreenfieldVideoPlayerView` 的 KSPlayer / AVPlayer 两分支均接入 `qualityCallback`（依托 `uiRequest.qualityRequestLoader` 经 `PlaybackSourceChangeCoordinator` 切换，记录 `quality_switch_requested`、`replacement_committed` 及 `diagnostics.media.quality_switch_ready` / `quality_switch_failed`）；[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 补充 `playback.qualityMenu` / `playback.qualityOption.<id>` 无障碍标识，并在 `qualityRequestLoader` 中串联 `applyingParentTraceID(playbackTraceID)`（证书策略与音字幕继承不变）。
3. **[PlaybackNextCoreTests.swift](../../../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift)**
   - 新增 `testMuse159SecondWaveformPerGateAttribution1MbpsAccumulationAndQualitySwitchCoordination`：覆盖 `70E5E366` `42,305,199 bps -> 12 Mbps` 选择、159s / >=100 eligible / >=18 次 `< 5.0 s`（最大连续 `< 18 s`）波形永不误触发、`dwellNotMet`/`cooldownActive`/`evidencePredatesStream`/`evidenceStale`/`reserveBelowTarget`/`reserveBelowFloor`/`noUpgradeCandidate`/`manualQualityLocked`、`120s` 防回荡、`1 Mbps` 三小段（`420,000 B / 0.095 s`）`.accumulated -> .recorded -> upshift .triggered` 全链路正例，以及 `PlaybackSourceChangeCoordinator.Change.quality` 协调。

## 3. 最终编辑后验证

1. **iPhone 13 模拟器五套件（`Nastart`）**：`AudioLyricsTests`（`52`）、`MediaPlaybackQueueTests`（`21`）、`MiniPlayerTests`（`16`）、`PlaybackNextCoreTests`（`512`，含 1 跳过 `testPiPRestoreAndCloseHaveDifferentSessionLifetimes`）、`SFTPTransportTests`（`4`），合计 **`605` 测执行、1 跳过、0 失败**（`** TEST SUCCEEDED **`）。
2. **Apple TV 4K 模拟器（`NastartTVTests`，`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）**：**`126` 测执行、0 失败**（`** TEST SUCCEEDED **`）。
3. **双端通用 `Release` 构建（`CODE_SIGNING_ALLOWED=NO`）**：`generic/platform=iOS`（`Nastart`）与 `generic/platform=tvOS`（`NastartTV`）均 **`** BUILD SUCCEEDED **`**。

## 4. 真机待验边界

- 当前设备 `34535cdc…` 已落后于本轮修改；真机升档提交与落地、`1 Mbps` 小片累计正例、播放页「清晰度」固定档操作与手动档隔离、音轨/字幕语种与开关状态保持、短暂波动 `120s` 防回荡均待 Muse 基于当前完整工作树重新签名保数据覆装 `iPhone 13` 后验收；暂不更新 `iPhone 18`。
