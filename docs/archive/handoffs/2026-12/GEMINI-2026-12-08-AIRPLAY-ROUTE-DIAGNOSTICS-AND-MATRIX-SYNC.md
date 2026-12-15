# AirPlay 路由双口径日志与 12-08 物理路由/定时回执同步（2026-12-08）

依据 [MUSE-2026-12-08-AUDIO-PHYSICAL-ROUTE-AND-TIMER-RECEIPT.md](MUSE-2026-12-08-AUDIO-PHYSICAL-ROUTE-AND-TIMER-RECEIPT.md)，保持当前完整工作树且不重写已通过的 Audio Station 2×2 拼图与最近播放重选逻辑、不修改真实 NAS/正式歌单/评分/账号/端点/TLS 策略、不自行覆装真机、CarPlay 保持关闭且 TV Release 继续要求有效 CloudKit 描述文件。

## 1. 验收矩阵拆分同步

已在 [AUDIO-ACCEPTANCE-MATRIX.md](../../../testing/AUDIO-ACCEPTANCE-MATRIX.md) 完成拆分登记：

1. **已通过（仅路由与播放状态，不含物理实声与零漏音）**：
   - iPhone 13（Debug `afee8683…`）Audio Station《爱的飞行日记》`generation=5` `Speaker → AirPlay`（`06:36:02` `toRoutes=AirPlay`、`isPlaying=true`、`positionSeconds=56.51`，系统 AirPlay 选择器确认勾选 MacBook Air 且显示本曲；`06:36:35` `01:26`、`06:36:55` 暂停、`06:36:56` `01:46／「播放」`）。
   - `06:37:01–06:37:13` 暂停态 `AirPlay → iPhone` 回切（`generation=5`、`toRoutes=Speaker`、`wantsPlayback=false`、`isPlaying=false`），前中后三屏均维持 `01:46／「播放」`，观察窗内无偷播、无跳回。
2. **未关闭实声与断连/来电项**：
   - 本窗 Mac 内建麦克风 48s 录制覆盖送流 ≥36s 及暂停后，因后续只读核对 `macOS 输出为静音` 且信号无可确认曲音及播停声学差异，**外放 ≥30s 实声、暂停/断连零漏音、拔有线耳机/断蓝牙（未执行）、真实来电中断 `audio_interruption`（未执行）与手机物理扬声器出声（重选及常规起播）仍待近距离独立麦克风现场补证**。
3. **15 分钟休眠定时仅记「已启动待到点回执」**：
   - iPhone 13（`afee8683…`）于 `06:37:40` 在原普通入口「更多 → 睡眠定时」开启 15 分钟，`06:38:13` 复查保持选中且队列运行，无时钟注入，预计 `~06:52:40` 自动暂停；**在到点回执回传前不得标为通过**；iPhone 18 与 TV 分钟定时未执行。
4. **保持开放项**：
   - `iPad A16` USB 真机触控窗口、`Navidrome` 测试单与星标跨端同步、播客/有声书续播（未找到授权样本，不得写入 NAS 制造样本）、真人 `VoiceOver`、Apple TV（Debug `b1ef3039…` 现场背光关闭无人操作 Siri Remote）实体遥控与 `Home/Back` 物理实声、CarPlay 禁用及 TV Release Valid CloudKit 描述文件门槛。

## 2. `fromRoutes=Speaker` 语义查明与双口径观测补强

- **语义查明**：iOS `AVAudioSession.routeChangeNotification` 的 `AVAudioSessionRouteChangePreviousRouteKey` 只反映触发**当次**通知事件的瞬时前路由；在暂停态从 AirPlay 断开/切回本机的 CoreAudio teardown 过程中，系统可先经历中间会话/类别切换，从而导致最后一次切回通知里的 `PreviousRouteKey` 报告 `"Speaker"`，并不能用其单独推断用户是从 `Speaker` 还是 `AirPlay` 切回。
- **可观测性补强（不改动任何播放/暂停策略）**：
  - [AudioSessionObservability.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioSessionObservability.swift) 新增 `AudioRouteTransitionSnapshot` 与 `AudioRouteObservationTracker`（`seedIfUnobserved(_:)` / `recordTransition(notificationPreviousRoutes:currentRoutes:)`），`AudioSessionRoutingPolicy.routeChangeDecision` 原封不动。
  - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) 与 [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) 在 `configureAudioSession()` 采集初始稳态路由，并在每次 `handleAudioRouteChange` 记录日志时保留旧字段 `fromRoutes`/`from`，同时新增 `notificationPreviousRoutes`/`notifPrev`、`lastObservedRoutes`/`lastObserved` 与 `previousRoutePresent`/`prevPresent`。
  - [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift) 新增 `testAudioRouteObservationTrackerDistinguishesNotificationPreviousRouteFromLastObservedRoute` 验证上述区分语义。

## 3. 本轮验证结果（全部代码/文档改动后实跑，零失败）

- `swift test --package-path ios/Nastart/Packages/NetworkMedia`：**454 执行 / 6 跳过 / 0 失败**。
- iPhone 13 模拟器（`FB419079-E9C7-40A0-97D9-7F884CED5777`）`NastartTests` 定向（`AudioPlaylistRecentsCarPlayTests` + `AudioLyricsTests` + `MiniPlayerTests`）：**74/74 通过 / 0 失败**。
- Apple TV 模拟器（`79C34677-305D-44BD-9D8F-61D404FA3C13`，`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）`NastartTVTests`：**122/122 通过 / 0 失败**。
- 通用真机 `Release` 编译（`CODE_SIGNING_ALLOWED=NO`）：`generic/platform=iOS` 与 `generic/platform=tvOS` 均 `BUILD SUCCEEDED`。
- `python3 scripts/check_documentation.py` 与 `git diff --check`：均通过。
