# 2026-11-30 第 4 号大目标第 2 件：Navidrome / Subsonic 与完整音乐队列（全端实现与真机部署）

## 实现内容

1. **纯 Swift / CryptoKit Subsonic / OpenSubsonic REST 客户端（`NetworkMedia`）**：
   - 新增 [SubsonicClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SubsonicClient.swift) 与单测 [SubsonicClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/SubsonicClientTests.swift)（零 GPL 代码，复用 `PublicMediaServiceTransport` / `MediaServiceReadRequest` 与固定叶证书校验）。
   - 采用 Subsonic 1.16.1 加盐 MD5 令牌鉴权（`u` + 随机 `s` + `t=md5(password+s)`，URL 查询串不出现明文密码），支持 `ping` 账号校验与错误码 `40/41/50` 映射、`getAlbumList2`（最新 / 常听 / 最近播放 / 名称 / 收藏）、`getAlbum`、`getArtists`、`getArtist`、`getPlaylists`、`getPlaylist`、`search3`、`stream`（`原流直出 / MP3 320k / MP3 192k / AAC 256k`）与 `getCoverArt` 封面拉取；所有日志路径经过 `redactedURL` 脱敏。
   - 新增跨端共享队列快照持久化 `SubsonicMusicQueueSnapshot` / `SubsonicMusicQueueStore`（仅写曲目元数据、当前曲目 ID、循环/随机与转码档位，不写任何密码、盐值或令牌 URL）。
   - 更新 [MediaServiceDiscovery.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaServiceDiscovery.swift) 与 [MediaServiceViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaServiceViews.swift)，让已核对 `.navidrome` / `.subsonic` 身份的服务在 iOS 与 tvOS「存储与媒体 → 媒体服务」均开放原生入口，且保留未鉴权 `ping` 探测边界（增补 [MediaServiceDiscoveryTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/MediaServiceDiscoveryTests.swift) 用例）。

2. **完整音乐队列与凭证隔离（iPhone / iPad / Apple TV）**：
   - 扩展 [MediaPlaybackQueue.swift](../../../../ios/Nastart/Nastart/Playback/Core/MediaPlaybackQueue.swift) 的 `OrderedPlaybackQueue`，新增 `append(_:)`、`insertNext(_:)` 与 `move(fromOffsets:toOffset:)`（同步维护 `requests`、`shuffledRequests` 与 `currentIndex`）。
   - 接入 [FolderPlaybackPresentation.swift](../../../../ios/Nastart/Nastart/Playback/FolderPlaybackPresentation.swift)（新增 `append`、`insertNext`、`move` 与 `onQueueChange` 回调）及 [NowPlayingListView.swift](../../../../ios/Nastart/Nastart/Playback/NowPlayingListView.swift)（`EditButton` + `.onMove` 拖拽调序、左滑移除、清空）。
   - 接入 [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)（新增 `sourceSongID`、`append`、`insertNext`、`moveTrack`、`clearQueue`、`onQueueChange` 与列表长按「上移一位 / 下移一位 / 从队列移除 / 清空队列」）。
   - [KeychainStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/KeychainStore.swift) 与 [TVAccountVault.swift](../../../../tvos/NastartTV/Sources/TVAccountVault.swift) 新增端点作用域的 `SubsonicSession` 隔离读写与清除（不复用 NAS / Jellyfin / Emby 凭据）。

3. **iPhone / iPad 与 Apple TV 原生 Navidrome 音乐库页面**：
   - iOS / iPadOS 新增 [NavidromeStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeStore.swift) 与 [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)，支持账号登录/恢复、专辑/艺术家/歌单/搜索、音质转码策略、单曲「立即播放 / 下一首播放 / 加入队列末尾」、上次队列断点恢复条与 `LocalPlaybackResumeStore` 单曲续播，接入 [ServiceCardView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/ServiceCardView.swift)、[LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)、[LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift) 与 [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)（含手动添加 Navidrome / Subsonic）。
   - Apple TV 新增 [TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift) 并接入 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)（服务详情「打开音乐库」与「存储与媒体 → 媒体服务」）。

## 验证结果

1. **`NetworkMediaTests`（SwiftPM macOS）**：全量运行 **378 项执行（6 项既跳过，0 失败）**，含 `SubsonicClientTests`（5 项，含 MD5 令牌鉴权、错误码 40 拒登、编解码、转码 URL 作用域与队列快照持久化）及 `MediaServiceDiscoveryTests`（16 项）。
2. **iOS `NastartTests`（`iPhone 17e` Simulator，`Xcode 26.6`，`arm64`）**：运行 `MediaPlaybackQueueTests`（含 `testAppendInsertNextAndMoveKeepCurrentTrackAndShuffleConsistent`）+ `AudioLyricsTests` + `MiniPlayerTests` + `ServiceIconRegistryTests`，**48/48 全过，0 失败**。
3. **tvOS `NastartTVTests`（临时 `Apple TV 4K 3rd gen` Simulator，`tvOS 27.2`，`arm64`）**：**79/79 全过，0 失败**（含新增 `testTVAudioSessionQueueAppendInsertNextMoveAndClearNotifyObserver`；测毕已清理临时模拟器）。
4. **真机签名与四台设备覆盖安装**：
   - `Nastart.app`（`com.changliwen.nastart`，主二进制 SHA-256 `81ceed542fb64340592f89c0bbd850f21c232123bf8d9194844a98afd85938e9`）与 `NastartTV.app`（`com.changliwen.nastart.tv`，主二进制 SHA-256 `67e1fb428a95669836edecabf1d9d68894ffa9840fa3dc69ad06aa593146e71a`）均通过 `codesign --verify --deep --strict`。
   - **Apple TV**（`00008110-000235903E99801E`，`devicectl`）：保留数据覆盖成功（`before=18 after=18 equal=True`）并已拉起。
   - **iPad A16**（`00008120-000865400C920032`，USB `devicectl`）：保留数据覆盖成功（`before=28 after=28 equal=True`）并已拉起。
   - **iPhone 18 Pro Max**（`00008160-001468D401A0000A`，`devicectl`）：保留数据覆盖成功（`before=32 after=32 equal=True`）并已拉起。
   - **iPhone 13**（`00008110-001E543122E0401E`，USB `ios-deploy`）：保留数据覆盖成功（`before=33 after=33 equal=True`）。

## 待真机复核与下一步

- 真实 Navidrome / OpenSubsonic 服务端需在真机实盘连接测试「专辑 / 艺术家 / 歌单 / 搜索」、原流直出与转码切换、iOS 队列「下一首播放 / 拖拽调序 / 重启续播」以及 tvOS 遥控调序与歌词页面。
- 按既定路线，第 4 号大目标下一步可推进 **第 3 件：Plex**（或按用户需求配合 Muse 对 Audio Station / Navidrome / Emby 进行真机连调验收）。
