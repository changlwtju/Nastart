# 2026-12-07 统一音频重构第 3 批：全曲库连续切歌、主页面高频控件、Seek 优化与多格式测试

> 基于工作树 `main@9f6f095c` + 既有未提交修改继续推进；未覆装任何真机（Apple TV 当前 `4016` 阻塞延至晚间恢复），未改真实 NAS 文件、账号、DSM 域名/端口、歌单或证书策略。

---

## 1. 本批核心交付

1. **全曲库连续上下曲切换（解决单曲/小专辑首尾无法切歌）**
   - [MediaPlaybackQueue.swift](../../../../ios/Nastart/Nastart/Playback/Core/MediaPlaybackQueue.swift)：新增 `AudioQueueSwitchingScope`（`.library` 默认按整个曲库连续切歌 / `.collection` 仅当前列表）、`AudioQueueSwitchingPreferences` 与纯函数队列构建器 `AudioLibraryQueueBuilder`：从专辑、歌手、搜索或全部歌曲起播时，保留所选专辑内连续曲序，并在前后自动衔接全曲库曲目（以已有位置或按歌名自然序接入）；显式从**歌单**或**文件夹**起播时保留列表作用域不跨区跳出。
   - [SubsonicClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SubsonicClient.swift)：新增 `librarySongs(_:offset:count:)`（优先 `rest/search3.view` 空关键词分页获取曲库曲目，首屏为空或不支持时自动回落 `rest/getRandomSongs.view`）与 `SubsonicRandomSongsPayload`。
   - [NavidromeStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeStore.swift) & [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)：总览加载 `librarySongs` 并在 `NavidromeCategoryTab` 增补「歌曲」视图及「播放全部 / 加载更多」；`attachPersistence` 支持队尾剩余 `<= 5` 首时静默追加下一页（遵循授权代次锁与防重复）；`NavidromePlaylistDetailView` 保留 `keepCollectionScoped: true`。
   - [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)：`AudioStationStore.playbackQueue` 接入 `AudioLibraryQueueBuilder` 与已加载 `songs`，并在 `launchPlayback` 绑定队尾自动续载（`playlists` 与 `folders` 传入 `keepCollectionScoped: true`）。
   - [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)：`PlayerSettingsView` 的「音频播放」分组新增「上下曲切换范围」选择器。

2. **播放页主界面高频控件直出与诚实收藏状态**
   - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift) & [NavidromeStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeStore.swift)：在 `AudioPlaybackSongActions` 新增显式布尔标记 `favoritesSyncToServer`（`Navidrome` 为 `true`，`Audio Station` 固定 `false`）。
   - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：
     - 标题行右侧直接放置 **`喜欢 / 取消喜欢`**（`audio.player.favorite_button`）与支持歌单源时的 **`加入歌单` 快捷按钮**（`audio.player.quick_playlist_button`，改用 `.sheet(item: $optionsSheet)` 直接进入歌单选择视图）；切换喜欢后的底部轻提示依据 `favoritesSyncToServer` 诚实展示服务端同步或「仅本机收藏（不同步服务端）」。
     - 主控栏对称扩展为 **`随机`**（`audio.player.shuffle`）、**`上一曲`**、**`播放/暂停`**、**`下一曲`**、**`循环模式`**（`playback.queue.repeat`）；保留单曲独立文件时隐藏空占位的原有布局契约，并在多曲队列中清晰灰显边界状态。
     - 紧凑底栏在 `[封面 | 歌词]` 与 `队列` 旁补入原生 `AirPlay` 路由按钮（`audio.player.airplay_quick`）。

3. **Seek 状态机、纯音频缓冲调优与多格式合成基准**
   - [MediaPlaybackQueue.swift](../../../../ios/Nastart/Nastart/Playback/Core/MediaPlaybackQueue.swift)：新增 `AudioSeekCoordinator`，负责立即锁定乐观时钟与歌词高亮、合并连续寻址，并在后续异步时钟到达目标容差内后测算真实 `latencyMs`。
   - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) & [Localizable.strings (en)](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) / [Localizable.strings (zh-Hans)](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)：`AudioPlaybackSession` 将 Seek 统一路由至毫秒级 `player.time` + `AudioSeekCoordinator`，仅在暂停态即时同步，播放态由后续 `VLCMediaPlayerDelegate` 异步回调核实落地并上报 `diagnostics.media.audio_seek_settled`；纯音频 `:network-caching` / `:file-caching` 调至本地 `250 ms` / 内网 `400 ms` / 公网 `800 ms`。
   - [SubsonicClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/SubsonicClientTests.swift)、[MediaPlaybackQueueTests.swift](../../../../ios/Nastart/NastartTests/MediaPlaybackQueueTests.swift)、[AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift) & [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)：补充全曲库队列展开、Seek 状态机、7 种格式（`WAV`、`MP3`、`M4A-AAC`、`ALAC`、`FLAC`、`OGG`、`OPUS`）本地 HTTP Byte-Range 解码与 Seek 延迟回归，以及主界面直出控件与收藏披露 UI 回归。

---

## 2. 本轮实跑验证（均在最后一次产品代码改动后执行）

| 检查项 | 环境 / 目标 | 结果与实测明细 |
| :--- | :--- | :--- |
| `swift test --package-path ios/Nastart/Packages/NetworkMedia --filter "Subsonic\|Audio"` | macOS SwiftPM | **29/29 通过**（0 跳过、0 失败；含 `testSubsonicLibrarySongsAndRandomSongsFallback`） |
| iPhone 13 单元测试 (`NastartTests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` (iOS 26.5) | **277 项执行，276 通过，1 既有跳过（`NonPlaybackPolicyTests`），0 失败**：`AudioLyricsTests` **40/40**（7 格式本地 HTTP Range Decode + Lyric Seek 落地耗时均测得 `0–1 ms`，本地 MP3/WAV seek 落地 `0–4 ms`）、`MediaPlaybackQueueTests` **20/20**、`MiniPlayerTests` **16/16**、`NonPlaybackPolicyTests` **201（200 通过 / 1 跳过）** |
| iPhone 13 音频 UI 测试 (`OfflineMediaUITests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` | 定向 **12/12 音频 UI 用例全通过**（含新增 `testAudioMainStageQuickControlsAndFavoriteAction`；注：此前全量跑时既有非音频用例 `testWebDAVPasswordVisibilityWithTouchAndKeyboard` 在模拟器软键盘焦点态报 `offline.connection.togglePassword` `Not hittable`，本次未改 WebDAV 连接页） |
| iPad 单元测试与音频/平板 UI 测试 | Simulator `3488A178-6D7D-41ED-9A65-04D473854CE0` (iOS 27.0) | **76/76 单元测试通过**（`AudioLyricsTests` 40 + `MediaPlaybackQueueTests` 20 + `MiniPlayerTests` 16）；定向 **5/5 平板与音频 UI 用例全通过**（0 跳过、0 失败） |
| `NastartTV` Generic Release 编译 | `generic/platform=tvOS`, `ARCHS=arm64`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |
| `Nastart` iOS Generic Release 编译 | `generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |

---

## 3. 待真机 / 后续批次验证项

- **真机实声与转码/跨库切换验收（待 Muse 下轮更新真机）**：
  - iPhone 13 (`iOS 16.3.1`)、iPhone 18 Pro Max (`iOS 27.0`)、iPad (`iOS 26.6`)：使用真实 Synology Audio Station（含单曲专辑、多曲专辑、转码 MP3 320k 与直通无损）及 Navidrome，实测「按整个曲库」跨专辑上下曲、主界面点赞（Navidrome 同步 vs Audio Station 本机收藏）、直达加歌单，并采集真实 NAS 网络下的 `diagnostics.media.audio_seek_settled` `latencyMs`。
  - 真实 NAS 冷门音频格式补充：`APE`、`WMA`、`DSF/DFF`、`DTS` 等当前缺少离线编码样本的格式，仍需真机实盘确认可解性与 Seek 行为。
- **Apple TV (`Appletv`)**：仍受此前 `CoreDevice 4016` 阻塞，待用户/Muse 恢复连接后补装当前最新代码并验收三入口共享播放、实体 Siri Remote 与实际出声。
- **CarPlay（已独立规划至第 4 批）**：当前无 `com.apple.developer.carplay-audio` Entitlement 与 `CPTemplateApplicationSceneDelegate`，待苹果开发者权限申请确认后单批接入。
