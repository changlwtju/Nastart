# Emby 原生接入交接

2026-11-26，工作区 `/Users/lagransun/workspace/Nastart`，基线 `main/2f83dfb2` 加接手时的未提交改动。第 4 号大目标第 1 件，归入 UX-09。源码面向 iPhone 和 iPad 的 Nastart iOS target，电视端待独立接入。

## 已接入

- 从 Emby 服务详情打开媒体库，或从「存储与媒体 → 影音媒体库」添加 Emby。连接管理使用已验证的端点或该端点自己的保存授权。显式 Emby 线索在共用 8096/8920 端口上优先于旧的 Jellyfin 端口推断。
- 先读无认证的 `System/Info/Public`，确认产品与服务器 ID，再执行密码认证或 API Key 用户选择。密码只用于当次请求。仅在已读到所选用户的 Views 后保存会话。恢复时再次比较服务器 ID。Keychain 服务名为 `com.nastart.app.emby`，设备 UUID 和端点会话使用设备专属记录。退出密码会话会尝试撤销 token，断开 API Key 会话只清本地记录。
- `MediaBrowserClient` 用 `flavor` 区分 Emby 与 Jellyfin，抽出既有 REST 请求、响应大小限制、证书 pin 和无重定向传输。Emby 的领域封装、会话和播放协商独立，Jellyfin 原有主登录、读库和播放器继续使用现有 SDK。Jellyfin 演职员读取复用同一传输。
- Views 后按 `StartIndex` 和 `Limit` 浏览电影、剧集、季与文件夹，走现有海报卡片、宫格和详情布局。海报用头部令牌从媒体服务器读取。
- `PlaybackInfo` 按 Emby 返回的播放能力优先选择原流，原流报错时用同媒体版本单次协商 HLS，服务器只给 HLS 时直接走该路线。播放器复用 Greenfield、KSPlayer/AVPlayer 和本机代理。Emby 代理拒绝换源重定向和跨源清单子请求。HLS 释放按本设备 ID 与播放会话 ID 结束转码。
- 开始、进度、停止由播放器跟踪器送出。密码走 `Sessions/Playing` 系列，API Key 用带用户 ID 的 `PlayingItems` 系列。按 Emby 服务器、用户和条目隔离本地书签。详情与起播共用服务端时间戳和本地检查点的合并规则。

## 改动文件

| 位置 | 文件 |
| --- | --- |
| `ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/` | `EmbyClient.swift`、`MediaBrowserClient.swift`、`JellyfinCreditsSource.swift`、`MediaServiceDiscovery.swift`、`MediaServiceViews.swift` |
| `ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/` | `EmbyClientTests.swift` |
| `ios/Nastart/Nastart/Features/Launchpad/` | `EmbyLibraryStore.swift`、`EmbyLibraryView.swift`、`LaunchpadLayoutViews.swift`、`LaunchpadMediaLibraryViews.swift`、`LaunchpadServiceDetailViews.swift`、`ServiceCardView.swift`、`LaunchpadPlaybackCore.swift`、`LaunchpadView.swift` |
| `ios/Nastart/Nastart/Features/Devices/` | `DevicesView.swift` 中的共享媒体代理 |
| `ios/Nastart/Nastart/Playback/` | `Core/PlaybackIntent.swift`、`Core/PlaybackPlanningPolicy.swift`、`GreenfieldPlaybackBridge.swift`、`GreenfieldVideoPlayerView.swift` |
| `ios/Nastart/Nastart/` | `Core/Stores/KeychainStore.swift`、`en.lproj/Localizable.strings`、`zh-Hans.lproj/Localizable.strings` |
| `ios/Nastart/` | `Nastart.xcodeproj/project.pbxproj` |
| 项目维护 | `PROGRESS.md`、`docs/project/OTHER-MEDIA-BREAKDOWN.md`、`docs/project/BIG-TARGETS-ROADMAP.md`、`docs/project/DEVELOPMENT_STATUS.md`、`docs/project/PLAYBACK_EXPERIENCE_PRIORITIES.md`、`docs/handoffs/CURRENT-PLAYBACK-HANDOFF.md`、`docs/architecture/VIDEO_PLAYBACK_PIPELINE.md`、`docs/testing/PLAYBACK-FUNCTION-MATRIX.md`、本交接 |

## 构建与测试

- 本机 macOS arm64 的 NetworkMedia XCTest 29 项通过，包含 Emby 7 项、Jellyfin 演职员 7 项、服务发现 15 项。Emby 夹具覆盖产品与服务器错配、密码、API Key 选用户、Views、分页、原流与 HLS URL、外部源拒绝、转码停止、两种上报路由和新旧进度合并。使用内存传输与虚构地址。
- Xcode 27.2 工具链按 iOS 16.0 模拟器 arm64 目标编译当前 iOS App 全部 Swift 源和 NetworkMedia，复用本机已解析的构建依赖。Debug 主可执行文件和动态库均链接通过，SHA-256 分别为 `c13b0087f788e75389a084fee4a149f22854dca35ba3730d0be0256e0c7d1561` 与 `a6ec9677604365f5418ad68bca0ea9f516bf019e2aa6a24a8c5c0291755de0c6`。这是编译链接产物，签名、标准 App 打包和启动仍待可用 Xcode 会话。
- 标准 `xcodebuild` 在工作区识别阶段返回 66，同时 CoreSimulatorService connection refused。当前 Docker Desktop 的 `desktop-linux` socket 缺失，回环 bind 返回 `Operation not permitted`，命令环境解析 GitHub 失败。未启动真实 Emby，未产生真实媒体画面、服务器持久化进度或已安装设备证据。证据目录为 `/tmp/nastart-emby-20261126`。

    swift test --package-path ios/Nastart/Packages/NetworkMedia --filter 'EmbyClientTests|JellyfinCreditsSourceTests|MediaServiceDiscoveryTests'

## Muse 实机前的隔离验收

1. 在有本机 Docker 权限的 Mac 上运行独立 Emby Server，配置和媒体各用临时目录。模拟器验收可将容器的 8096 映射到 Mac 的 `127.0.0.1:18096`。生成 49 个以上的本机样本至少跨两页，另备一段足够长的片子以跨过服务端的续播阈值。记录 Emby Server 版本，服务和样本留在隔离环境。
2. 用当前工作区构建 Debug。先在模拟器走「存储与媒体 → 影音媒体库 → 添加 → Emby」，输入测试服务地址。核对密码授权、退出、API Key 选具体用户、杀 App 冷启恢复、Views 和第二页、电视剧目录及海报。
3. 两种授权都实际播到阈值以后退出。记录首画面与推进的时间、开始/进度/停止请求状态，从独立读库请求确认该用户的 `PlaybackPositionTicks`，再重进确认从对应位置播放。用经服务端协商返回 HLS 的样本重测，另测原流失败后 HLS 接管、清单与片段和编码停止。
4. 做现有 Jellyfin 的单条登录恢复与短播对照。用户指定设备后按项目约定逐台核最新包并保留数据覆盖。验证失败回传平台、源码及包身份、Emby 版本、端点形态、操作路径、HTTP 状态、脱敏请求字段及首帧/进度证据。
5. 已知覆盖边界包括电视端入口、跨源 CDN 或重定向、其他转码协议、Live TV、多版本切换及外置字幕。真实 Emby 的 API Key 用户进度写回和按服务器配置的 HLS 续播需实测。

协议依据 [用户认证](https://dev.emby.media/doc/restapi/User-Authentication.html) · [API Key](https://dev.emby.media/doc/restapi/API-Key-Authentication.html) · [PlaybackInfo](https://dev.emby.media/reference/RestAPI/MediaInfoService/postItemsByIdPlaybackinfo.html) · [Playback Check-ins](https://dev.emby.media/doc/restapi/Playback-Check-ins.html)。
