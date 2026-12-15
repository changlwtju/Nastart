# 交接：4 号大目标第 1 件 — Emby 原生接入

- 日期：2026-11-26
- 拆分：`docs/project/OTHER-MEDIA-BREAKDOWN.md`（第 1 件）
- 总纲：`docs/project/BIG-TARGETS-ROADMAP.md` 第 4 号；需求编号 UX-09
- 基线：main 当前 HEAD（工作区含 3 号第 1–4 件改动，未提交；以工作区现状为准）

## 1. 目标

给 Nastart 接入 Emby 的原生授权、媒体库浏览、视频播放与续播上报。做完后 Emby 与 Jellyfin 在 App 里是同等的一等公民：能登录、能进库、能播、能续播。

## 2. 现状（摸底结论，2026-11-26）

- Emby 目前只有发现层识别 + 端点候选，无独立授权/读库/播放。
- `MediaServiceDiscovery` 已对 `System/Info/Public` 做严格身份核验（`ProductName` + `Version` + `Id`）；`DSMClient` 已把 Emby 当 Jellyfin 端点候选验证可达性（端口 8096/8920）。
- 代码里的 `X-Emby-Token` 是 Jellyfin 鉴权头（Jellyfin 沿用 Emby 协议头），不是 Emby 支持——不要据此认为 Emby 已接。
- `MediaServiceObservation.nativeEndpoint()` 只对 Jellyfin 返回原生入口；UI 明文写着非 Jellyfin 服务"此版本尚未接入该服务的独立授权、媒体库浏览与播放"。
- Jellyfin 是参照系：SDK `jellyfin-sdk-swift` 2.1.0（MPL-2.0）、`JellyfinLoginView`、`saveJellyfinSession`、Keychain（服务名 `com.nastart.app.jellyfin`）、`JellyfinDeviceIdentity`、读库（`getUserViews`/`getItems`/`loadLibrary`）、播放（`LaunchpadPlaybackCore.Source` 目前仅 `.jellyfin, .fileStation`）、续播（`reportPlayback`/`reportPlaybackStart/Progress/Stopped` + `LocalPlaybackResumeStore`）。

## 3. 本件要做的事

1. **Emby 授权客户端**：用户密码认证（`POST /Users/AuthenticateByName`）与 API Key（`X-Emby-Token` 头或 `api_key` 参数）两种方式；会话与 token 存 Keychain（新服务名，勿复用 Jellyfin 的）；每设备唯一设备 ID（参照 `JellyfinDeviceIdentity` 模式，避免多设备互顶 token）。
2. **Emby 媒体库客户端**：Views 与 Items（`/Users/{userId}/Items` 分页、图片端点），模型与 Jellyfin 的 `JellyfinEntryKind`/`JellyfinMediaTrack` 对齐命名（Emby 前缀）。
3. **视频播放**：复用 Jellyfin 播放管线（KSPlayer、原画直放优先、HLS 回退）；新增 `PlaybackSourceKind` 与 `LaunchpadPlaybackCore.Source` 的 Emby 分支；解除 `nativeEndpoint()` 的 Jellyfin 独占 gating；播放地址与转码协商按 Emby 服务端能力来。
4. **续播上报**：播放开始/进度/停止上报，参照 Jellyfin 的 `reportPlayback*` 与本地续播合并策略（服务端进度与本地位置合并）。
5. **UI 与状态**：服务详情页、媒体库货架复用现有骨架；Emby 登录入口、连接状态、设置项；UI 文案中"此版本尚未接入"对 Emby 的提示随接入完成而去掉（只改 Emby，不动其他服务）。
6. **测试**：新增 XCTest 覆盖授权、读库分页、播放地址生成、续播合并；实现方自己编过、跑过相关测试再交回。

## 4. 技术要点（已核实）

- Emby REST API：`http[s]://host:8096/emby/`，文档 dev.emby.media，API Browser 在服务端。
- **关键：Emby 与 Jellyfin 线协议兼容**（同 MediaBrowser 鉴权头、同 `/Users/{id}/Items` 分页、同图片/流端点）。建议一个客户端 + flavor 标志同时服务两者，不要另起一套完全独立的协议栈；但 Emby 的客户端代码、会话模型、Keychain 记录须与 Jellyfin 分开，避免两服务 token 混淆。
- 官方无 Swift 客户端；`MediaBrowser/Emby.ApiClient.Swift` 已归档过期，不用。
- Emby 服务端本身现为闭源专有（3.5.3 起），但其 API 是公开文档化的，调 API 不构成许可证问题；本件不引入新第三方依赖。
- 证书/传输层复用现有 `CertificatePinStore`、`PublicMediaServiceHTTP`。

## 5. 不做

- 不做 Plex、Navidrome/Subsonic、Audio Station。
- 不改 Jellyfin、DSM、Agent、播放打磨（PX-03/PX-04）、Cloud 同步、Plus/StoreKit。
- 不改用户 NAS，不在用户 NAS 上安装 Emby（验证用隔离环境，见第 6 节）。
- 不引入新第三方依赖，不碰许可证。

## 6. 验证要求（实现方自己先做）

- 在隔离 Emby 服务环境（本地 Docker 或独立本机服务）上验证：登录（密码与 API Key 两种）、媒体库浏览（Views/Items 分页）、视频播放（首帧、续播）、续播上报（进度写入后重进能续播）。
- 用户 NAS 未装 Emby，**不要求在用户 NAS 上安装、不改 NAS**。
- 交回时附：改动文件清单、测试结果、隔离环境说明、已知局限（如转码协商未覆盖的情形）。

## 7. 可直接转发的 Codex 指令

> 在 /Users/lagransun/workspace/Nastart 用当前源码，实现 4 号大目标第 1 件：Emby 原生接入（原生授权、媒体库、视频播放、续播上报）。交接文档为 docs/handoffs/MUSE-TO-CODEX-OTHER-MEDIA-PIECE-01-EMBY-2026-11-26.md，拆分见 docs/project/OTHER-MEDIA-BREAKDOWN.md。关键点：Emby 与 Jellyfin 线协议兼容（同 MediaBrowser 鉴权头、同 /Users/{id}/Items 分页、同图片/流端点），用一个客户端 + flavor 标志服务两者，但会话模型与 Keychain 记录与 Jellyfin 分开；复用 Jellyfin 播放管线与现有 UI 骨架；新增 PlaybackSourceKind 与 LaunchpadPlaybackCore.Source 的 Emby 分支，解除 nativeEndpoint() 的 Jellyfin 独占 gating；用户密码认证（POST /Users/AuthenticateByName）与 API Key（X-Emby-Token 头或 api_key 参数）两种方式都要支持。不要改 Jellyfin、DSM、Agent、播放打磨、Cloud 同步、Plus/StoreKit；不要在用户 NAS 上安装 Emby，验证用隔离环境（本地 Docker 或独立本机服务）。实现方必须自己编过、跑过相关测试再交回，交回时附改动文件清单、测试结果、隔离环境说明与已知局限。
