# Apple TV 视频／剧集队列与连续播放、iOS PX-03 自适应升档、及 SMB 越根中间路径防护（代码与离线／模拟器验证）

**日期**：2026-12-09  
**执行方**：Antigravity  
**约束**：未触碰真机、未改真实 NAS 文件/配置、未改账号/端点/TLS 策略、保持 CarPlay 禁用及 tvOS Release CloudKit 门槛。

## 1. 完成的三块核心工作

### Block A：Apple TV 视频与剧集队列及连续播放（对齐移动端体验）
- **队列模型与自动推进**：在 [TVUnifiedPlayback.swift](../../../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift) 新增 `TVVideoPlaybackQueueItem`、`TVVideoQueueRow` 与 `TVUnifiedPlaybackSession(items:startingIndex:)`，复用共享 `OrderedPlaybackQueue`（3 秒重播/切上一集规则、单曲循环 `replayFromBeginning()`、列表循环、保持当前项首位的随机模式与关闭随机恢复原序）。自然播完入口由 [TVPlaybackSession.swift](../../../../tvos/NastartTV/Sources/TVPlaybackSession.swift) 的 `TVPlayerControlsModel.onPlaybackEnded` 与 `TVUnifiedPlaybackControls.onPlaybackCompleted` 统一接入：先核查 `PlaybackSleepTimer.shared.handleCurrentItemCompleted()`（命中单集/片尾定时则停播并保存进度，不续播下集），再按单集循环或下一项自动推进，同时将 `TVUnifiedPlaybackSession.install` 的 `PlaybackNetworkContext` 从写死 `.unknown` 改为结合 `MediaLiveNetworkPolicy.shared.allowsClipPreview` 上报真实网络状态。
- **播放器呈现与无焦点回归隔离**：在 [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) 扩展 `TVPlaybackControlling` 默认实现与 `TVPlaybackPresentation`：仅当 `controls.hasVideoQueue`（队列大于 1 项）时才在控制栏展示「上一项 (`backward.end.fill`)」「下一项 (`forward.end.fill`)」「播放列表 (`list.bullet`)」及「更多设置」中的循环/随机选项与 `.queue` 选集面板；单视频播放维持原有 6 键聚焦顺序，确保既有单视频遥控焦点测试零回归。
- **四类视频来源接入**：
  - **DSM 文件夹视频**：[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 新增 `TVVideoFolderQueueBuilder`，从同目录非目录非音频可播视频中按当前列表/搜索顺序构建队列，并为每部视频匹配同目录外挂字幕。
  - **Jellyfin 剧集**：[TVJellyfinClient.swift](../../../../tvos/NastartTV/Sources/TVJellyfinClient.swift) 新增 `episodes(seriesID:)`（`SortBy=ParentIndexNumber,IndexNumber,SortName`），[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) `TVDetailView` 在 `Episode` 详情预加载同剧剧集并由 `TVJellyfinVideoQueueBuilder` 构建 `S*E*` 队列（单条视频/电影保持 1 项来源）。
  - **Emby／Plex 同级剧集或目录视频**：[TVEmbyView.swift](../../../../tvos/NastartTV/Sources/TVEmbyView.swift) 与 [TVPlexView.swift](../../../../tvos/NastartTV/Sources/TVPlexView.swift) 分别在目录／子项进入详情页时传递同级可播视频列表，构建 `TVEmbyPlaybackSheet` 与 `TVPlexPlaybackSheet` 连续队列。

### Block B：PX-03 播放中自适应画质恢复升档与防回荡
- **策略与状态机**：[PlaybackPlanningPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift) 新增 `PlaybackAdaptiveBitratePolicy.UpshiftTarget`（`.rendition(Int)` / `.original`）、`PlaybackAdaptiveBitratePolicy.upgradeTarget(...)` 与 `PlaybackAdaptiveUpshiftPolicy`：要求驻留不少于 `45s`、连续健康窗口不少于 `18s`、冷却 `45s`、健康缓冲余量（`>= 1.25 * targetSeconds`）、非卡顿与最新吞吐余量支持（公开网络不超过 `20 Mbps` 档位上限，源码率/私网充足时可恢复原画 `.original`），并内置 `120s` 防回荡上限锁定（若升档后短时回落降档，自动封顶在失败档位之下直至手动切源/切集），严格不覆盖用户固定清晰度选择。
- **接线与诊断**：[LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift) 为 `MediaPlaybackRequest` 增加 `adaptiveUpgradeRequestLoader` 并在运行时保留；[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) `playbackRequest` 抽取共享 `resolveFallbackRuntime`，在自动画质下提供 `adaptiveUpgradeRequest` 并记录 `diagnostics.jellyfin.playback_upshifted` / `diagnostics.jellyfin.playback_upshift_failed`（中英文键值同步写入 [zh-Hans Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) 与 [en Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)）；[GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 在 1 Hz 巡检与源替换提交钩子中联动降档封顶与平滑无感知替换，并上报 `automatic_upshift_requested`。

### Block C：SMB 越根中间路径重解析点（Reparse Point）与中毒目录项防护
- **中间路径与属性核查**：[SMBConnection.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SMBConnection.swift) 新增 `SMBPathPolicy`：先校 `base + path` 各分段禁止 `.` / `..` / 空串 / `\` / `:` / `\0`，在 `SMBConnection.open(_:directory:)` 通过 `openSingle` 逐层打开共享内**每一级中间祖先目录**（带 `SMB2_FILE_OPEN_REPARSE_POINT | SMB2_FILE_DIRECTORY_FILE`），逐层核对目录位与非重解析点（发现即关闭并返回 `.link` / `.invalidPath`）；[SMBLibrarySource.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SMBLibrarySource.swift) 的 `smbLocation` 统一经 `SMBPathPolicy.validatedSegments` 校验 `base` 与子路径。
- **目录项与重开文件防掉包**：`SMBConnection.parseDirectoryPage` 改用 `SMBPathPolicy.isSafeSegment` 拒绝服务端返回含 `/`/`\`/`:`/`\0` 或 `.`/`..` 的目录项；`SMBConnection.read(_:size:modified:offset:count:)` 与 `SMBPathPolicy.verifyFileIdentity` 除比对 `end_of_file` 与 `last_write_time` 外，同步比对首次打开记录的 `creation_time`，防范同体积同修改时间戳换文件攻击。

## 2. 验证实跑结果（最终编辑后）

| 套件／目标 | 命令或范围 | 结果 |
| --- | --- | --- |
| `NetworkMediaTests`（macOS） | `swift test --package-path ios/Nastart/Packages/NetworkMedia` | **455 执行，6 跳过（因缺 `impacket` 夹具的 `SMBLibrarySourceTests`），0 失败**（含新增 `testIntermediatePathConfinementAndPoisonedEntryFiltering`） |
| `NastartTVTests` + `TVLaunchTests` | Apple TV 4K 模拟器（`79C34677-305D-44BD-9D8F-61D404FA3C13`）全单元 + 4 项播放器 UI 测试 | **`NastartTVTests` 126/126 通过（含 3 项新增 TV 视频队列测试）；`TVLaunchTests` 4/4 通过，0 失败** |
| iOS `NastartTests` 定向（iPhone 13 模拟器 `FB419079-...`） | `PlaybackNextCoreTests` / `MediaPlaybackQueueTests` / `MiniPlayerTests` / `AudioLyricsTests` / `SFTPTransportTests` | **603 执行，1 跳过（模拟器无系统 PiP），0 失败**（其中 `PlaybackNextCoreTests` `510` 含 1 跳过、含新增 `testAdaptiveUpshiftPolicyTargetsStepsCooldownReserveAndAntiPingPong`；`AudioLyricsTests` `52`、`MediaPlaybackQueueTests` `21`、`MiniPlayerTests` `16`、`SFTPTransportTests` `4`） |
| 通用 Release 编译 | iOS (`generic/platform=iOS`) & tvOS (`generic/platform=tvOS`), `CODE_SIGNING_ALLOWED=NO` | **双端 `** BUILD SUCCEEDED **`** |

## 3. 未验收与后续交 Muse 事项

1. **SMB 活服务端实机／带 `impacket` 夹具测试**：本机未安装 Python `impacket`，真实 `SMBLibrarySourceTests`（6 项）及真机 SMB symlink/junction 中间目录拦截、真实 NAS 大文件读流需在有 `impacket` 或真实隔离测试共享环境复验。
2. **Apple TV 真机连续播放**：待 Muse 使用包含本批源码的重签包在 Apple TV 4K 验证 Jellyfin 剧集（及 DSM/Emby/Plex 多文件目录）上一项/下一项、3 秒规则、队列面板切换、`Menu` 返回与播完自动续播／片尾定时拦截，以及播放器 HDMI 实声与 UI 焦点。
3. **iOS 真机 PX-03 自适应升档**：待在可控限速→恢复宽带的真机 Jellyfin HLS 窗口观察 `automatic_upshift_requested` / `diagnostics.jellyfin.playback_upshifted`，确认升档期间音字幕选择保持及波动网络下不来回 ping-pong，且保持固定清晰度设置不被覆盖。
4. 既有音频现场实声、Navidrome 跨端双向写入/星标/逐图负对照、TV 休眠定时与双栏专辑焦点按既定交接继续；付费开发者计划（`$99/年`，含生产 CloudKit / Sandbox / CarPlay Entitlement）继续暂缓。
