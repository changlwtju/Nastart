# 音频验收矩阵维护、我喜欢／新建歌单／最近播放、路由中断日志与 CarPlay 第 4 批前置准备（2026-12-08）

> 状态：**已完成编码、单测、双端模拟器回归与 iOS/tvOS 通用 Release 编译验证（未覆盖安装任何真机；未改动真实 NAS 文件、歌单、评分、凭据、端点与证书策略）**  
> 基线回执：[MUSE-2026-12-08-AUDIO-BASICS-AIRPLAY-CARPLAY-READINESS.md](MUSE-2026-12-08-AUDIO-BASICS-AIRPLAY-CARPLAY-READINESS.md)、[MUSE-2026-12-08-TV-AUDIO-DSM-RELEASE-DEVICE-RECEIPT.md](MUSE-2026-12-08-TV-AUDIO-DSM-RELEASE-DEVICE-RECEIPT.md)、[MUSE-2026-12-08-AUDIO-FAVORITES-AND-PLAYLIST-COMPETITOR-REVIEW.md](MUSE-2026-12-08-AUDIO-FAVORITES-AND-PLAYLIST-COMPETITOR-REVIEW.md)

---

## 一、核心交付内容

### 1. 统一音频验收表维护
- 新建 [AUDIO-ACCEPTANCE-MATRIX.md](../../../testing/AUDIO-ACCEPTANCE-MATRIX.md)，按**「已通过、已实现但缺真机证据、未实现」**严格分类，保持已通过的队列/旋转、Seek/歌词定位与 3C 阶段结果不被重写，并单列物理外放、断连/来电、TV Home/Back、VoiceOver 与 CarPlay 真机边界（禁止以按钮可见、打开输出列表或时钟推进替代实声）。

### 2. 我喜欢、新建并加入歌单、歌单拼图与轻量最近播放
- **顶层「我喜欢」与「全部播放」/空态**：
  - [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift) / [TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)：展示「我喜欢」顶层入口、`AudioStationFavoritesCollectionView` / TV 喜欢页（支持全部播放与空态提示）；明确仅保存在本机当前账号，不改动 NAS 评分或播放队列。
  - [NavidromeStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeStore.swift) / [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift) / [TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift) / [SubsonicClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SubsonicClient.swift)：接入 `getStarred2`/`starred`/`star`/`unstar` 并实时同步 `favoriteSongs`，按账号与服务端隔离。
- **「＋ 新建歌单并加入」与失败仅重试加歌**：
  - [AudioStationClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift)（`SYNO.AudioStation.Playlist method=create library=personal`）、[SubsonicClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SubsonicClient.swift)（`rest/createPlaylist.view`）及双端播放器/曲目行歌单面板：建单后立即加歌、刷新并去重；**建单成功但加歌失败时保留已建歌单 ID，展示「仅重试加入」（`retry_add`），避免重复建单**，并拦截只读/共享歌单及账号切换。
- **歌单 2×2 封面拼图与 `0 首` / 无图有歌区分**：
  - [AudioArtworkAppearance.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioArtworkAppearance.swift) 新增 `AudioPlaylistCollageArtwork`（按需预取最多 8 个歌单曲目，取最多 4 张同源不重复专辑图拼图；与 `0 首` 空歌单状态明显区分）。
- **轻量「最近播放」（普通歌不强制断点续播）**：
  - 新增 [AudioRecentPlaybackStore.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioRecentPlaybackStore.swift) 按 `(source, server, account)` 隔离记录最近起播元数据与时间（每域上限 40 首、不存断点位置），普通歌曲始终从 `00:00` 起播，仅播客/有声书/长音频保留 `AudioListResumePolicy.allowsResume`。
- **大字号首屏兼容修正**：
  - [AudioArtworkAppearance.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioArtworkAppearance.swift) 抽出 `AudioHomeQuickAccessGrid`：标准字号将「我喜欢 / 最近播放」置入首页分类下方紧凑双列，系统辅助大字号时下移至「我的专辑」网格下方（位于「发现 / 歌单」之前），确保大字号首屏仍可直接浏览和点击真实专辑。

### 3. AirPlay、耳机/蓝牙断连、来电中断与 TV 后台音频遥测
- 新增 [AudioSessionObservability.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioSessionObservability.swift)，在 [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) 与 [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) 按 `playbackGeneration` 监听：
  - `AVAudioSession.routeChangeNotification`：仅带硬件端口类型（脱敏设备名）；遇 `oldDeviceUnavailable`（拔耳机/断蓝牙/掉 AirPlay）且处于播停意图播放态时主动触发用户暂停，防止外放漏音，记录 `diagnostics.media.audio_route_change`。
  - `AVAudioSession.interruptionNotification`：记录 `diagnostics.media.audio_interruption`，且仅当 `wasPlayingBeforeInterruption && !stopped && !pausedBySleepTimer && !isPausedByUser && .shouldResume` 才恢复，严防已暂停/定时停/主动停止偷播。
  - `didEnterBackground` / `willEnterForeground`：记录 `diagnostics.media.audio_session_lifecycle` 并固定标注 `speakerAudio=manualRecordingRequired`。

### 4. 第 4 批 CarPlay 独立准备（禁止伪造声明）
- 新增 [CarPlayAudioSupport.swift](../../../../ios/Nastart/Nastart/Playback/CarPlay/CarPlayAudioSupport.swift)（已注册到 `Nastart.xcodeproj`）：
  - `CarPlayAudioCatalogAdapter` 仅提供「最近播放 / 我喜欢 / 歌单」薄目录与 `AppPlaybackHost` 现有队列复用（不带账号登录、设置与滚动歌词）。
  - `CarPlayEntitlementGate` 核验四道上线门槛：Apple 官方 `com.apple.developer.carplay-audio` 审批、App ID 启用 CarPlay Audio、Provisioning Profile 嵌入权限、`Info.plist` `CPTemplateApplicationSceneSessionRoleApplication` 与 `NASTART_CARPLAY_ENTITLED` 编译开关；`#if canImport(CarPlay) && NASTART_CARPLAY_ENTITLED` 保护 `NastartCarPlaySceneDelegate`。
  - 主工程 [Info.plist](../../../../ios/Nastart/Nastart/Info.plist)、[Nastart.entitlements](../../../../ios/Nastart/Nastart/Nastart.entitlements) 与 [Nastart.Debug.entitlements](../../../../ios/Nastart/Nastart/Nastart.Debug.entitlements) 均未写入未经授权的 CarPlay 声明；实查 `Release-iphoneos/Nastart.app/Info.plist` 无 CarPlay 场景声明。

---

## 二、最终改动后实跑验证（零失败）

1. **`NetworkMediaTests`**：`swift test --package-path ios/Nastart/Packages/NetworkMedia` → **453 项执行，6 项既有跳过，0 失败**（含 `testCreatePlaylistPostsPersonalFormAndRecentStoreSeparatesAccountsWithoutPositions`、`testSubsonicStarredSongsAndCreatePlaylist`）。
2. **iPhone 13 模拟器（`FB419079-E9C7-40A0-97D9-7F884CED5777`）**：
   - `NastartTests/AudioLyricsTests`（`52/52`）+ `AudioPlaylistRecentsCarPlayTests`（`3/3`）→ **55/55 通过，0 失败**；
   - `OfflineMediaUITests` 定向 **6/6 通过，0 失败**（`testAudioStationSongActionsOnTrackRowAndPlayerMore`、`testAudioStationFavoritesRecentsAndCreatePlaylistUI`、`testAudioStationLargeTypeKeepsLibraryOrderAndClearEntry`、`testAudioStationStandardTextKeepsCompactInlineSearchAndRoam`、`testAudioNowPlayingYequLayoutAndLargeTextSnapshots`、`testAudioMainStageQuickControlsAndFavoriteAction`）。
3. **iPad (A16) 模拟器（`E34E8DD8-0C53-4D24-BB2A-E896E7366544`）**：
   - `OfflineMediaUITests` 定向 **4/4 通过，0 失败**（`testAudioStationTabletOrientationAndSidebar`、`testAudioStationTabletPortraitWithOverflow`、`testAudioNowPlayingYequLayoutAndLargeTextSnapshots`、`testAudioStationFavoritesRecentsAndCreatePlaylistUI`）。
4. **Apple TV 模拟器（`79C34677-305D-44BD-9D8F-61D404FA3C13`，`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）**：
   - `NastartTVTests` 全量 → **122/122 通过，0 失败**（含 `TVFavoritesRecentsCreatePlaylistAndRoutePolicyTests`）；
   - `NastartTVUITests/TVLaunchTests` 音频定向 **11/11 通过，0 失败**。
5. **通用真机 `Release`（`CODE_SIGNING_ALLOWED=NO`）**：
   - `generic/platform=iOS` 与 `generic/platform=tvOS` 均 `** BUILD SUCCEEDED **`；
   - 核验 `Nastart.app/Info.plist` 无伪造 CarPlay 声明、`Nastart.entitlements` 无伪造 `carplay-audio`、`NastartTV.app/Info.plist` 含 `UIBackgroundModes: audio`。

---

## 三、待 Muse 真机核对与阻塞说明

- **不重测已通过项**：Queue/旋转保持、Seek 与歌词定位、3B 流规格展示、iPhone 13 真实锁屏上屏、3C TLS 请求关联。
- **本批真机清单**（按各自签装窗口，保留原保存 DSM 域名和端口，禁止改 NAS 真实文件/歌单/评分/凭据/端点/证书）：
  1. **iOS / iPadOS**：验证顶层「我喜欢」（AS 仅本机 vs Navidrome 服务端同步）与「全部播放」、歌单 2×2 拼图与 `0 首` 区分、「＋ 新建歌单并加入」（用个人测试/可删歌单或先验取消/只读，确认勿损用户真实歌单）及「最近播放」（普通歌从 `00:00` 起播）。
  2. **外部路由与系统音频会话**：AirPlay 目标设备连续 30 秒外放近距离实声录像、耳机/蓝牙断开不外放（`audio_route_change` 触发暂停）、真实来电中断恢复规则（`audio_interruption` 不偷播已暂停/睡眠定时曲目）、VoiceOver 实际读屏与 iPad 新版触控。
  3. **Apple TV 4K**：Home/Back 退后台连续 >=30 秒物理实声、实体 Siri Remote 操作「我喜欢 / 最近播放 / 新建歌单 / 左图右词与专辑详情」；若安装 `Release` 包前未更新带 CloudKit 能力的 tvOS 描述文件，仍以无 `NASTART_TV_ICLOUD` / Debug 包为对比说明（沿用 `MUSE-2026-12-08-TV-AUDIO-DSM-RELEASE-DEVICE-RECEIPT.md` 已记录的 CloudKit `SIGTRAP` 签名边界）。
  4. **CarPlay 第 4 批**：当前处于代码前置与权限门槛审计阶段，**禁止仅改 `Info.plist` 上车测试**；须等 Apple Developer 批准 `com.apple.developer.carplay-audio`、App ID 开通并嵌入重签 Provisioning Profile 且开启 `NASTART_CARPLAY_ENTITLED` 后，再于停车状态下真车实测。
