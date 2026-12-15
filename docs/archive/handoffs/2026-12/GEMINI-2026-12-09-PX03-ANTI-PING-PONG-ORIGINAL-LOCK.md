# PX-03 双脉冲防回荡原画锁顶修复与真机回执同步（2026-12-09）

依据真机回执 [MUSE-2026-12-09-PX03-PX12-PX15-DEVICE-RECEIPT.md](./MUSE-2026-12-09-PX03-PX12-PX15-DEVICE-RECEIPT.md) 完成四端部署与 Stage 实证同步，并定位及修复 `PX-03` 120 秒防回荡在原画回落场景失效的问题（未通过延长冷却或放宽门槛掩盖，未改动 NAS、账号、端点、证书校验、CarPlay 或 TV Release CloudKit 门槛）。

## 1. 真机阶段进展与未闭环边界（`aceda106…` / `54799e55…` / `e3c66682…`）

1. **已证真机能力（继续保留）**
   - `iPhone 13`（`aceda106…`）：`1 Mbps` 三小段（`524,708 B / 141 ms` → `520,196 B / 84 ms` → `520,760 B / 92 ms`）复合入账 `39,267,249 bps` 并在活跃回补健康 `18.8 s` 后成功升回原画（`680EA7AF → EF13E9FE → DD44DD1B`）；手动切档 `419BBAB1 → A1FF0D67 → 8D7D07D3 → 589DCBBD`（`auto → 12000000 → original → auto`）保持音轨 1 与中文 PGS 源轨 2（在触发前已完成 `original → auto`），回落时仅 `fallback` 与原画正常恢复保持。
   - `iPad A16`（`aceda106…`）：`PX-12` Jellyfin 五季选集与列表同季续播（`S01E02` `28%` → `932.312 s`）、跨季从头（`S02E01` → `0.141 s`）实屏出画；`PX-15` 隔离 HTTP Range 夹具完成 `00:00 / 00:30 / 01:00` 章节高亮与 0 章对照。
   - 四端同源部署：`iPhone 13`/`iPad A16` `aceda106…`（至 `12-14 10:29:16`）、`Apple TV 4K` `54799e55…`（至 `12-14 10:06:33`，启动台实屏确认）、`iPhone 18 Pro Max` `e3c66682…`（至 `12-15 18:57:45`，原配对与 DSM 域名＋显式端口保持）。
2. **明确不关闭、继续独立验收项**
   - `iPhone 13`：PGS 实屏活动台词呈字、已授权外置 SRT、显式 Off 正向对比、以及 `original → auto` 后 WDA 查询 AX 稳定性。
   - `iPad A16` / `tvOS`：`PX-12` 非默认倍速/方向/档位保持、快速连点换集竞态；`PX-15` 真实 Jellyfin／Emby／Plex／SMB 来源章节及不拖慢首帧证明（**隔离 MKV 不替代真实来源**）；Apple TV 实体 Siri Remote、外接屏/HDMI 音画、四来源队列与音频既有现场项。

## 2. `PX-03` 双脉冲防回荡失效根因与代码修正

- **真机失效序列（`F47C1C8E → 33334BD3 → E5705BC8 → 7DE588F9 → 8D6EC0BC`）**：
  - `21:05:16.760`：`20 → 12 Mbps`（`33334BD3`）；
  - `21:06:25.846`：首次恢复**原画**提交（`E5705BC8`，`streamBitrateCeiling == nil`，`lastCommittedUpshift = (uptime: T_up, ceiling: nil)`）；
  - `21:07:23.861`（约 `+58.0s`，在 `120s` 内）：原画缓冲耗尽触发回落请求，[GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 调用 `upshiftPolicy.recordDownshiftActivity(now: T_req, currentCeiling: nil)`。因当时运行流为原画，`currentCeiling == nil` 且 `lastCommittedUpshift.ceiling == nil`，原 `recordDownshiftLockedCeiling` 既未锁定数值封顶也未记录原画锁定，却直接执行 `lastCommittedUpshift = nil` 清空了上行历史；
  - `21:07:31.240`：`12 Mbps` 回落流（`7DE588F9`）真正提交，`noteCommittedStream(..., ceiling: 12_000_000, wasDownshift: true)` 再进 `recordDownshiftLockedCeiling` 时 `lastCommittedUpshift` 已被清空，致 `upshiftMaxAllowedCeiling` 维持 `none`；
  - `21:08:42.845 → 21:08:44.787`：仅距第二次降档撤限约 `73.8s`（距 fallback 提交约 `73.5s`）即再次请求并提交 `8D6EC0BC`（原画）。
- **代码修正**：
  - [PlaybackPlanningPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift)
    - `PlaybackAdaptiveBitratePolicy.upgradeTarget` 新增 `locksOriginalRecovery: Bool = false`，当 `locksOriginalRecovery == true` 或 `maxAllowedCeiling != nil` 时直接阻止返回 `.original`（覆盖 `sourceBitrate <= maxAllowedCeiling`、未知 `sourceBitrate` 及私有网络场景），不再只约束数字档位。
    - `PlaybackAdaptiveUpshiftPolicy` 新增 `CommittedUpshift(uptime:ceiling:downshiftRequestedAt:)` 与 `private(set) var originalRecoveryLockedAfterDownshift = false`，在 `Evaluation` 中增加 `locksOriginalRecovery: Bool`。
    - `recordDownshiftLockedCeiling(now:fallbackCeiling:downshiftCommitted:)`: 当 `lastCommittedUpshift` 在 `antiPingPongWindowSeconds`（`120s`）内（或请求已落入窗口内）发生回落且原上行为原画时，立即置 `originalRecoveryLockedAfterDownshift = true`；若处于请求阶段且 `fallbackCeiling == nil`，保留 `lastCommittedUpshift`（记录 `downshiftRequestedAt`）供紧随其后的 `noteCommittedStream(..., wasDownshift: true)` 用实得回落码率（如 `12_000_000`）完成 `maxVerifiedCeilingAfterDownshift` 锁顶后消费。
  - [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)
    - `automatic_prediction_decision` 补记 `upshiftOriginalLocked`，并在 `maxAllowedCeiling == nil && locksOriginalRecovery` 时于 `upshiftMaxAllowedCeiling` 输出 `"lockedOriginal"`。
  - [PlaybackNextCoreTests.swift](../../../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift)
    - 新增 `testOriginalAntiPingPongRetainsLockAcrossNullRequestCeilingAndBlocksOriginalTarget`：按真机精确时序（`0.0 / 69.086 / 127.101 / 134.480 / 187.111 / 206.085s`）验证请求阶段不丢 `lastCommittedUpshift`、回落后 `maxVerifiedCeilingAfterDownshift == 12_000_000`、`originalRecoveryLockedAfterDownshift == true`、`upshiftGate == .noUpgradeCandidate`、`120s` 临界请求跨 commit 边界保持，并单独验证锁顶对 `.original`（含 `sourceBitrate <= cap` 与 `sourceBitrate == nil` 私有路线）的拦截能力。

## 3. 最终编辑后验证

- `NastartTests`（`iPhone 13` 模拟器，指定 5 套件：`PlaybackNextCoreTests` `515` 含 1 跳过、`AudioLyricsTests` `52`、`MediaPlaybackQueueTests` `21`、`MiniPlayerTests` `16`、`SFTPTransportTests` `4`）：共 `608` 测，`1` 既定跳过，`0` 失败。
- `NastartTVTests`（Apple TV 模拟器）：`129/129`，`0` 失败。
- `iOS Release` 与 `tvOS Release`（`generic/platform=iOS` / `generic/platform=tvOS`，`CODE_SIGNING_ALLOWED=NO`）：均 `** BUILD SUCCEEDED **`。
