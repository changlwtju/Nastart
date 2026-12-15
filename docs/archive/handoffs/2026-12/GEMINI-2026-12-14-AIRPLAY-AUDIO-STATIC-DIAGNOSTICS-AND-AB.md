# iPhone → MacBook 音频 AirPlay 杂音诊断强化与 A/B 候选收口

承接 [MUSE-2026-12-14-AIRPLAY-AUDIO-STATIC-TRIAGE.md](MUSE-2026-12-14-AIRPLAY-AUDIO-STATIC-TRIAGE.md) 与 [CODEX-2026-12-14-AIRPLAY-AUDIO-OUTPUT-AB.md](CODEX-2026-12-14-AIRPLAY-AUDIO-OUTPUT-AB.md)。在 `/Users/lagransun/workspace/Nastart` 当前完整工作树完成诊断并发／生命周期加固、120 秒本地 AAC 对照夹具扩展、应用内入口及定向单元／UI／通用双配置构建验证，交 Muse 重签保数据装机并获取 MacBook 接收端实声证据。

## 完成的代码与诊断改进

- **确认移除 `.allowAirPlay` 与守住边界**：全局核对 `ios/Nastart/Nastart` 与 `tvos/NastartTV`，除说明注释外已无显式 `.allowAirPlay` 传参；`AudioPlaybackSession` 通过 `AudioOutputDiagnostics` 统一在 `.playback`、`mode: .default`、`options: []` 下分别记录 `setCategory` 与 `setActive`（仅成功/失败状态、错误域与错误码）。原暂停、队列、来电中断、断连即停（`AudioSessionRoutingPolicy`）及端口/端到端连接与 TLS 策略保持不变；视频 AirPlay（PX-17 / `VideoAirPlay.swift`）独立不混测。
- **修复 `AudioVLCOutputTap` 停播死锁与完善并发安全**（[AudioAirPlayDiagnostics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioAirPlayDiagnostics.swift)）：
  - 回归中定位到 `AudioPlaybackSession.stop()` 调用 `AudioVLCOutputTap.detach()` 写 `library.loggers` 时，主线程 `-[VLCLibrary setLoggers:]`（持有 `logSyncQueue` 并调用 `libvlc_log_unset`）与仍在吐出销毁日志的 VLC 线程（持有 `libvlc` 日志锁并 `dispatch_sync(logSyncQueue)`）发生 ABBA 死锁。改为通过 `NSMapTable<VLCLibrary, AudioVLCOutputObservation>.weakToStrongObjects()` 对同一 `VLCLibrary` 实例仅在起播前挂载一次观测器；`detach()` 与 `deinit` 仅更新受锁保护的 `activeGeneration`，彻底避免停播期间改动 `library.loggers`。
  - 为 `AudioOutputDiagnostics` 补充 `@unchecked Sendable`（内部由 `stateLock` 串行化状态）与可注入的 `SessionInterface`；除路由切换时的 `routeBefore` / `routeImmediate` / `routeAfter1s` / `routeAfter30s` 外，新增起播后 `startAfter1s` / `startAfter30s` 同代次稳态采样，以及 `previousRoute` 缺失或中间态不一致时的 `lastObservedPreviousMissing` / `lastObservedRouteMismatch` 兜底归属；提炼纯函数 `AudioVLCOutputEventParser.parse(module:objectType:message:)`，按 `MobileVLCKit 3.7.3` `audiounit_ios` / `coreaudio_common` / `audio output` 日志解析重建、硬件格式、延迟、延迟钳位、刷新与欠载信号并过滤无关及含 URL 日志。
  - 将 `AudioAirPlayFixture` 合成双声道 44.1 kHz AAC-LC 时长从 75 秒扩展为 **120 秒**，满足切换瞬间（0–2 秒）与连续稳定 30 秒及两引擎串口对照；移出 `AudioAirPlayComparisonScene` 内层多余 `NavigationStack` 并接入 `session.onPlaybackEnded`。
- **播放器代次透传与诊断入口**（[AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)、[NastartApp.swift](../../../../ios/Nastart/Nastart/App/NastartApp.swift)、[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)、[zh-Hans Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)、[en Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)）：
  - `#if DEBUG` 下无条件挂载 `AudioVLCOutputTap` 并在 `stop()` 主动调用 `detach()`；为 `player_started`、`audio_stream_decoded` 与 `startupPlayReissued` 补齐同源 `"generation": "\(playbackGeneration)"`。
  - 保留 `--debug-airplay-audio-compare` 启动路由（外层补齐 `NavigationStack`），同时在「我的 → 诊断日志」(`DiagnosticLogsView`) 新增 `#if DEBUG && canImport(MobileVLCKit)` 入口「AirPlay 音频 A/B 对照」（`diagnostics.airplay_audio_comparison`），便于普通无参启动后直接进入对照，同时补充 `diagnostics.media.audio_vlc_output` 中英文本地化键。
- **补充定向单元测试**（[AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift) 中 `AudioPlaylistRecentsCarPlayTests`）：新增 `testAudioOutputDiagnosticsLogsOperationsAndCorrelatedRouteSnapshots`、`testAudioVLCOutputEventParserMatchesRebuildsLatencyTimingAndRedactsOtherLogs` 与 `testAudioAirPlayComparisonFixtureCreates120sStereoAACAndCleansUp`。

## 最终编辑后编译与回归证据

- `NetworkMediaTests`（SwiftPM）：`470` 项 XCTest（`6` 项按环境跳过，`0` 失败）+ `4` 项 Swift Testing（`0` 失败）。
- `NastartTests`（iPhone 13 / iOS 26.5 模拟器，常规模拟器签名）：共 `301` 项（`1` 项按环境跳过，`0` 失败），涵盖 `AudioLyricsTests` `53/53`、`AudioPlaylistRecentsCarPlayTests` `10/10`（含 3 项新增 AirPlay/VLC 诊断及 120s AAC 测试与既有路由策略测试）、`MediaPlaybackQueueTests` `21/21`、`MiniPlayerTests` `16/16` 与 `NonPlaybackPolicyTests` `201`（`1` 跳过，`0` 失败）。（注：此前带 `CODE_SIGNING_ALLOWED=NO` 跑模拟器时 2 项证书固定测试因缺少 Keychain 权限失败；去掉该标志恢复常规模拟器签名后全量 `53/53` 通过。）
- `NastartUITests`（iPhone 13 / iOS 26.5 模拟器）：
  - `OfflineMediaUITests/testAirPlayAudioComparisonUsesOneFixtureAndRunsEnginesSeparately` 通过（`18.657` 秒）。
  - `OfflineMediaUITests` 常规音频界面 3 项（`testAudioNowPlayingKeepsControlsAndQueuePosition`、`testAudioNowPlayingOutputUsesLocalizedLabels`、`testAudioNowPlayingSingleTrackWithoutArtworkOrSeek`）全部通过（`3/3`，`66.749` 秒）。
- 通用真机架构构建（`-workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -destination 'generic/platform=iOS' ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`）：`Debug` 与 `Release` 均 `** BUILD SUCCEEDED **`。

## 交 Muse 最小真机验收步骤（仅修改后真机复核）

1. **装包前核对与签名部署**：基于 `/Users/lagransun/workspace/Nastart` 当前完整工作树构建、签名并保数据覆装此前实际出现杂音的 iPhone（保持原有偏好、DSM 端点、配对、证书校验与 CarPlay 禁用；不自行改端点或缓冲）。核对包路径、主程序 SHA-256 与偏好键一致性后普通启动，确定同一台 MacBook AirPlay 接收端及独立近距离实声录音环境。
2. **同源本地 120 秒 AAC 对照（1×）**：可从「我的 → 诊断日志 → AirPlay 音频 A/B 对照」或 `--debug-airplay-audio-compare` 进入对照页，记录唯一的文件 `SHA-256`：
   - 点击 **开始 VLC**：确认播放代次并先在本机外放核声；1× 播放期间经系统 AirPlay 选择器切到该 MacBook，分别采集 **切换后 0–2 秒瞬间** 与 **切后连续稳定 30 秒** 的 MacBook 实际声音；随后停播并切回本机，核对无漏音后等待 1–2 秒。
   - 点击 **开始系统 AVPlayer**：使用页面上同一个 `SHA-256` 样本从头 1× 起播，按完全相同步骤切同一台 MacBook，采集 **0–2 秒瞬间** 与 **连续稳定 30 秒** 实声后停播并切回本机。
3. **授权网络原始流复测（1×）**：恢复普通无参数启动，使用一条已授权 NAS 网络原始流在正常音频播放器中按 1× 播放并切至同一台 MacBook，记录来源规格与切换瞬间／30 秒实声；测试结束立刻停播、恢复原网络/路由并导出同批带 `playbackGeneration` 的脱敏诊断日志（含 `audio_session_operation`、`audio_output_snapshot`、`audio_vlc_output`、`audio_stream_decoded`）。
4. **验收判定原则**：以 MacBook 接收端真实录得的声音为准（区分短时爆音、持续杂音、卡顿断续或静音），不以 AirPlay 勾选状态或播放器时钟推进替代；视频 AirPlay（PX-17）继续单独验收，不混测。
