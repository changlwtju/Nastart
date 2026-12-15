# Audio Station 歌单 2×2 拼图校验修复与最近播放重选起播修正（2026-12-08）

> 状态：**已完成根因定位、代码修补、全端单测/模拟器回归与 iOS/tvOS 通用 Release 编译验证（未自行覆装真机；未改真实 NAS 文件、正式歌单、评分、凭据、端点与证书策略）**  
> 对应回执：[MUSE-2026-12-08-AUDIO-FAVORITES-PLAYLIST-DEVICE-RECEIPT.md](MUSE-2026-12-08-AUDIO-FAVORITES-PLAYLIST-DEVICE-RECEIPT.md)（iPhone 13 主程序 `d69010ba...` / 测试单 `Muse UAT 1208 0445`）

---

## 一、根因分析与代码修正

### 1. Audio Station 歌单 2×2 封面拼图（列表仅显示 1 张图问题）
- **实查根因**：
  1. [AudioStationClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift) `playlistSongs` (`SYNO.AudioStation.Playlist method=getinfo`) 解析曲目时保留 `song.id` 与 `song_tag["album"]`，但真实 NAS 曲目（如部分周杰伦专辑）常缺失 `album_artist`；原有 `AudioStationStore.playlistCollageAlbums(for:)` 直接跳过 `song.coverAlbum == nil` 的曲目，导致 `Muse UAT 1208 0445`（4 首来自 4 张不同专辑）在重进详情前后都只留 1 个候选而落成单张封面（保留原有 `song.coverAlbum` 严格语义不改动既有专辑校验测试）。
  2. 原歌单列表行还将 `size: 48` 传给拼图子视图导致 23pt 子格尺度错配，且原并发键用 `Set<String>` 会在预取在途时直接提前返回空图数组。
- **修正方案**：
  1. [AudioStationClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift) 新增 `AudioStationPlaylist.extractPlaylistArtworkCandidates(from:)` 与 `AudioStationPlaylistArtworkCandidate`：按同专去重提取不同专辑候选、统计 `filteredMissingAlbumArtistCount`，不再因缺少 `album_artist` 丢弃候选。
  2. [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift) 新增 `AudioStationPlaylistArtworkTile` 与 `AudioStationStore.ensurePlaylistArtworkResolved`（用 `[String: Task<Void, Never>]` 合并等待在途任务、切账号/登出时递增 `authorizationGeneration` 并取消清理旧缓存）：
     - 仅在同源校验后计数有效图片：`song.coverAlbum` 先走 `albumCoverURL`/`playedArtwork`，缺 `album_artist` 时走该曲自身精确的 `coverURL(song_id)` (`getsongcover`) / 同授权 `playedSongArtwork` / `self.albums` **唯一匹配**专辑目录；**绝不跨专辑猜封面，绝不用曲目数代替有效图数**。
     - `0` 张有效图展示占位并区分 `0 首` / `N 首`；`4 首仅 1 张有效图` 显示该 1 张完整封面；`2–4 张已验证同源图` 由共享 `AudioStationPlaylistCollageThumb`（不传冲突 `size`）渲染精确 `2×2` 拼图，并输出脱敏日志 `stage=playlist-collage`（记录 `songs`、`candidates`、`filteredMissingAlbumArtist`、`validImages`）。

### 2. 最近播放重选暂停普通歌曲产品规则与起播状态修正
- **明确产品规则**：在「最近播放」中点选普通歌曲（`!song.allowsListResume`）**必须重置到 `00:00`（无续播弹窗）并立即起播**，不得因上一次停在 `00:05` 而静默保持暂停；播客/有声书/长音频保留 `AudioListResumePolicy.allowsResume` 续播提示，睡眠定时与来电中断守卫保持不变。
- **修正方案**：
  - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) `AudioPlaybackSession` 新增 `showsPauseControl`（`!isPausedByUser && !didRequestStop && errorMessage == nil && (isPlaying || isBuffering)`）接入 `DedicatedAudioPlayerView.playButton` 与 [MiniPlayerBar.swift](../../../../ios/Nastart/Nastart/Playback/MiniPlayerBar.swift)，避免点播刚进入 `.opening`/`.buffering` 阶段时（尚未出 `first_clock` 前）按钮错误显示成暂停态「播放」图标（保留 `session.isPlaying` 原真值语义与 `play()` 初始 `isBuffering = true`）。
  - 放宽 `AudioPlaybackSession.scheduleStartupPlayRetry()` 对重切会话瞬时未进入 `.opening` 状态的判定，在 `!didRequestStop && !isPausedByUser && errorMessage == nil && !player.isPlaying` 时重配 `AVAudioSession` 并重发 `player.play()`。

---

## 二、最终编辑后验证结果（零失败）

1. **`NetworkMediaTests`**：`swift test --package-path ios/Nastart/Packages/NetworkMedia` → **454 执行，6 既有跳过，0 失败**（含 `testExtractPlaylistArtworkCandidatesKeepsMissingAlbumArtistAndDedupesSameAlbum`）。
2. **iPhone 13 模拟器（`FB419079-E9C7-40A0-97D9-7F884CED5777`）**：
   - `NastartTests`（`AudioLyricsTests` 52 + `AudioPlaylistRecentsCarPlayTests` 5 + `MiniPlayerTests` 16）→ **73/73 通过，0 失败**（含 `testAudioStationPlaylistCollageCoversZeroOneValidFourValidReopenAndAccountIsolation`、`testRecentPlaybackReselectOrdinaryPausedSongStartsFromZeroWithActivePlayIntentWhilePodcastKeepsResume`）；
   - `OfflineMediaUITests` 定向 **7/7 通过，0 失败**。
3. **iPad (A16) 模拟器（`E34E8DD8-0C53-4D24-BB2A-E896E7366544`）**：`OfflineMediaUITests` 定向 **4/4 通过，0 失败**。
4. **Apple TV 模拟器（`79C34677-305D-44BD-9D8F-61D404FA3C13`）**：`NastartTVTests` **122/122 通过，0 失败**。
5. **通用真机 `Release` 编译（`CODE_SIGNING_ALLOWED=NO`）**：`generic/platform=iOS` 与 `generic/platform=tvOS` 均 `BUILD SUCCEEDED`；核验 `Nastart.app/Info.plist` 无 CarPlay 场景声明、`Nastart.entitlements` 无 `com.apple.developer.carplay-audio`、`NastartTV.app/Info.plist` 含 `UIBackgroundModes: audio`（tvOS Release 仍受 CloudKit 描述文件门槛约束，不绕过）。

---

## 三、转交 Muse 待验项（保持真机约束）

- **保留已过项不重测**：iPhone 13 Audio Station 本机收藏/取消/全部播放、个人测试单新建/去重/「共享歌曲 0 首」、Navidrome 服务端收藏/取消、`00:05 -> 00:00` 无续播提示及此前已过队列旋转/Seek/3B/锁屏/3C TLS 关联。
- **需 Muse 真机核对**：
  1. 更新后的 iOS 候选在 iPhone 13 复查保留测试单 `Muse UAT 1208 0445`：歌单列表与首页拼图在进入详情前后均展示 **2×2 四图**（可附取 `stage=playlist-collage` 日志确认 `filteredMissingAlbumArtist` 与 `validImages=4`），对照 0 首、仅 1 张有效图、重开及切账号隔离；
  2. 从「最近播放」重新点选停在 `00:05` 的普通歌曲，验证回到 `00:00` **立即显示「暂停」并实际推进时钟/近距实声**，同时核播客仍保持续播提示；
  3. 补齐 iPad 收藏/歌单/最近播放、Navidrome 新建歌单/拼图、Route/Interruption、TV Home/Back 实声（tvOS 按已有 Debug/有权限签名规则）与 VoiceOver；CarPlay 保持禁用。
