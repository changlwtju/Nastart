# 统一音频第 1 批实施交接（2026-12-06）

- **日期**：2026-12-06
- **负责人**：Gemini
- **基线与原则**：以 `main@9f6f095c` 加完整工作树为基线，按已确认设计方案 [AUDIO_UNIFIED_PLAYER_AND_IA_REDESIGN.md](../../../design/AUDIO_UNIFIED_PLAYER_AND_IA_REDESIGN.md) 完成 **第 1 批（跨来源共享宿主骨架 + 播放 UI 核心交互与 Intent 对齐）**；未执行 `reset`/`clean`，未改 NAS、真实账号、证书策略与真机。

---

## 1. 本批改动摘要

1. **Apple TV 全局共享播放宿主 (`TVAudioPlaybackHost`) 与焦点落点加固**
   - [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)：
     - 新增 `@MainActor final class TVAudioPlaybackHost`、`TVAudioPlaybackHostKey` 与 `TVAudioNowPlayingHeaderButton`（`tv.audio.now_playing`）。
     - 为 `TVAudioPlaybackSession.start()` 增加 `started` 幂等保护；`TVAudioPlayerView` 支持托管外部长生命周期 `session` 与独立单机模式（保留离线夹具与全部既有调用兼容）。
     - 在 Hosted 模式下，主封面按 `Menu/Back` 调用 `minimize()` 收起界面并保持后台播放不中断；在 `更多 -> 播放选项` 右下格子增加明确 `停止播放（清空队列）`（`tv.audio.transport.stop`），避免改动既有列向 `repeat -> rate -> sleep_timer -> favorite` 焦点路径。
     - `moveFocus(to:)` 增加主线程异步补落，保证从歌词/队列/选项及子面板退出时准确归还焦点至触发键（`mode.lyrics` / `mode.queue` / `transport.options` / `transport.sleepTimer` / `transport.addPlaylist`）。
   - [NastartTVApp.swift](../../../../tvos/NastartTV/Sources/NastartTVApp.swift)：在 `NastartTVApplicationContent` 与离线 UI 场景注入 `TVAudioPlaybackHostModifier`（保留 `--tv-exit-probe` 独立性）。
   - [TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)、[TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift)、[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)：三端入口与顶栏接入共享 `tvAudioPlaybackHost`，露出 `正在播放` 回访按钮并在播放新来源时原子替换宿主会话；Audio Station 续播弹窗确认后延迟至弹窗关闭再打开托管播放器，防止双 `fullScreenCover` 冲突，保留各自独立凭据与授权检查。

2. **iPhone / iPad 底部 `[ 封面 | 歌词 ]` 切换器、横屏状态保持与歌词点选保意修正**
   - [FolderPlaybackPresentation.swift](../../../../ios/Nastart/Nastart/Playback/FolderPlaybackPresentation.swift)：将 `showsLyrics` 状态上提与 `showsQueue` 同级持有，确保切歌重建 `DedicatedAudioPlayerView` 及 iPad 横竖屏旋转跨越 `760 pt` 阈值时不丢失当前歌词/队列检查态。
   - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：
     - 在非宽屏（iPhone 与竖屏/紧凑 iPad）底部主控下方加入显式 `[ 封面 | 歌词 ]` 切换胶囊（`audio.player.stage_switcher` 设置 `.accessibilityElement(children: .contain)`，`audio.player.cover_tab` / `audio.player.lyrics_tab`）与右侧队列按钮（`playback.queue.open`），保留封面轻点翻页。
     - 在 iPad 横屏宽屏顶栏展示按需右侧分栏开关 `[ 歌词 ]` / `[ 队列 ]` 与 `[ ⋯ ]`。
     - 修复 `AudioPlaybackSession.seekToLyric(at:)` 此前硬编码 `if isPausedByUser { setPaused(false) }` 的问题；如今歌词点按与拖条、`±15 秒` 同样严格保持用户原始播放/暂停意图（新增 `isPausedIntent` 供单元测试断言）。

3. **回归测试扩展**
   - [MediaPlaybackQueueTests.swift](../../../../ios/Nastart/NastartTests/MediaPlaybackQueueTests.swift)：新增 `testDuplicateQueueInstancesAndThreeByTwoRepeatShuffleMatrix`，覆盖同首多实例 (`UUID`) 入队、精确索引选择/单实例删除、以及 `RepeatMode (off/all/one) × Shuffle (false/true)` 3×2 正交矩阵。
   - [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift)：新增 `testAudioPlaybackSessionSeekLyricAndRapidJumpPreservePlayAndPauseIntent`，离线 WAV 实流验证播放态及暂停态下的 `seekToLyric`、连续 `±15 秒` 与 `seek(to:)`。
   - [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：在 `TVAudioAndPictureAdaptationTests` 新增 `testTVAudioPlaybackHostSharesSessionAcrossSourcesMinimizePresentAndExplicitStop` 与 `testTVAudioSessionDuplicateQueueInstancesThreeByTwoMatrixAndSeekIntentPreservation`。
   - [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)：更新 `testAudioNowPlayingKeepsControlsAndQueuePosition` 对照验证暂停/播放双态下点词保持意图、iPhone 底部 `[封面 | 歌词]` 切换及 iPad 横屏分栏旋转后状态保持。

---

## 2. 本轮实际编译与测试结果（均于最后一次源码修改后重跑观测）

> 下列结果均为 **离线夹具 / 模拟器 / 无签名 Release 编译**；**尚未执行实体真机签装或真实 NAS/扬声器实测**。

| 验证项目 | 运行设备 / 条件 | 观测结果 |
| :--- | :--- | :--- |
| `NetworkMediaTests` (SwiftPM) | 本机 macOS (`swift test`) | **448 tests, 6 skipped, 0 failures** |
| iOS 单元测试 (`AudioLyricsTests` + `MediaPlaybackQueueTests` + `MiniPlayerTests`) | iPhone 13 模拟器 (`FB419079-E9C7-40A0-97D9-7F884CED5777`) | **71/71 全过**（37 + 18 + 16，0 failures） |
| iPhone 音频 UI 回归 (`OfflineMediaUITests` 5 条音频用例) | iPhone 13 模拟器 (`FB419079-E9C7-40A0-97D9-7F884CED5777`) | **5/5 全过**（0 failures）；封面与歌词底部切换截屏目检无遮挡 |
| iPad 横竖屏与分栏 UI 回归 (`OfflineMediaUITests` 3 条用例) | iPad 模拟器 (`3488A178-6D7D-41ED-9A65-04D473854CE0`) | **3/3 全过**（含横屏歌词切竖屏保持） |
| tvOS 单元测试 (`NastartTVTests` 全套) | Apple TV 27.2 模拟器 (`79C34677-305D-44BD-9D8F-61D404FA3C13`, `arm64`) | **110/110 全过**（0 failures） |
| tvOS 音频舞台 UI 回归 (`TVLaunchTests` 4 条音频用例) | Apple TV 27.2 模拟器 (`79C34677-305D-44BD-9D8F-61D404FA3C13`, `arm64`) | **4/4 全过**（0 failures） |
| iOS Release 通用编译 (`Nastart.xcworkspace`) | `generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO` | **编译通过**（exit 0） |
| tvOS Release 通用编译 (`NastartTV.xcodeproj`) | `generic/platform=tvOS`, `CODE_SIGNING_ALLOWED=NO` | **编译通过**（exit 0） |
| 文档链接与格式检查 | `python3 scripts/check_documentation.py` | **1032 份文档 / 6421 本地链接，0 缺失** |

---

## 3. 真机部署回执与第 2 批计划

- **2026-12-07 第 1 批真机部署与阻塞回执**：
  - **移动端部署通过（仅部署、偏好一致性及普通启动核对；交互功能仍待验）**：`iPhone 18 Pro Max`（`iOS 27.0`）已与 `iPhone 13`、`iPad` 使用同版 iOS 候选保数据覆盖安装并普通启动，39 个应用偏好键逐字节一致，原 DSM 域名和端口保留。
  - **Apple TV 未覆装 / 未验收**：Apple TV 唤醒后可见 AirPlay，但开发连接仍报 `CoreDevice 4016` 错误，未能覆盖安装也未进行遥控或出声验收。
  - **当前处理策略**：暂不因 `4016` 修改任何产品代码；待 Muse 恢复 Apple TV 开发连接后再行覆盖安装与真机验收。

- **第 1 批待 Muse 真机核对项**：
  1. **iPhone 13 (`iOS 16.3.1`) / iPhone 18 Pro Max (`iOS 27.0`)**：暂停态与播放态下点按歌词行、`±15 秒`、拖动进度条均严格保持播放/暂停意图；底部 `[ 封面 | 歌词 ]` 与 `[ ≣ ]` 队列热区顺手且 VoiceOver 退出 Sheet 返回合理位置；`TabView` 无重建失效。
  2. **iPad**：横屏按需右栏切换歌词/队列并旋转至竖屏时状态保留且音频无抖动停顿。
  3. **Apple TV（待 4016 恢复并覆装后）实体 Siri Remote + 真实扬声器**：从 Audio Station / Navidrome / 设备文件任一入口播放后按 `Menu` 收起退回，确认后台继续出声；切到另一入口再通过顶栏「正在播放」回到同一曲目与进度；进「更多 -> 停止播放」彻底停播；验证歌词/队列/更多页按 `Menu` 焦点准确落回触发键。
- **下一步研发**：待用户确认或安排 Muse 签装第 1 批候选，即可继续第 2 批（三源统一音乐首页壳、音视频设置分层与「随系统/简体/原文」展示开关、歌词低置信拦截与 Navidrome `star`/歌单能力扩展）。
