# 4 号大目标：其他媒体服务 — 拆分

- 总纲：`docs/project/BIG-TARGETS-ROADMAP.md` 第 4 号（Emby/Plex/Navidrome/Subsonic/Audio Station：原生授权、媒体库、播放/音乐队列完整能力）
- 需求编号：UX-09（进行中）——统一存储/媒体来源界面、NAS 上下文接入与服务发现/授权恢复。4 号拆分在其下拆件，不新建编号。
- 摸底：2026-11-26（只读调查，未改代码）。结论：五服务真正的原生授权、媒体库、播放/音乐队列完整能力目前都是零；已交付的只是"识别/状态"层（共享发现模块，67 测试通过）。`MediaServiceObservation.nativeEndpoint()` 只对 Jellyfin 返回原生入口；UI 明文写着非 Jellyfin 服务"此版本尚未接入该服务的独立授权、媒体库浏览与播放"。
- 节奏：一次只做一件，拆成小件一件一件交接给 Codex；交接只含他要实现的代码，其他由 Muse 做。

## 用户定夺（2026-11-26 23:18）
- **做哪几家**：NAS 上现在只有 Jellyfin 在跑；但 App 要上架售卖，需考虑兼容 **Emby、Plex、Navidrome** 三家。Audio Station 暂不做（用户未提及；DSM 专属，后续有需要再加）。
- **音乐队列**：做**完整队列**（非设计文档 V1 的"轻浏览 + 基础队列"）。完整队列指：加歌/删歌/调序/清空/随机/循环/正在播放列表/断点续播，队列状态持久化。歌词、scrobbling、离线、CarPlay 仍不在范围，除非用户另行要求。
- **顺序**：Emby → Navidrome/Subsonic → Plex（Plex 最难，放最后）。

## 现状速览

| 服务 | 现状 | 接入难度 |
|---|---|---|
| Emby | iOS 已接授权、读库、搜索、播放与进度上报，并新增收藏和观看状态，真实服务验收待补 | 最低 |
| Navidrome | 仅 Subsonic ping 探测 + 静态样例音频库，无真实授权/读库/播放/队列 | 中（协议现成） |
| Subsonic | 与 Navidrome 共用探测族，无独立逻辑；折进 Navidrome 件 | 同上 |
| Plex | 仅无鉴权 identity 探测，无授权/读库/播放；无官方 API | 最高 |
| Audio Station | 仅名称/识别，明确排除在探测外；无 API 客户端 | 暂不做 |

## 拆分（共 3 件）

### 第 1 件：Emby（iOS 源码已接入，隔离实播待验）
- 2026-12-13 Apple TV 接入账号收藏分页、剧集收藏、电影与单集已看／未看。续播更新和账号晚响应隔离通过定向测试，真实 Emby 和实体遥控待现场。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-13-TV-EMBY-FAVORITES-AND-WATCHED.md)
- 2026-12-12 iOS 补收藏分页、影片与单集观看状态及剧集收藏，按账号持久化与书签回读待隔离服务复验。 [本批交接](../archive/handoffs/2026-12/CODEX-2026-12-12-EMBY-FAVORITES-AND-WATCH-STATE.md)
- 2026-11-26 iOS 模拟器 arm64 编译链接与 macOS 定向 XCTest 29 项通过。真实 Emby 服务、模拟器实际画面和进度写回待复核。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-26-OTHER-MEDIA-PIECE-01-EMBY.md)
- 原生授权（用户密码/API Key）+ 媒体库（Views/Items）+ 视频播放（复用 Jellyfin 播放管线）+ 续播上报。
- 依据：起点最近（线协议与 Jellyfin 兼容、端点候选与严格身份探测已有、设计 `MEDIA_SERVICE_FLOWS.md` §6 完整）；先做它等于立下新服务接入的模板。
- 不做：Plex、音乐服务；不改 Jellyfin、DSM、Agent、播放打磨。

### 第 2 件：Navidrome / Subsonic（全端源码已接入并覆盖安装，真实服务待验收）
- 2026-12-13 iOS 专辑、歌单与艺术家子页加入本地搜索。Audio Station 复用匹配规则，真机简繁查询、iPad 空态与恢复顺序通过。Navidrome／Subsonic 待独立授权真实库，补筛选及原集合续播与相邻曲。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-13-IOS-MUSIC-COLLECTION-SEARCH-DEVICE.md) · [离线交接](../archive/handoffs/2026-12/CODEX-2026-12-13-IOS-MUSIC-COLLECTION-SEARCH.md)
- 2026-11-30 已在 `NetworkMedia` 实现纯 Swift + CryptoKit（无 GPL 依赖）Subsonic/OpenSubsonic 1.16.1 客户端 `SubsonicClient` 与跨端队列快照 `SubsonicMusicQueueStore`；扩展 `OrderedPlaybackQueue` 支持 `append`、`insertNext` 与 `move` 调序；接入 iPhone/iPad/Apple TV 端点隔离凭据、专辑/艺术家/歌单/搜索、原流及转码播放与断点队列恢复，并完成四机保留覆盖。`NetworkMediaTests` 378 项（6 跳过，0 失败）、iOS `NastartTests` 定向 48/48 与 `NastartTVTests` 79/79 全过；真实 Navidrome 服务实机复验待续。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-30-OTHER-MEDIA-PIECE-02-NAVIDROME-SUBSONIC.md)
- Subsonic 协议客户端（纯 Swift 自研、加盐 MD5 令牌鉴权）+ 用户认证 + 音乐库（专辑/艺人/歌单/搜索）+ 音频播放 + **完整音乐队列**（加歌/插队下一首/删歌/调序/清空/随机/循环/正在播放列表/断点续播，队列持久化）。
- 依据：一个协议覆盖两个产品；设计 §7 完整；音乐范围比视频窄。
- 不做：歌词、scrobbling、离线、CarPlay（除非用户另行要求）；不做 Emby、Plex；不改 Jellyfin 播放。

### 第 3 件：Plex（全端源码已接入并覆盖安装，真实服务待验收）
- 2026-12-13 iOS 播放器全剧选集及 tvOS 同级目录读取补齐跨页。离线 HTTP 夹具覆盖短页、正文或响应头窗口、跨页同 ID、无总量结束与错位。真实 Plex 长剧待现场。 [本批交接](../archive/handoffs/2026-12/CODEX-2026-12-13-ATTENTION-LINK-AND-PLEX-PAGING.md)
- 2026-11-30 已在 `NetworkMedia` 实现纯 Swift `PlexClient`（零 GPL 依赖），支持 `plex.tv` PIN/OAuth 授权与资源发现、直连令牌校验、`sections`/`continueWatching`/`items`/`children`/`search`、Direct Play 与 Universal HLS 转码、`/:/timeline` 上报与封面拉取；iPhone / iPad（`PlexLibraryView` + `AuthenticatedMediaStreamProxy`）与 Apple TV（`TVPlexView` 扫码二维码 + 4 位 PIN + `TVPlaybackSourceAdapter.plex`）均已完成接入与四机覆盖安装。`NetworkMediaTests` 380 项（6 跳过，0 失败）、iOS 定向 52/52、`NastartTVTests` 79/79 全过；真实 Plex 服务实播待续。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-30-OTHER-MEDIA-PIECE-03-PLEX.md)
- plex.tv PIN/OAuth 授权 + 服务器发现与选择 + Library Sections + 视频播放（含转码会话）。
- 依据：自研纯 Swift `PlexClient` 与 `PublicMediaServiceTransport`（零额外依赖）。
- 不做：Emby、音乐服务；不改 Jellyfin。

## 许可证红线（结合 3 号第 3 件 GPL 背景）
- 候选依赖均为 permissive/弱 copyleft，无新增 GPL 暴露：SwiftSonic MIT、PlexKit MIT、jellyfin-sdk-swift MPL-2.0（已在用）。
- 不要把 GPL-3.0 的完整客户端 App（如 Amperfy、Plozz、Strimr）当作依赖或直接搬代码，只可作协议实现参考。
- Emby 服务端本身现为闭源专有（3.5.3 起），但其 API 是公开文档化的，调 API 不构成许可证问题。

## 验证环境
- 用户 NAS 未装这三项服务，不要求安装、不改 NAS；真实兼容验证须用隔离环境/独立本机服务环境。
- Plex PIN 流、Subsonic 能力扩展均已单列为待验项。
