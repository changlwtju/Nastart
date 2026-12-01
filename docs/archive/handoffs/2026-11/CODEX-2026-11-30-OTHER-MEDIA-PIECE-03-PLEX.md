# 2026-11-30 第 4 号大目标第 3 件：Plex（全端授权、发现与视频播放部署）

## 实现内容

1. **纯 Swift Plex Media Server & plex.tv 客户端（`NetworkMedia`）**：
   - 新增 [PlexClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/PlexClient.swift) 与单测 [PlexClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/PlexClientTests.swift)（零 GPL 代码，复用 `PublicMediaServiceTransport` / `MediaServiceReadRequest` 与固定叶证书校验）。
   - 支持 `plex.tv` PIN/OAuth 授权（`POST /api/v2/pins?strong=true`、轮询 `GET /api/v2/pins/{id}` 与 `/api/v2/user`）、资源发现与多路线优先级排序（`GET /api/v2/resources?includeHttps=1&includeRelay=1`，按内网直连 / 公网 HTTPS / Relay 排序）、服务器令牌直连验证（校验 `machineIdentifier` 防身份冒用）。
   - 支持媒体库分区（电影/剧集 `sections`）、继续观看（`hubs/continueWatching`）、分页目录（`library/sections/{key}/all`）、剧集多级下钻（`children`）、条目详情与全库搜索（`search`）、直连 Direct Play 与 Universal HLS 转码（`start.m3u8` / `stop`）、`/:/timeline` 播放进度上报、封面转码拉取及 `redactedURL` 令牌脱敏。
   - 更新 [MediaServiceViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaServiceViews.swift)：在 iOS 与 tvOS「存储与媒体 → 媒体服务」为非冲突 `.plex` 候选提供「连接 Plex 媒体库」原生入口，同时保留 [MediaServiceDiscovery.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaServiceDiscovery.swift) 与 [MediaServiceDiscoveryTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/MediaServiceDiscoveryTests.swift) 既定离线边界。

2. **凭证隔离与全端播放路由（iPhone / iPad / Apple TV）**：
   - [KeychainStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/KeychainStore.swift) 与 [TVAccountVault.swift](../../../../tvos/NastartTV/Sources/TVAccountVault.swift) 新增客户端 `clientIdentifier`、全局 `PlexAccountSession` 及端点作用域 `PlexServerSession` 隔离存储。
   - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)、[PlaybackIntent.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackIntent.swift)、[GreenfieldPlaybackBridge.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldPlaybackBridge.swift) 与 [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 接入 `MediaPlaybackSource.plex` 与 `PlaybackSourceKind.plex`。

3. **iPhone / iPad 与 Apple TV 原生 Plex 媒体库及大屏 PIN 授权界面**：
   - iOS / iPadOS 新增 [PlexStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/PlexStore.swift) 与 [PlexLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/PlexLibraryView.swift)（plex.tv 网页授权码与轮询、服务器选择、直连 `X-Plex-Token`、电影/剧集网格、继续观看、搜索、`AuthenticatedMediaStreamProxy` 令牌隐藏、Direct Play 失败自动回落 HLS 转码及 `/:/timeline` 上报），接入 [ServiceCardView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/ServiceCardView.swift)、[LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)、[LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift) 与 [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)（含手动添加 Plex）。
   - Apple TV 新增 [TVPlexView.swift](../../../../tvos/NastartTV/Sources/TVPlexView.swift)（`plex.tv/link` 大号 PIN 码 + CoreImage 扫码二维码 + 自动发现服务器 + 直接令牌登录 + 海报墙与剧集详情）并接入 [TVUnifiedPlayback.swift](../../../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift)（`TVPlaybackSourceAdapter.plex`）与 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)。

## 验证结果

1. **`NetworkMediaTests`（SwiftPM macOS）**：全量运行 **380 项执行（6 项既跳过，0 失败）**，包含 [PlexClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/PlexClientTests.swift) 与 [MediaServiceDiscoveryTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/MediaServiceDiscoveryTests.swift)（16 项）。
2. **iOS `NastartTests`（`iPhone 17e` Simulator，`Xcode 26.6`，`arm64`）**：运行 `MediaPlaybackQueueTests`、`AudioLyricsTests`、`MiniPlayerTests`、`ServiceIconRegistryTests`、`VideoPlayerGestureAndPictureTests`，**52 项执行，0 失败**。
3. **tvOS `NastartTVTests`（临时 `Apple TV 4K 3rd gen` Simulator，`tvOS 27.2`，`arm64`）**：**79 项执行，0 失败**（测毕已删除临时模拟器）。
4. **真机签名与四台设备覆盖安装**：
   - `Nastart.app`（`com.changliwen.nastart`，主二进制 SHA-256 `7649b9e449f7605d1fb8a911080a9d55c64372091652ba8107e15b694a66499e`）与 `NastartTV.app`（`com.changliwen.nastart.tv`，主二进制 SHA-256 `414acf452c6c7f7b1fd66cd233517eaa0222212ad45259f08a1291c267235ed1`）均通过 `codesign --verify --deep --strict`。
   - **Apple TV**（`00008110-000235903E99801E`）：保留数据覆盖成功（`before=18 after=18 equal=True`）并已拉起。
   - **iPad A16**（`00008120-000865400C920032`）：保留数据覆盖成功（`before=28 after=28 equal=True`）并已拉起。
   - **iPhone 18 Pro Max**（`00008160-001468D401A0000A`）：保留数据覆盖成功（`before=32 after=32 equal=True`）并已拉起。
   - **iPhone 13**（`00008110-001E543122E0401E`）：保留数据覆盖成功（`before=33 after=33 equal=True`）。

## 待真机复核与下一步

- 真实 Plex Media Server 与 `plex.tv` 账号待隔离环境/真机复验：PIN 码网页/电视扫码授权、服务器路线切换、电影与连续剧 Direct Play / HLS 转码出画、音字幕选择及观看进度回写。
- 第 4 号大目标（Emby / Navidrome / Plex / Audio Station）代码侧至此已全部落地全端安装包，后续可按用户安排推进 **第 5 号（SFTP + FTP/FTPS 闭环）** 或与 Muse 配合完成各媒体服务实机连调验收。
