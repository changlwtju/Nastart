# 统一音频第 3 批收口代码优化：休眠定时专用回调诊断与 tvOS 双栏专辑详情真页（2026-12-08）

## 1. 阶段定位核对（来自 `AUDIO_UNIFIED_PLAYER_AND_IA_REDESIGN.md`）

按 [统一音频跨端架构与三端播放体验设计方案](../../../design/AUDIO_UNIFIED_PLAYER_AND_IA_REDESIGN.md#12-实施顺序建议与风险控制) 划分，全项工作共分 **第 0 批 ～ 第 4 批（5 个阶段）**：

1. **第 0 批：设计确认**（无代码修改）— **已完成**。
2. **第 1 批：跨来源共享音频宿主骨架与播放 UI 核心交互对齐** — **代码与离线/模拟器已完成**（TV 实体遥控与后台实声待现场补证）。
3. **第 2 批：统一音乐首页壳、跨源元数据/歌词/封面严谨化与歌单权限对齐** — **代码、离线与多项真机核心项（AS 2×2 拼图、普通歌最近播放重选、本机/服务端收藏、iPad 歌单跨端读取）已通过**；双向写入、星标跨端正例与「4 首仅 1 张有效图」逐图负对照待现场。
4. **第 3 批：全曲库连续切歌、主页面高频控件直出、Seek 状态机、TV 后台音频与双口径路由诊断** — **当前正处于第 3 批收口／巩固阶段**（已完成 3 / 3B / 3C 与本轮 TV 双栏专辑真页及休眠定时回调日志补齐）。
5. **第 4 批（独立评估排期）：CarPlay 原生音频接入** — 前置适配器与权限门槛 [CarPlayAudioSupport.swift](../../../../ios/Nastart/Nastart/Playback/CarPlay/CarPlayAudioSupport.swift) 已就绪，因缺 `com.apple.developer.carplay-audio` Entitlement、App ID 与描述文件，对主工程 `Info.plist`/`.entitlements` 保持禁用。

## 2. 本轮代码改动

1. **休眠定时专用回调日志（不改播停与定时策略）**
   - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：`AudioPlaybackSession.pauseForSleepTimer()` 新增 `diagnostics.media.audio_sleep_timer_pause` 日志事件，按当前播放代次记录 `generation`、`pausedBySleepTimer=true`、`wantsPlayback`、`isPlaying`、`positionSeconds` 与 `speakerAudio=manualRecordingRequired`。
   - [zh-Hans.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) 与 [en.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)：补齐 `"diagnostics.media.audio_sleep_timer_pause"` 本地化文案。
   - [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)：`TVAudioPlaybackSession.pauseForSleepTimer()` 记录 `event=sleepTimerPause gen=\(playbackGeneration) pausedBySleepTimer=true wantsPlay=... playing=... pos=... speakerAudio=manualRecordingRequired` 至 `lastAudioSessionEvent` 与 `sessionLogger`。
2. **tvOS 真实双栏专辑详情页升级（替换旧网格/列表，保留原曲序、全曲库队列与 Back 焦点恢复）**
   - [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)：新增 `TVAudioPlaybackHost.activeSourceSongID` / `dismissalCount` / `notifyPresentationDismissed()`、`TVAudioHostObserver`、`TVAlbumDetailSplitContainer`（左栏封面+专辑信息+「全部播放」、右栏可滚曲目列表）、结构稳定的 `TVAlbumTrackRowContent`（将 `01..N` 编号、胶囊「在播」标记、喜欢心形与聚焦外框彻底分离；且在非激活态以零尺寸 + `accessibilityHidden` 保持 `Button` 子树结构不变，防止 `fullScreenCover` 覆盖期间队列切歌触发 SwiftUI/UIKit 焦点与无障碍属性失同步）及 `TVAlbumTrackRowStyle`。
   - [NastartTVApp.swift](../../../../tvos/NastartTV/Sources/NastartTVApp.swift)：`TVAudioPlaybackHostModifier` 在 `.fullScreenCover` `onDismiss` 调用 `audioHost.notifyPresentationDismissed()`。
   - [TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)：移除旧 `TVAlbumTrackGrid` / `TVAudioCollectionTrackStyle`，`TVAudioStationCollectionPage` 在 `albumArtwork != nil` 时启用 `TVAlbumDetailSplitContainer`，接通 `playAll ↔ track(0)` 左右遥控移动、`TVAudioHostObserver`、`.defaultFocus` 与防同帧合并的 `restoreSelectedFocus()`。
   - [TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift)：升级 `TVNavidromeAlbumView` 与 `TVOfflineNavidromeAlbumScene`（14 首长列表与长标题省略回归场景）至双栏拆分容器与对称聚焦逻辑，移除未再使用的 `usesAlbumGrid` 分支。
3. **新增与更新测试**
   - [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift)：`AudioPlaylistRecentsCarPlayTests` 新增 `testSleepTimerPauseLogsDedicatedGenerationAndClearsIntent()`。
   - [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：`TVFavoritesRecentsCreatePlaylistAndRoutePolicyTests` 新增 `testSleepTimerPauseRecordsDedicatedGenerationEventAndHostPublishesActiveSongID()`。
   - [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift)：更新专辑/选项/Navidrome 曲序测试适配双栏与在播标记，并新增 `testOfflineNavidromeLongAlbumScrollingAndLongTitleKeepDurationVisible()`（14 首滚动 + 长标题保留 `2:05` 时长）。

## 3. 最终代码修改后实跑验证

- `swift test --package-path ios/Nastart/Packages/NetworkMedia`：**454 executed / 6 skipped / 0 failures**（`NetworkMediaTests.xctest`）。
- iPhone 13 模拟器（`FB419079-E9C7-40A0-97D9-7F884CED5777`）：`NastartTests` 定向 **96/96 passed / 0 failures**（`AudioLyricsTests` 52 + `AudioPlaylistRecentsCarPlayTests` 7 + `MediaPlaybackQueueTests` 21 + `MiniPlayerTests` 16）。
- Apple TV 模拟器（`79C34677-305D-44BD-9D8F-61D404FA3C13`）：
  - `NastartTVTests`：**123/123 passed / 0 failures**。
  - `NastartTVUITests` 定向两组共 **11/11 passed / 0 failures**（专辑/播选项/队列切歌回原行焦点、口播续播、普通歌重选、歌曲操作、Navidrome 队列顺序、14 首长列表/长标题 + 分类遥控焦点/歌单可达/舞台构图居中 5 项）。
- 通用真机 `Release` 编译（`CODE_SIGNING_ALLOWED=NO`）：`generic/platform=iOS` 与 `generic/platform=tvOS` 均 `** BUILD SUCCEEDED **`。

## 4. 真机身份提醒与后续转交 Muse

- 既有四端真机已装包（`iPhone 13` / `iPad A16` `b7307389…`、`iPhone 18` `98fd6e99…`、`Apple TV 4K` `6d74cd99…`）早于本轮 Swift 改动，**不含** `audio_sleep_timer_pause` / `sleepTimerPause` 专用定时日志与新版 tvOS 双栏 `TVAlbumDetailSplitContainer`。
- 现有已装包可先按原计划由 Muse 现场完成与本轮代码无关的独立测试（`iPhone 18 ↔ iPad` Navidrome 双向写入/星标跨端、4 首仅 1 有效图逐图负对照、独立近距实声、耳机/蓝牙断连、来电、VoiceOver、TV Home/Back 实声）；若要真机验收新版 **Apple TV 双栏专辑详情（12+ 首滚动、长标题与 Back 回原行焦点）** 及 **休眠定时专用回调日志**，须由 Muse 重新编译/签名覆盖安装本轮工作树产物后再测。继续保持 CarPlay 禁用、TV Release 的 CloudKit 描述文件门槛、iPhone 18 原 DSM 域名/端口及取消配对状态，以及只读 NAS 边界。
