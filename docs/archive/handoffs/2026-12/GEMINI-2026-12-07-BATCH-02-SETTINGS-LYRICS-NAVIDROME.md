# 统一音频第 2 批实施交接（2026-12-07）

- **日期**：2026-12-07
- **负责人**：Gemini
- **范围与约束**：因 Apple TV 暂时不在身边（仍待 `4016` 恢复），本批依据 [AUDIO_UNIFIED_PLAYER_AND_IA_REDESIGN.md](../../../design/AUDIO_UNIFIED_PLAYER_AND_IA_REDESIGN.md) 完成 **第 2 批** 编码优化，并基于当前可用调试环境（**iPhone 13** 与 **iPad** 模拟器 + 本地离线夹具 + 双端无签名 Release 编译）完成全量验证；保留 tvOS 代码与编译兼容性。未执行 `reset`/`clean`，未碰真机、NAS、真实账号、歌单或证书。

---

## 1. 本批核心改动

1. **音视频设置分层 + 繁简仅展示层开关 (`随系统 / 简体 / 原文`)**
   - [AudioLyrics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioLyrics.swift)：
     - 新增 `AudioTextDisplayMode`（`system` 随系统 / `simplified` 简体 / `original` 原文）与 `AudioTextDisplayPreferences`（`UserDefaults` 键 `audio.display.text_mode`，默认 `.system`）。
     - `AudioDisplayText` 保留 `simplified(_:)` 供显式简转与已有回归复用，新增 `preferred(_:mode:preferredLanguages:)` 与 `display(_:)`：`.original` 保留未改写原文，`.simplified` 固定简转，`.system` 仅在非繁体中文系统语言（非 `zh-Hant`/`zh-TW`/`zh-HK`/`zh-MO`）时转简，且**仅作用于界面展示**，绝不改写 `AudioLyricsQuery`、`LRCLIBClient`、`albumTracks` 版本匹配或 `getcover` 请求原字。
     - `AudioLyricsPresentation` 保留 `rawLines`，支持运行时调用 `applyDisplayMode(_:)` 无损切换简繁/原文，并新增 `isPlainTextOnly` 与 `lowConfidenceSkipped` 状态。
   - [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) (`PlayerSettingsView`) 与 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) (`TVPlayerSettingsView`)：将原有混合设置明确拆分为 **视频播放** 与 **音频播放**，后者集中管理「歌词与曲目文本（随系统/简体/原文）」与 Audio Station 直通/蜂窝转码策略。
   - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)、[FolderPlaybackPresentation.swift](../../../../ios/Nastart/Nastart/Playback/FolderPlaybackPresentation.swift)、[AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)：展示标题、艺人、专辑、歌单名与歌词统一切换为 `AudioDisplayText.preferred` / `AudioDisplayText.display`，播放器响应 `@AppStorage` 变化即时刷新歌词与曲目展示并同步锁屏 Now Playing。

2. **歌词低置信度拦截 & 纯文本提示**
   - [AudioLyrics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioLyrics.swift)：`LRCLIBClient` 新增 `lookup(for:observe:) -> LRCLIBLookupResult`（`.found` / `.lowConfidenceSkipped` / `.notFound`），在候选歌名/歌手/时长（`±3s`）不匹配且无合规结果时返回 `.lowConfidenceSkipped`。
   - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：当存在纯无时间戳歌词时显示「纯文本歌词（无时间轴）」标签；当在线匹配因差异过大被拦截且无本地歌词时明确显示「在线歌词匹配差异较大，已跳过展示」。

3. **Navidrome / OpenSubsonic 能力补齐与统一首页排序对齐**
   - [SubsonicClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SubsonicClient.swift)：
     - 新增 `SubsonicPlaylist.isPublic` 与 `isEditable(by username:)`（区分个人可编辑歌单与他人的只读/共享歌单）、`SubsonicSong.starred` / `isStarred`。
     - 新增 `star(_:songID:)`、`unstar(_:songID:)`、`addSongs(_:toPlaylist:session:)` 与 `lyrics(_:songID:artist:title:)`（优先调用 OpenSubsonic `rest/getLyricsBySongId.view`，空或不支持时回落 `rest/getLyrics.view`）。
   - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)、[NavidromeStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeStore.swift)、[AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：
     - 抽象跨源 `AudioPlaybackSongActions` 与 `audioLyricsLoader`；使 `AudioPlayerOptionsPanel` 同时承接 Audio Station（「仅本机收藏」+ 个人歌单写入）与 Navidrome（「同步至服务」`star/unstar` 失败回滚提示 + 个人可写歌单判重/防只读 + 账号切换代次校验）。
   - [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)：
     - 按审批 IA 优先序重排首页：移除原顶部巨型轮播，调整为 `搜索与漫游 → 四格分类导航（专辑/曲目/歌手/歌单） → 「我的专辑 · 查看全部」直达与排序/真实专辑 → 上次队列历史与我的歌单 → 次席横向「发现」架`；并在曲目行菜单与右键菜单加入 `喜欢/取消喜欢（同步至服务）` 与 `加入歌单…` 选择弹窗。

4. **回归用例**
   - [SubsonicClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/SubsonicClientTests.swift)：新增 `testSubsonicStarPlaylistEditabilityAndOpenSubsonicLyricsFallback`。
   - [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift)：新增 `testAudioTextDisplayModesAndLowConfidenceOnlineLyricsGate` 与 `testNavidromeStoreStarredEditablePlaylistsAndAccountIsolation`。

---

## 2. 本轮实测结果（全部在最终改动后观测，非真机实测）

| 验证项 | 调试环境 | 观测结果 |
| :--- | :--- | :--- |
| `NetworkMediaTests`（`--filter "Subsonic\|Audio"`） | 本机 macOS (`swift test`) | **28/28 通过**（`AudioStationClientTests` 18 + `LocalMetadataTests` 1 + `MediaServiceDiscoveryTests` 3 + `SubsonicClientTests` 6，0 skipped，0 failures） |
| iOS 单元测试（`AudioLyricsTests` 39 + `MediaPlaybackQueueTests` 18 + `MiniPlayerTests` 16 + `NonPlaybackPolicyTests` 201） | **iPhone 13 模拟器** (`FB419079-E9C7-40A0-97D9-7F884CED5777`) | **274 测试执行（273 过 / 1 `NonPlaybackPolicyTests` 既有跳过 / 0 failures）** |
| iPhone 音频 UI 回归 (`OfflineMediaUITests` 9 条音频用例) | **iPhone 13 模拟器** (`FB419079-E9C7-40A0-97D9-7F884CED5777`) | **9/9 全过**（0 failures，含第 1 批底部切换/保意跳转 + 首页目录/发现架/歌单收藏） |
| iPad 单元测试与 UI 回归 | **iPad 模拟器** (`3488A178-6D7D-41ED-9A65-04D473854CE0`) | 单元 **73/73 全过**；UI **6/6 全过**（含横竖屏分栏/歌词旋转保持、侧边栏、5 类曲库往返、歌单写入） |
| iOS Release 通用编译（`Nastart.xcworkspace`） | `generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO` | **编译通过**（exit 0） |
| tvOS Release 通用编译（`NastartTV.xcodeproj`） | `generic/platform=tvOS`, `CODE_SIGNING_ALLOWED=NO` | **编译通过**（exit 0，确认共享改动手未破 tvOS） |

> 注：全量 `NetworkMediaTests` 448 项中与 `NetworkMedia` 其它非音频模块并发执行时曾出现本地端口测试阻塞；隔离复跑与第 2 批唯一变动的全部 `Subsonic`/`Audio` 子集（28/28）及 Xcode iOS 单元/UI 全套均零失败。

---

## 3. 待真机与后续第 3 批计划

- **iPhone 13 / iPad（待 Muse 覆装复验）**：
  1. 「我的 -> 播放器」中验证 **视频播放 / 音频播放** 分组与「歌词与曲目文本：随系统 / 简体 / 原文」即时生效且不改版本匹配与 `getcover`。
  2. 打开真实 Navidrome 服务核对首页「分类 → 我的专辑 · 查看全部 → 真实专辑 → 歌单/发现」新层级、曲目「喜欢（服务端星标）」与可编辑歌单写入、OpenSubsonic 歌词读取及纯文本标签。
  3. 延续第 1 批 iPhone 13（`iOS 16.3.1`）底部 `[封面 | 歌词]` 与 iPad 横屏分栏实机手感核对。
- **Apple TV**：待用户晚上返家且 `4016` 开发连接恢复后，一并补装与验收（第 1 批 `TVAudioPlaybackHost` 后台播放、`Menu` 焦点返回、实体遥控出声及 `AudioTextDisplayPreferences` 共用设置）。
- **第 3 批预告**：`RealStreamFormatEvidence`（MobileVLCKit / KSPlayer 实测编码流与源文件规格分离呈现）、AirPlay/倍速/定时细节收尾及矩阵/文档终版同步。
