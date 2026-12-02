# 当前进度

2026-12-02 **全端 Cinema Hero 海报详情页重构与 DS One UI/UX 对标精修上线全部 4 台真机（iOS `0b99cdc2…` / tvOS `28136299…`）**：
- **双端电影级全出血 Hero**：在 [MediaAmbientPalette.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaAmbientPalette.swift) 实现海报下半幅主色萃取并复用至 [AudioArtworkAppearance.swift](ios/Nastart/Nastart/Features/Launchpad/AudioArtworkAppearance.swift)；在 [MediaDetailPresentation.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift) 落地 `MediaCinemaDetailHero`、`MediaEditorialTitleBlock`、`MediaEditorialSpecStrip`、`MediaFrostedOverviewCard` 及电影胶囊/圆钮样式。iOS/iPadOS 接入全出血顶部海报+主色融底渐变、ClearLogo 居中与单一主播放胶囊（覆盖 [LaunchpadView.swift](ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[EmbyLibraryView.swift](ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)、[PlexLibraryView.swift](ios/Nastart/Nastart/Features/Launchpad/PlexLibraryView.swift)、[LibraryPosterWall.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift)）；tvOS（[TVViews.swift](tvos/NastartTV/Sources/TVViews.swift)、[TVEmbyView.swift](tvos/NastartTV/Sources/TVEmbyView.swift)、[TVPlexView.swift](tvos/NastartTV/Sources/TVPlexView.swift)）移除外层圆角框改用全屏剧照（`.ignoresSafeArea(.container, edges: [.top, .horizontal])`）+ 毛玻璃简介框，并修复 Hero 内横向焦点误滚与 80pt 坐标偏移。
- **DS One P0/P1 UI 精修与全测覆装**：将 [MineView.swift](ios/Nastart/Nastart/Features/Mine/MineView.swift) 收敛为紧凑两卡一屏排版，统一 [TasksView.swift](ios/Nastart/Nastart/Features/Tasks/TasksView.swift) `TaskRow` 徽章色语义，升级 `EmbyCatalogView` 至 16:9 封面宫格与「继续观看」货架；终版源码跑通 `NetworkMediaTests`（`371` 执行/`6` 跳过/`0` 失败）、`iPhone 17e` `NastartTests`（`366` 执行/`1` 跳过/`0` 失败）与 `tvOS 27.2` `NastartTVTests`（`84/84`）+ `NastartTVUITests` 离线 4 项（`4/4`）；已保数据覆装并拉起 `Appletv`（`20 -> 20`）、`常立文的iPad`（`29 -> 29`）、`iPhone 18 Pro Max`（`39 -> 39`，`REMEMBERED_HOST_PRESERVED: True`）与 `iPhone 13`（`38 -> 38`，PID `31359`），详单见 [Cinema Hero 与 DS One 精修交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-CINEMA-HERO-AND-DSONE-POLISH.md)。

2026-12-02 **Apple TV Spotlight 精选轮播按钮重塑与启动台首页一体化收口（`Apple TV 4K` 真机 `f719c15e…` 已更新）**：
- 在 [TVViews.swift](tvos/NastartTV/Sources/TVViews.swift) `TVJellyfinSpotlightCarousel` 移除右侧多余小竖海报与违和的「继续或查看详情 / 下一部（X/5）」按钮，改为统一 `56pt` 胶囊 `TVSpotlightPrimaryButtonStyle`（`继续观看` / `立即查看`）配 `56×56` 毛玻璃圆钮 `TVSpotlightCircleButtonStyle`；在 [TVNASViews.swift](tvos/NastartTV/Sources/TVNASViews.swift) `TVNASOverview` 将顶部摘要+遥测(`CPU/内存/硬盘`)+`管理显示/刷新` 收拢为单卡控制台，并将原孤立「存储与媒体」与多个带折叠开关的 `TVServiceGroup` 盒子融合为连续 3 列一体化快捷服务宫格，显著减少遥控器穿梭步骤。
- `tvOS 27.2` 临时模拟器跑通 `NastartTVTests` **84/84** 与 4 项离线 UI 回归（**0 失败**）；签名 `NastartTV.app`（`f719c15e…`）已保数据覆装 `Appletv`（`20 -> 20`，`diff_keys: []`）并拉起，详单见 [TV Spotlight 与启动台一体化交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-TV-SPOTLIGHT-AND-UNIFIED-LAUNCHPAD.md)。

2026-12-02 **详情页 Hero 电影级动态海报重构与上下滑动流畅度修复（全四台 iOS/iPadOS/tvOS 真机 `652f8019…` / `7d29bf5f…` 已同步更新）**：
- 修复 [MediaDetailPresentation.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift) `MediaMotionBackdrop` 在 `NavigationStack` push 转场中被吞掉、必须「播放再退出后才动」的缺陷，改用 `.task(id: motionEnabled)` 让出 `60ms` 后显式启动 `.repeatForever` 纯硬件 Ken Burns 镜头平移缩放；删除 3 层 `.plusLighter` 扫光光影条与左下角小海报 `posterFloat` 晃动，并移除 [EmbyLibraryView.swift](ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)、[TVEmbyView.swift](tvos/NastartTV/Sources/TVEmbyView.swift) 与 [LibraryPosterWall.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift) 动态层内离屏 `.blur(...)` 消除垂直滑动卡顿。
- 新增 `View.mediaDetailScrollContainer()`，在 [LaunchpadView.swift](ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[EmbyLibraryView.swift](ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)、[PlexLibraryView.swift](ios/Nastart/Nastart/Features/Launchpad/PlexLibraryView.swift) 与 [LibraryPosterWall.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift) 落地 Infuse / Apple TV+ 风格 **下拉顶部无缝弹性放大 + 上滑 `0.35x` 景深视差**，同时收紧 `LiveTrailerController`（`300ms`）与多剧照轮播节拍（iOS `4.5s` / [TVViews.swift](tvos/NastartTV/Sources/TVViews.swift) `5s`）。
- 回归与覆装：`NetworkMediaTests` 过滤子进程 HTTP 后 **370 通过 / 6 跳过 / 0 失败**、`iPhone 17e` `NastartTests`（`-skip-testing:PlaybackNextCoreTests`）**366 通过 / 1 跳过 / 0 失败**、`tvOS 27.2` 临时模拟器 `NastartTVTests` `84/84` + `NastartTVUITests` 离线 4 项 **0 失败**；已保数据覆装并拉起 `常立文的iPad`（`29 -> 29`）、`iPhone 18 Pro Max`（`39 -> 39`，`REMEMBERED_HOST_PRESERVED: True`）、`iPhone 13`（`38 -> 38`，PID `31294`）与 `Appletv`（`20 -> 20`），详见 [Hero 动态海报与视差交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-HERO-MOTION-AND-PARALLAX.md)。

2026-12-02 **全屏视频手势改为「双击暂停/播放 + 横滑快进退」并补全 DS One「音视频相册」主界面对标（全三台 iOS/iPadOS 真机 `07f075e0…` 已更新）**：
- 在 [VideoPlayerInteractionPolicy.swift](ios/Nastart/Nastart/Playback/Core/VideoPlayerInteractionPolicy.swift) 与 [LaunchpadView.swift](ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 将双击手势默认改为全屏域播放/暂停切换（配居中暂停/播放 HUD 反馈），横滑拖拽承担快进/快退并增加时间差 `+XXs/-XXs` 与方向反馈；[MiniPlayerTests.swift](ios/Nastart/NastartTests/MiniPlayerTests.swift) 补充回归断言，`iPhone 17e`（`-skip-testing:PlaybackNextCoreTests`）**365 通过 / 1 既有跳过 / 0 失败**。
- 在 [DS One 全量拆解与对标方案](docs/research/DSONE-FULL-UI-UX-TEARDOWN-2026-12.md) 第 3 章增补「视频 / 音频 / 相册」三大核心主界面对标分析及 P1/P2 升级路线；`Nastart.app`（`07f075e0…`）已保数据覆装并拉起 `iPad`（`29 -> 29`，PID `7763`）、`iPhone 18 Pro Max`（`39 -> 39`，`REMEMBERED_HOST_PRESERVED: True`，PID `50397`）与 `iPhone 13`（`38 -> 38`，USB 启动成功），详单见 [视频手势与主界面对标交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-VIDEO-DOUBLE-TAP-PLAYPAUSE.md)。

2026-12-02 **Apple TV「事项」页聚焦自动切换（关注 / 待办 / 历史）及全端同质按钮字体尺寸统一已更新至 `Apple TV 4K`（`tvOS 226e1644…`，PID `6728`）**：
- 在 [TVViews.swift](tvos/NastartTV/Sources/TVViews.swift) 新增 `TVFocusSegmentedBar`、`TVHeaderActionButton`（`TVType.body.weight(.medium)` / `56pt` 胶囊）与 `TVFormActionButton`；修正 [TVNASViews.swift](tvos/NastartTV/Sources/TVNASViews.swift) `TVTasksView` 须按「确定」才能切换「关注 / 待办 / 历史」及「立即检测 / 添加事项」字体过小问题，并同步统一 `TVTaskEditor`/`TVTaskDetail`/启动台/设备/文件/证书/Agent 及 `TVEmbyView`/`TVAudioStationView`/`TVPlexView` 同质按钮字阶与胶囊规格。
- 临时 `tvOS 27.2` 模拟器跑通 `NastartTVTests` + 新增 [TVLaunchTests.swift](tvos/NastartTV/UITests/TVLaunchTests.swift) `testOfflineTasksFocusSwitchingAndHeaderButtons` 等 **87 项全部通过（0 失败 / 0 跳过）**；真机签名校验及嵌入库检查通过，已在在线 `Apple TV 4K` 保数据覆装（`PRE_KEYS: 20 -> POST_KEYS: 20`, `diff_keys: []`）并拉起至 PID `6728`，详单见 [TV 事项聚焦与按钮统一交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-TV-TASKS-FOCUS-AND-BUTTON-UNIFICATION.md)。

2026-12-02 **竞品 DS One（v2.4.7）iPhone 13 全量只读 UI/UX 实测拆解与 Nastart 对标优化方案已落盘（`63` 页真机截图+控件树完成采集与分析，WDA 已清理退出）**：
- 通过 USB WDA 只读遍历 iPhone 13 上 DS One 五大主 Tab（首页/视频/音频/相册/我的）及嵌套闭环工作区（`Container` 5-Tab、`资源监控` 2-Tab、搜索/电影剧集详情/选集工具栏、自定义播放器按钮与外观/模块设置），原始脱敏证据存本机私有证据目录 `DebugEvidence/20261202-dsone-teardown/`。
- 完整拆解与对标路线图已写入 [DS One 全量拆解与对标方案](docs/research/DSONE-FULL-UI-UX-TEARDOWN-2026-12.md)，直指 Nastart 五大痛点的可执行 P0–P2 改造清单（详情页单主胶囊+氛围背景延伸、高密度「我的」、去嵌套「事项」、统一 Claude 令牌及容器/剧集工具增强），待按确认优先级进入代码优化与真机验证。

2026-12-02 **详情页 2.5D 双色氛围运镜 + Wi-Fi 无预告 12 秒正片高光循环预览已在全部 4 台设备上线（`iOS 36bf25a2…` / `tvOS 60dc5ce2…`）**：
- **分层动态背景落地**：[MediaDetailPresentation.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift) 升级 `MediaMotionBackdrop`（`1.02->1.13` 景深平移、暖橙+影院蓝双色氛围呼吸与前景海报 2.5D 视差），并新增 `MediaLiveNetworkPolicy`（`NWPathMonitor` 严守非蜂窝 Wi-Fi/有线约束）与 `LiveTrailerController` `12s` 有界循环（`0.5s` 监测无缝回跳，不拖放全片）。
- **四端 Jellyfin / Emby 接入与验证**：在 [TVJellyfinClient.swift](tvos/NastartTV/Sources/TVJellyfinClient.swift)、[TVViews.swift](tvos/NastartTV/Sources/TVViews.swift)、[LaunchpadView.swift](ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[EmbyClient.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/EmbyClient.swift)、[EmbyLibraryView.swift](ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)、[TVEmbyView.swift](tvos/NastartTV/Sources/TVEmbyView.swift) 接入无预告自动 `StartTimeTicks`（~18% 处 `720p/4Mbps`）12 秒实况片花，并在外观设置开放开关；全套单测（`407`/`84`/`2`/`366`）与 4 台真机保数据更新截图全部通过，详情见 [2.5D与Wi-Fi片花交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-25D-MOTION-AND-WIFI-CLIP-PREVIEW.md)。

2026-12-02 **实况动态海报、`LocalTrailers` 静音预告轮播与 Apple TV 首页精选栏已全四端同步上线（`iPhone 18` `6ce9795a…` / `iPhone 13` `6ce9795a…` / `iPad` `6ce9795a…` / `Apple TV` `9109d382…`）**：
- **跨端实况播放层与设置开关**：[MediaDetailPresentation.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift) 新增 `MediaLiveTrailerOverlay`（静音 `AVQueuePlayer` + `AVPlayerLooper`，iPhone/iPad 支持点击切换静音，正片拉起与离屏自动停止）并绑定 `appearance.livePosterPreview`；在 [MineView.swift](ios/Nastart/Nastart/Features/Mine/MineView.swift) 与 [TVNASViews.swift](tvos/NastartTV/Sources/TVNASViews.swift) 外观设置提供开关。
- **双端预告与精选轮播落地**：tvOS [TVViews.swift](tvos/NastartTV/Sources/TVViews.swift) 与 [TVJellyfinClient.swift](tvos/NastartTV/Sources/TVJellyfinClient.swift) 新增 `TVJellyfinSpotlightCarousel`（首页前 5 部精选实况大卡轮播 + 多剧照 + 预告）与详介页 `localTrailerStreamURL`；iOS/iPadOS [LaunchpadView.swift](ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 扩展多剧照 `backdropImageTags` 8 秒轮播、详介页 `localTrailerStreamURL`，[EmbyLibraryView.swift](ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift) 接入动态模糊海报背景。详见 [实况预告交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-LIVE-TRAILER-AND-SPOTLIGHT.md)。

2026-12-02 **Apple TV 启动台顶部收口、影片简介全宽垂直居中及 iOS/tvOS 双端「动态海报展示」已上机（`iPhone 18` `68eebef2…` / `iPad` `68eebef2…` / `Apple TV` `781d6f15…`）**：
- **tvOS 启动台与详介页重排**：[TVNASViews.swift](tvos/NastartTV/Sources/TVNASViews.swift) 去除重复 `启动台` 标题与右侧三行状态文字，合并为单一 DSM 主机栏（含在线+运行时长胶囊与 `刷新` 胶囊）；[MediaDetailPresentation.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift)、[TVViews.swift](tvos/NastartTV/Sources/TVViews.swift)、[TVEmbyView.swift](tvos/NastartTV/Sources/TVEmbyView.swift) 与 [TVPlexView.swift](tvos/NastartTV/Sources/TVPlexView.swift) 去掉 `maxWidth: 840` 限制让简介延展全宽，并将 `MediaDetailHero` 改为卡片内垂直居中。
- **双端动态海报动效**：在 `NetworkMedia` 新增 `MediaMotionBackdrop`（纯 SwiftUI GPU Ken Burns 推拉平移 + 柔和流光高光，遵循减弱动态效果），同步落地 iPhone/iPad 与 Apple TV 所有 `MediaDetailHero`、iOS [LaunchpadView.swift](ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) `JellyfinHeroSlide`、tvOS `TVLibraryArtwork` 与 `TVBackdrop` 多背景轮播交叉淡入，并在 [MediaPosterCard.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaPosterCard.swift) 增加高光边框与 tvOS 焦点光泽扫光；详见 [动态海报与TV精修交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-TV-HEADER-HERO-AND-MOTION-POSTER.md)。

2026-12-02 **UI 规范统一、Apple TV 精修与三端 `#if DEBUG` Plus 主题一键解锁已上机（`iPhone 18 Pro Max` / `iPad (A16)` / `Apple TV 4K` 保数据更新并截图验证，`iPhone 13` 仍未配对）**：
- **iOS / iPadOS Claude 规范统一与三页重排**：[AppTheme.swift](ios/Nastart/Nastart/Core/Design/AppTheme.swift)、[ServiceCardView.swift](ios/Nastart/Nastart/Features/Launchpad/ServiceCardView.swift)、[LaunchpadSharedViews.swift](ios/Nastart/Nastart/Features/Launchpad/LaunchpadSharedViews.swift) 与 [DevicesView.swift](ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 统一卡片圆角 `20`/图标徽章 `10`/`NastartIconBadge`、语义色与 `.nastartCompactListSpacing()`；重排图 1 [TasksView.swift](ios/Nastart/Nastart/Features/Tasks/TasksView.swift)、紧凑化图 2 [MineView.swift](ios/Nastart/Nastart/Features/Mine/MineView.swift)、修正图 3 [LaunchpadConnectionViews.swift](ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift) Agent 指引标题与双行挤压按钮。
- **Apple TV 焦距 / 排版 / 详情页 / Agent 增强**：[MediaDetailPresentation.swift](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift) 与 [TVViews.swift](tvos/NastartTV/Sources/TVViews.swift) 为图 4 详情页增加 L 形双向深色可读遮罩、收敛 `TVType.*` 字号并统一 `Capsule()` 胶囊按钮（`TVHeroSecondaryButtonStyle`）；[TVNASViews.swift](tvos/NastartTV/Sources/TVNASViews.swift)、[TVNavidromeView.swift](tvos/NastartTV/Sources/TVNavidromeView.swift)、[TVAudioStationView.swift](tvos/NastartTV/Sources/TVAudioStationView.swift) 为横条补充 `.focusSection()` 并以 `_nastart-agent._tcp` 发现、主机遥测和扫码配对扩展 `TVAgentStatusView`。
- **会员主题一键试看与三机验证**：`#if DEBUG` 下在 `MineView`、`AppearanceSettingsView`、主题预览页、`TVSettingsView` 与 `TVAppearanceSettings` 提供 1 键开启调试 Plus 体验 **清流 / 流光 / 栈列**；最终改动后跑通 `NetworkMedia` (`407` pass / `6` skip)、`NastartTVTests` (`83` pass)、`NastartTVUITests` (`2` pass) 与 `NastartTests` (`366` pass / `1` skip / `-skip-testing:PlaybackNextCoreTests`)；三台在线真机保数据更新（`iPhone 18` 保持 `REMEMBERED_HOST_PRESERVED: True`），详情见 [UI 精修交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-UI-OVERHAUL-AND-TV-CRAFT.md)。

2026-12-02 **T15 离线 Release 校验与配置收敛（`C-P1-06` / tvOS Release CloudKit + Privacy Manifest 对齐 + 全量单测回归）全部通过（付费账号与在途设备保持外部阻塞）**：
- **配置修复**：修正 `TVCloudSyncStore.forCurrentInstallation()` 在 `#if NASTART_TV_ICLOUD` 下使用 `CKContainer.default()` 导致的容器偏差，统一使用 `containerIdentifier = "iCloud.com.changliwen.nastart"`；补齐 `tvos/NastartTV/NastartTV.entitlements`（Release + `NASTART_TV_ICLOUD`）、`NastartTV.Debug.entitlements`（Debug 空字典保留个人团队签名兼容）、`PrivacyInfo.xcprivacy` 及双语/Bonjour `Info.plist`，并收敛 `AppTheme.swift` 中 tvOS iCloud 说明文案条件；`TVClientTests` 新增容器 ID 断言。
- **离线验证与全量单测**：10 份 plist/entitlements/pbxproj 全部 `plutil -lint` `OK`；无签名 Release Archive 双端编通（`IOS_ARCHIVE_OK` + `TVOS_ARCHIVE_OK` 均包含 `PrivacyInfo.xcprivacy` 且 `IOS_DEBUG_STRIPPED_OK` / `TV_DEBUG_STRIPPED_OK` 确认 Debug 调试覆写被剔除）；**`NastartTests` 全量（含 505 项 `PlaybackNextCoreTests`）871 项执行/2 项既有跳过/0 失败**、**`NastartTVTests` 83/83 0 失败**（`NO_TEMP_SIM`）。详见 [T15 离线 Release 报告](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-T15-OFFLINE-RELEASE-READINESS.md)。
- **外部阻塞**：`$99/年` 付费计划就位后可执行签名 Release IPA / 生产 CloudKit / Sandbox 购买；`iPhone 13`（当前未配对）与 `iPhone 18 Pro Max`（外出）保持待衔接状态。

2026-12-02 **Phase 2 Wave 3B（`T13` + `T14`：三主题表面/对比度/确认框优化与文案/1871 键中英本地化全对齐）完成离线全测与在位双机保留覆装（`iPhone 13` 未配对、`iPhone 18` 外出未动）**：
- `T13`：修复 `JellyfinLoginView`/`DSMConnectionRestoreView`/`NASConnectionWelcomeView`/`EmbyDetailView`/`PlexDetailView`/`NetworkLibraryPlaybackView` 暗色对比度，使 `ServiceListRow` 响应 `.nastartCard` 三主题表面，取消 `ReminderWatchRow` 双层卡片嵌套，将 `AudioStationTab` 5 项切换改为防截断胶囊栏，补齐 `DockerContainersView` 空态及「删除事项 / 重置服务可见性 / 恢复默认端点」`confirmationDialog`。
- `T14`：更新 `NastartPlayerIntegrations` 至 6 款原生媒体库并清除「原生媒体库尚未接入」误导文案，tvOS `hasNativeLibrary` 补齐 `.emby`，`Localizable.strings` 补译 85+ 界面词条并回填此前缺失的 410 条键至 **`en` / `zh-Hans` 1871 == 1871 零缺口**；新增 `testWave3BIntegrationsAndLocalizationParity`。
- 测试与部署：`NetworkMediaTests` `407` 项（跳过 6 项既有网络测试，`0` 失败）、`NastartTests`（跳过 `PlaybackNextCoreTests`，`366` 项/跳过 `1`/`0` 失败）及 `NastartTVTests` `83/83` 全通过；签名 `Nastart.app`（`e1d28936…`）保留覆装 **iPad A16**（`29/29`，`1640x2360` 截屏通过）、签名 `NastartTV.app`（`8415bc92…`）保留覆装 **Apple TV 4K**（`19/19`，`3840x2160` 截屏通过）；`iPhone 13` 当前仅见 ECID 未配对、`iPhone 18` 外出未动。详见 [Wave 3B 交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-W3B-UI-LOCALIZATION.md)。Phase 2 收口，后续按设备与付费账号条件推进 `iPhone 13` 补装联调与 Phase 3（`T15`）。

2026-12-02 **Phase 2 Wave 3A（`T12`：`A-P1-09` Apple TV tvOS 播放对齐与 Plus 主题门禁）完成 8 文件改动、`NastartTVTests` 全通过及 `Apple TV 4K` 保留数据覆装核验（`iPhone 18` 外出未动）**：
- 完成音频元数据/LRC/封面自签名 TLS 锚定与 TOFU 校验、`.plex` `"stopped"` / `"Playing/Stopped"` 状态上报与轨道/断点传递、`AVPlayer` 非 KS 路线音轨字幕恢复、`TVEmbyDetailView` 本地断点同步、按播放器能力显隐 HDR/字幕面板，以及 tvOS Plus 主题门禁收口（`TVPlusEntitlement` 未开通回落 `cleanGrid`）。
- 临时 `tvOS 27.2` 模拟器跑通 `NastartTVTests` **83/83 通过（0 失败）**；签名构建 `NastartTV.app/NastartTV`（SHA-256 `71cf42a0ed84f6c354d300a929b0e7dafe7c9b32edbd7df13a756f843aa82494`）保留数据覆装 `Apple TV 4K`（`00008110-000235903E99801E`），19 项偏好零差异（`diff_keys: []`），4K 启动截图确认 NAS 在线态与主界面完整保留；详见 [Wave 3A 交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-W3A-TVOS-PARITY.md)。下一阶段为 Wave 3B（`T13` UI 细节微调 + `T14` 本地化与清理）。

2026-12-02 **Phase 2 Wave 2B（`T11`：`A-P1-07` + `A-P1-08` iOS/iPadOS 音视频播放器核心与交互收口）完成模拟器测试、`iPad A16` / `iPhone 13` 保留覆装及 WDA 核验（`Apple TV` 未动、`iPhone 18` 外出未动）**：
- 核心改动（10 处文件）：`AVPlayer` 暂停调速写入 `defaultRate` 与动态 `AVTextStyleRule` 样式绑定、KS/AV 片尾按播放自动从头重播、`pipDidClose` 消化 `deferredEnd` 避免误杀文件夹队列、独立视频与睡眠定时器按 `PlayerNowPlaying` 所有权精准管理、字幕选轨保持面板打开、VLC `currentVideoSubTitleDelay` 延时与设置面板「从头播放」入口、`ServiceWebUIView`/`DirectMediaPlayerSetupView` 统一接入 `greenfieldPlaybackCover`、`DevicesView` 从头播放图标统一、`FolderPlaybackSession` 保留跨曲音频倍速、`NowPlayingListView` 编辑边界补全以及 `PlaybackAirPlayRouteButton`（`AVRoutePickerView`）接入音视频顶栏；`MiniPlayerTests` 新增 3 项回归单测。详细流水见 [Wave 2B 月度交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-W2B-PLAYBACK-ENGINE-PARITY.md)。
- 最新验证与真机覆装：`iPhone 17e` 模拟器定向 `56/56` 通过（含 `MiniPlayerTests` 16/16、`VideoPlayerGestureAndPictureTests` 6/6）、`PlaybackNextCoreTests` `505` 项（1 既跳过，0 失败）通过；签名包 `Nastart.app`（`00b44ffe…`）保留覆装 **iPad A16**（PID `7487`，`29/29`）与 **iPhone 13**（PID `30711`，`38/38`）并截屏确认，并在 **iPhone 13** 完成 WDA 音频 AirPlay 与倍速/睡眠定时菜单验真；`Apple TV 4K` 无改动沿用 `09f076ad…`。下一步推进 **Wave 3（`T12` Apple TV 播放对等、`T13` UI 尾项、`T14` 文案/多语言/清理）**。

2026-12-02 **Phase 2 Wave 2A（`T09` + `T10` / `A-P1-06`：Jellyfin 音乐专辑展开、Emby 搜索、Plex 续播时间戳/子节点分页、Navidrome 与 Audio Station 分页检索）完成离线/模拟器测试及家内三机同步覆装（`iPhone 18` 随用户外出未动）**：
- 核心改动（12 处文件）：`PlexClient` 解析 `viewCount`/`lastViewedAt`/`updatedAt` 与 `PlexResumePosition` 时间戳判定、`PlexChildrenView` 分页；`EmbyClient`/`EmbyLibraryStore`/`EmbyLibraryView` 接入全局视频 `SearchTerm` 搜索；`Navidrome`（100/页）与 `AudioStation`（200/页全页签分页、文件夹/歌单过滤、`AudioStationTrackCollectionView` 搜索）补全；`LaunchpadView` 拆分 `JellyfinEntryKind.musicAlbum` 并接入 `JellyfinMusicAlbumView` 专辑曲目加载。详细流水见 [Wave 2A 月度交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-W2A-MEDIA-LIBRARIES.md)。
- 最新验证与三机覆装：`NetworkMediaTests` `20/20` 通过、`iPhone 17e` 模拟器 `NastartTests` `30/30` 通过；签名包 SHA-256 为 `Nastart.app` `30386a29…`、`NastartTV.app` `09f076ad…`；家内三机（`iPad A16` `29/29`、`Apple TV 4K` `19/19`、`iPhone 13` `38/38`）保留数据覆装重启成功，并在 `iPhone 13` 完成 WDA `AudioStationTrackCollectionView` 搜索实测。

2026-12-02 **Phase 2 Wave 1（Batch S1/S2：`T07` 同步调度与 Plus 门控、`T08` SFTP 并发首读/符号链接防护/即时取消、`A-P0-04` 默认传输收紧）完成代码修复、离线/模拟器测试及家内三机同步覆装（`iPhone 18` 随用户外出未动）**：为 `CloudSyncStore` 接入 `bind` 绑定、数据/偏好真变更自动防抖触发 `scheduleSync`、`needsFollowUpSync` 防同步期间写丢失及 `isSyncEntitled()` / `pauseForEntitlementExpiration()` Plus 到期拦截（`NonPlaybackPolicyTests` 新增 2 项单测）；重构 `SFTPV3Session` 串行 RPC、`SFTPPathResolver` 逐层符号链接拦截、`SFTPMediaResource.StreamWorker` FIFO 串行调度（消除并发首读重复建连与句柄泄漏，并在错误/取消时立即 `teardown` 关闭句柄与流）及 `SFTPNIOChannelStream.readChunk()` `withTaskCancellationHandler` 即时中断（`SFTPClientTests` 新增并发首读、中间符号链接与拒绝访问回归）；收紧 `PlexStore.connectDirect`（公网裸域名默认 `https://` 且播放不再写死自签 `true`）与 `AudioStation` 缺省自签配置。`NetworkMediaTests` 实跑 96/96 通过（0 失败；6 项 SMB 测试因缺 `NASTART_SMB_FIXTURE_PYTHON` 跳过）、`iPhone 17e` 模拟器 48/48 通过；`Nastart.app`（`ed78a716…`）与 `NastartTV.app`（`1ff37494…`）已保留偏好覆装 **iPad A16**（PID `7357`，29/29 键全等）、**Apple TV 4K**（PID `6449`，19/19 键全等）与 **iPhone 13**（PID `30432`，38/38 键全等）并实屏确认正常拉起；下一步推进 **Wave 2（`T09`/`T10`/`T11`）** 及 Phase 1 剩余真机验项。 [S1/S2 交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-S1-S2-CLOUDSYNC-SFTP-AND-SECURITY.md)

2026-12-02 **Phase 1（`B-01` / `A-P1-08` 复验）与 Phase 2 前序安全/同步/崩溃缺陷第一批已落地验证，并部署至家内全部三台真机（`iPhone 18` 随用户外出未动）**：在 `iPhone 13` / `iPad A16` 复现确认 Audio Station 专辑播放、断点确认与双栏舞台正常同时抓取并修复 `B-01`（`AudioPlayerMoreMenu` 嵌套 `Menu` iOS 16 点击不展开 → 改为同级内联 `Section`）与 `A-P1-08`（`audio.player.more_menu` 标签修正为 `"更多播放控制"`）；同步合入 `T07` 核心部分（`NastartApp` 先 `syncNow` 再 `runTaskAutoDetection` 并统一校验 `entitlementStore.canUse(.iCloudSync)`、`CloudSyncStore` 全域成功后才更新 `lastSuccessfulSyncAt`）、`A-P0-02`（iOS/tvOS `Navidrome` 恢复队列越界守卫）、`A-P0-04`（`AudioStationStore` 会话复用与释放、`AudioStationClient` POST 表单登录、Jellyfin 登出清 `fallbackEndpoints`）、`A-P1-06`（解除 `EmbyLibraryStore.disconnect()` `isLoading` 锁）、`A-P1-09`（`TVAudioPlayerView` 队列结束自动退场）与 `A-P3-01`（`MediaServiceViews` 动态产品名标题）。最终改码后 `NetworkMediaTests` 11/11、`iPhone 17e` 模拟器 46/46 及 iOS/tvOS 签名包构建全过；`Nastart.app`（`e4ebda50…`）与 `NastartTV.app`（`8a2d5c9f…`）已保留偏好覆装 **iPad A16**（PID `7340`，29/29 键全等）、**Apple TV 4K**（PID `6423`，19/19 键全等）与 **iPhone 13**（PID `30383`，38/38 键全等），并在 **iPhone 13** WDA 实测验证 `audio.player.more_menu == "更多播放控制"` 及「睡眠定时」内联展开点选「播完当前后停止」出「播完停止」胶囊后关闭退回。 [本批交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-PHASE1-V1-AND-FIXES.md)

2026-12-02 **Phase 0（Batch U0）Debug Plus 调试解锁与「流光 / 栈列」三主题实机闭环完成，已部署至家内全部三台真机（iPad A16 / iPhone 13 / Apple TV 4K；iPhone 18 随用户外出）**：在 `#if DEBUG` 下为 iOS `EntitlementStore`（`isDebugPlusOverrideEnabled`）与 tvOS `TVPlusView` 接入持久化「调试模式 · 模拟 Plus 会员」开关（Release 编译零残留），修复 `PlusView` 忽略 `hasPlus` 的状态错位、`.commandCenter` 指标轨在深色模式下白字白底不可读缺陷，并统一 `.commandCenter` / `.glassDeck` 圆角与重绘 `LaunchpadThemePreviewArtwork`。`iPhone 17e` 定向 30/30 通过（含新增 `testDebugPlusOverrideTogglesHasPlusInIsolatedDefaultsOnly`），iOS / tvOS Release 编译校验双过；基于新版构建签名 `Nastart.app`（`76d7dd9d…`）与 `NastartTV.app`（`8935bfdc…`）已保留偏好覆装 **iPad A16**（PID `7283`，28/28 偏好不变）、**Apple TV 4K**（PID `6383`，18/18 偏好不变）与 **iPhone 13**（PID `30334`，35/35 偏好不变），并在 iPhone 13 通过 WDA 实拍验通 Debug Plus 开关与 **栈列/流光 × 浅色/深色** 实屏显示；下一步按 [全盘优化工作计划](docs/project/MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md) 推进 **Phase 1（吸收 UI 微调 + 在位三机功能复验闭环）**。 [UI 与 U0 交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-CLAUDE-UI-AND-AGENT-OVERHAUL.md)

2026-12-02 **路线 A 第一轮：Claude 规范 UI 重塑（全端）+ Agent 四步引导已完成开发验证，并已实签保留数据部署至全部四台真机（本地回退点 `checkpoint/pre-claude-ui-2026-12-02` / `c71da95`）**：落地 `AppTheme` 暖米白 `#F9F9F7`/`#121214` 深黑单色板、`#CC7D5F`↔`#D97953` 橘调、黑白反色胶囊（`35.7pt`/`44pt`）、`24pt` 卡片、`40pt` 分组头、`51.5pt` 行规与共享 3 行骨架屏/统一空态/浮动 `···` 浮卡/半高 Sheet（保留清流/流光/栈列三主题）；重写 `AgentSetupGuideView` 四步×三选一卡片×`show-config` 来源卡片×6 格 OTP；收敛启动台为主卡+核心媒体组、「我的」三分组+应用内许可页、iPad 侧栏保活、`SharedBuiltInPlayerView` 右端收拢控制条，并重塑 Apple TV 顶栏同高满 pill 胶囊、`220pt` 分类大卡与 `6pt` 加粗进度条。基于 `6e2e50f1` 签名打包 `Nastart.app`（`a08b47c8…`）与 `NastartTV.app`（`e51febf5…`）并已全部保留偏好覆装与正常拉起实屏核验：**iPad A16**（`iPadOS 26.6`，PID `7261`，`28` Nastart 键全等）、**iPhone 13**（`iOS 16.3.1`，PID `30288`，`35/35` 偏好零变化且 `媒体 3` 首项可见 Jellyfin）、**iPhone 18 Pro Max**（`iOS 27.0`，PID `47199`，`37` 键全等且 `connect.remembered.host` 原域名+端口不变）及 **Apple TV 4K**（`tvOS 27.2`，PID `6369`，`18/18` 偏好全等）；待用户四端目视交互定版（可随时一秒回退），随后接续路线 A 的 **T07–T12、T14**。 [UI 重塑交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-02-CLAUDE-UI-AND-AGENT-OVERHAUL.md)

2026-12-02 **音频复播缺陷返工（iPhone 18 `5f5b679a` 会话释放后点曲目/播放全部无响应）已完成根因修复与双端模拟器验证**：定位到首播留存 `5s` 断点并经视频 `stopAudio()` 释放会话后，再次进入 `AudioStationTrackCollectionView` 点击「播放全部」或曲目行均错误走回被遮挡父视图 `AudioStationLibraryView.handleSongTap`，导致 `.confirmationDialog` 在不可见父层静默失效；同步核查出 [NavidromeLibraryView](ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift) 存在同类问题及 [GreenfieldVideoPlayerView](ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) `Coordinator` 在 `isChangingAudioPresentation` 期间丢失 `close()`/`afterClose` 与弹窗收起过渡期抢跑 `present` 的竞态。已改为子页面直出断点确认、`「播放全部」`直接从头起播并补齐 `Coordinator` `closePending` / 过渡等待与失败自愈；`MiniPlayerTests` 新增 2 例复现回归并跑通 `iPhone 17e` 24/24 与 `iPad (A16)` 19/19（0 失败），源码交付转 Muse 重签在 iPhone 18 复验复播、断点续播与睡眠定时。 [P0-P3 优化交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-01-UI-BASELINE-P0-P3-FIXES.md)

2026-12-02 **P2 #6 返工（iPhone 13 `caa3a787` 启动台 Jellyfin 仍在「其他」区）已完成根因确认与可发现性修复**：对照 `caa3a787` 双机实证（iPad `10+33=43` 含 Jellyfin 在媒体，13 `9+34=43` 且 Jellyfin 为绿点 `在线 · 已识别 Web UI`）确认 13 唯一差异为 `nastart.launchpadServiceVisibility.v1` 历史保存了 `serviceVisibilityOverrides["container|jellyfin|..."] == false`，同时旧版管理列表与抽屉按纯字母排序将其埋于第 13 行以后并误标「未识别网页」。已在 [NASModels.swift](ios/Nastart/Nastart/Core/Models/NASModels.swift)、[LaunchpadServiceDetailViews.swift](ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift) 与 [LaunchpadLayoutViews.swift](ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift) 新增共享 `sortedHiddenServices`、在「管理启动页服务」顶部新增「已手动隐藏」置顶分区并补齐「已手动隐藏」标注与抽屉计数提示（保留用户隐藏与 CloudKit 同步契约）。`iPhone 17e` 模拟器 22/22（`CloudSyncRecordSplitTests`、`ServiceVisibilityIdentityTests`、`MiniPlayerTests`、`NonPlaybackPolicyTests` 含新单测）通过；交回 Muse 重签后开启「已手动隐藏」中的 Jellyfin（或点击「置顶显示」/「恢复推荐显示」）并下拉刷新复验「媒体」3 项。 [P0-P3 优化交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-01-UI-BASELINE-P0-P3-FIXES.md)

2026-12-01 **基于 UI 基线（`528e4eef`）的 P0–P3 十项优化已完成源码修改与双端模拟器回归**：通过只读导出 iPhone 13 崩溃日志（`Nastart-2026-12-01-201648.ips`）定位 Audio Station 播放闪退为 `AudioStationLibraryView`（及同类 `NavidromeLibraryView`）使用 `@EnvironmentObject AppPlaybackHost` 而 `AppTabRootView` 仅注入自定义环境键所致，已统一改为 `@Environment(\.appPlaybackHost)` 并双注 `.environmentObject` 恢复播放与迷你条；同步完成「我的」第 7 行 `NastartSettingsItemLabel` 统一样式、事项页「Agent 配对/存储空间」与 Debug 15 秒文案防断行、电影详情优先清洗片名、`NastartReadableWidth` iPad 宽屏自适应、Launchpad 域登录下 Jellyfin 兜底显示、「添加 NAS」快速导入/实时预览/折叠高级选项重组、Audio Station 专辑过滤 `year == 0` 及 Jellyfin 搜索键盘避让。`NetworkMediaTests` 402 项（6 跳过，0 失败）、`iPhone 17e` 模拟器 16/16 与 `iPad (A16)` 模拟器 32/32 均通过；源码交付用户转 Muse 签名重编并在 13 / iPad（深浅色）实机验收。 [P0-P3 优化交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-01-UI-BASELINE-P0-P3-FIXES.md)

2026-12-01 **T06 iPad 验收核心项通过、`d92ac07a` iPhone 13 独有三项失败已完成根因定位与返工修复**：Muse 在 `d92ac07a`/`529fffb2` 上验得 iPad A16（iPadOS 26.6）T06 三项均过，但同包 iPhone 13（iOS 16.3.1）实跑仍呈现 T05 旧码行为（缺 `Debug ·`、缺下次提醒时间、缺 `访问位置`），核查确认系 `ENABLE_DEBUG_DYLIB = YES` 下 `ios-deploy` 覆盖未替换 `Nastart.debug.dylib`；另发现日历 iPad `.popover` 压窄裁切「周日」列、同日目标「延后 1 天」被 `23:59:59` 钳制。Gemini 已将 `ENABLE_DEBUG_DYLIB = NO` 合入工程改回单主二进制、`Text(verbatim:)` 固化 Debug 标签、`ReminderCalendarPopoverPicker` 关闭装饰并实现 `sizeThatFits`（`>= 356pt`）消除周日裁切、`snoozeTask` 同日目标延后推进至明天同时间且预期取消静音，并串行化 `ReminderNotificationScheduler.reconcile` 前导调度。`TaskAutomationTests` 8/8、iOS 模拟器 228 项（1 既跳过，0 失败，含 `TaskNotificationTests` 11/11）全过；待 Muse 重签复验 13（三失败 + 周日点选）与 iPad（延后语义与周日宽度），代码下一步推进 T07。 [T06 返工交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-01-AUDIT-T06-REWORK-FIXES.md) · [T06 13 验收](docs/archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T06-IPHONE13.md) · [T06 iPad 验收](docs/archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T06-IPAD.md)

2026-12-01 **T05 双机真机验收通过（`e5b520b5`），且 T06（自动检测与通知调度，A-P1-03 / A-P1-05 事项部分及 T05 「访问位置」标题小修）已完成代码实现与离线/模拟器验证**：Muse 在 iPhone 13 与 iPad A16 完成 `e5b520b5` 安装与 T05 验收（4 切网/119 与 3e 无超2.5万目录记未测，添加 NAS 页「访问位置」文字缺失）。Gemini 已完成 T06：修复 `reload(from:)` `.unknown` 抢跑检测、`runLiveAutoDetection` 先刷 DSM 且断连跳过、LAN 下 `primaryDomain` 盲区与 `certificateUntrusted` 真实触发、同因故障合并、原周期 Snooze 保留、`< 48h` 证书提醒、`TaskDetailView` 实时静音与时间显示、`ReminderNotificationScheduler` 权限竞态及取消防迟到，并补齐「访问位置」文案。`TaskAutomationTests` 8/8 与 iOS 模拟器 `TaskNotificationTests` 等 227 项（1 既跳过，0 失败）通过；待 Muse 重签真机验 T06（B-03/B-05），代码下一步推进 T07。 [T06 交接](docs/archive/handoffs/2026-12/GEMINI-2026-12-01-AUDIT-T06-AUTO-NOTIFICATIONS.md) · [T05 13 验收](docs/archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T05-IPHONE13.md) · [T05 iPad 验收](docs/archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T05-ENDPOINT-BROWSER-IPAD.md)

2026-12-01 **T04 返工双端真机已通过（`2550c2e2`）且 T05 已完成实现并合入主工作区**：Muse 在 iPhone 13 / iPad A16 确认 `nastart-agent-spk-agent-1` 既存告警清理与无新误报通过；Gemini 已完成 **T05（DSM 端点隔离迁移、覆盖端点探活、Tailscale/单标签 `accessLocation`、Wi-Fi→蜂窝清 `lanAddress`、`119` 恢复、手动/前台互斥、目录截断/空态/搜索与设备诊断真值、Agent 状态 15m 定时切换）**，模拟器 33/33 通过。待 Muse 重签新包并在 iPhone 13／iPad（及授权窗下的 iPhone 18）验收 T05；代码侧下一步推进 T06。 [T05 交接与实测](docs/archive/handoffs/2026-12/GEMINI-2026-12-01-AUDIT-T05-ENDPOINT-BROWSER.md) · [T04 返工 13 验收](docs/archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T04-REWORK-IPHONE13.md)

2026-12-01 Muse 用签名 Debug 包 `3176c582` 在 iPhone 13、iPad A16 保留数据覆盖。T01 取消、下滑、失败后的回填通过，T02 重开读取通过。隔离 iOS 宿主补验 6/6，涵盖 T01 关闭记忆的 Keychain 提交及 T02 首次保存、替换、删除。B-01 当轮无音频窗口。 [双机回传与隔离证据](docs/archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-AUDIT-T01-T02-DEVICE-ACCEPTANCE.md)

2026-12-01 Muse 用 iPhone 13 包 `0761620a` 验过 B-02 双页签、读数、复位和切轨／重进／跨片保存。实际延时方向待录屏量化，SRT／ASS、PiP、竖屏和其余设备待测。B-03 日历收起与 60 秒提醒窗口流转通过，横幅和点击仍待确认。附带问题已归 T04／T06／T11／T14。 [Muse 验收](docs/archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-B02-B03-IPHONE13-ACCEPTANCE.md) · [修复任务书](docs/project/GLOBAL-AUDIT-REPAIR-PLAN-2026-12-01.md)

2026-12-01 `iPhone 13`（包 `335e34cc`）实测通过 `PX-08`（`《功夫》` PGS 四档缩放实时生效）与横屏 `PX-09`（上移/下移 3 次无裁切），并针对 `PX-10` 暴露的面板可视问题将 `.subtitles` 面板拆分为顶栏双页签「`轨道` | `样式与微调`」（[LaunchpadView](ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)）：收紧行高使字号、垂直位置读数与延时数值读数在横屏 `276pt` 内免滚动直出，防止误触「关闭字幕」；同时核查确认 `iPhone 13` `playback.subtitle.delays.v1` 无残留延时。Xcode 26.6 定向 47/47 通过；当轮签名包 `Nastart.app`（`0761620a…` / `ef820310…`）已保留数据覆装全部三台真机：`iPad A16`（27/27，已拉起）、`iPhone 18 Pro Max`（35/35，`connect.remembered.host` 不变，已拉起）与 `iPhone 13`（USB，34/34），待 Muse 补验 `PX-10`、文本字幕（SRT/ASS）、竖屏/PiP 及多端复核。 [iOS 字幕调优交接](docs/archive/handoffs/2026-11/CODEX-2026-11-30-IOS-SUBTITLE-TUNING-PX08-09-10.md)

2026-11-30 已完成 G1 真机复验关闭与 S1 现场等待确认：`iPhone 13` 上改用 WDA 竖屏坐标原生 `doubleTap`——右半屏 `(195,633)` 实测 `+10s`（`04:54→05:29`，26 秒墙钟推进 35 秒，见 `+10s` HUD）与左半屏 `(195,211)` `-10s`（`05:29→05:47`，30 秒墙钟推进 18 秒）均通过，确认此前 `(633,195)` 系横屏坐标在 WDA 竖屏坐标系越界，媒体库播放器双击手势无缺陷；S1（`AudioPlayerMoreMenu`「睡眠定时」子菜单）旧窗口曾停在菜单页，需重开当前页面后手指实点确认，若打不开则改为顶层内联 `Section`。

2026-11-30 已完成 iOS / iPadOS 视频字幕大小缩放（`PX-08`）、垂直位置偏移（`PX-09`）与时间微调及按视频保存（`PX-10`），并顺带修复 `NonPlaybackPolicyTests` 既有 `MediaRangePolicy` 过期断言。在 [VideoPlayerInteractionPolicy](ios/Nastart/Nastart/Playback/Core/VideoPlayerInteractionPolicy.swift) 新增 `PlaybackSubtitleAppearanceStore`（4 档字号 + `-2%...+16%` 垂直位置，锁保护快照同步全屏与 PiP）、`PlaybackSubtitleLayoutPolicy` 与 `PlaybackSubtitleDelayStore`（`±0.5s` 步进、`±10s`、按视频持久化）；接入 [GreenfieldKSPlayerRenderer](ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift)（`subtitleModel.subtitleDelay` seek/切轨保真 + `GreenfieldPiPSubtitleCompositor` 同步缩放与偏移）与 [LaunchpadView](ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)（`CJKSubtitleOverlayModel` 与 `.subtitles` 面板底部可滚动调节+重置）。Xcode 26.6 定向回归（含新增 `VideoPlayerGestureAndPictureTests` 2 例与 `NonPlaybackPolicyTests` 198 例）**245 项执行（1 既跳过，0 失败）**；最新签名包 `Nastart.app`（`335e34cc…` / `3f90e64c…`）已验证通过，因 Muse 正在使用 `iPhone 13` 复验上一批问题，未中断或抢占真机安装，待 Muse 完成后安装复核。 [iOS 字幕调优交接](docs/archive/handoffs/2026-11/CODEX-2026-11-30-IOS-SUBTITLE-TUNING-PX08-09-10.md)

2026-11-30 已完成第 6 号 §B1 F1 跟进小修（新建提醒日历选完日期自动收起）：在 [TasksView](ios/Nastart/Nastart/Features/Tasks/TasksView.swift) `ReminderCreateView` 中用受控 `Button` + `.popover`（内置基于 iOS 16+ `UICalendarView` 的 `ReminderCalendarPopoverPicker` 与 `ReminderDateSelectionHelper`，`#available(iOS 16.4, *)` 自适应 `.popover`，兼容 `iOS 16.3.1` 半高弹窗）替代系统 `.compact` `DatePicker`，确保仅在点选具体日期后立即更新 `targetDate` 并自动收起日历弹窗（切换月/年不误关，重选同日亦可收起），下方「提前提醒」步进器立即可点；保留 `0` 天提前（今日 `23:59:59` / `60s` 后试触）、15 秒调试通知与通知点击跳转逻辑不变。`LaunchpadAgentHealthTests` + `TaskNotificationTests` 14/14 通过；最新签名包 `Nastart.app`（`3e01ae3f…` / `c512829d…`）已保留数据覆盖 iPad A16（28/28，已拉起）与 iPhone 13（USB，33/33，InstallComplete），待 Muse 在 iPhone 13 复验自动收起与保存 60 秒通知。 [F1 日历自动收起交接](docs/archive/handoffs/2026-11/CODEX-2026-11-30-F1-DATEPICKER-AUTO-COLLAPSE.md)

2026-11-30 已完成第 6 号 §B1 F1（1 分钟/15 秒本地通知送达测试入口与点击通知直达「事项 → 待处理」）：放宽 [ReminderCreateView](ios/Nastart/Nastart/Features/Tasks/TasksView.swift) 提前天数下限至 `0` 天（选今日即排定 `60` 秒后系统通知），并在 `#if DEBUG` 下为「自动监测」新增「测试本地通知（15 秒后送达）」入口复用完整 `ReminderNotificationScheduler` / `UNTimeIntervalNotificationTrigger` 链路；同步补齐 [NastartAppDelegate](ios/Nastart/Nastart/App/NastartApp.swift)、[AppTabRootView](ios/Nastart/Nastart/App/AppTabRootView.swift) 与 [TasksView](ios/Nastart/Nastart/Features/Tasks/TasksView.swift) 冷/热态点击通知直达 `.tasks` + `.pending`（自动收起阻塞弹窗）。`LaunchpadAgentHealthTests` + `TaskNotificationTests` 13/13 通过；最新 `Nastart.app`（`63417add…`）已保留数据覆装 iPad A16（28/28，已拉起）与 iPhone 13（USB，33/33），待 Muse 真机实测通知弹窗与点击直达。 [F1 通知送达交接](docs/archive/handoffs/2026-11/CODEX-2026-11-30-F1-QUICK-NOTIFICATION-DELIVERY.md)

2026-11-30 已统一并修正 DS918+ 三端存储占用百分比：核查实机缓存确认 iPhone 13 旧值 `4%`（`20.05 GB / 469.01 GB`）系 `AgentSnapshotMerger` 用 Docker 容器 `disk_usage("/")` 覆盖了 DSM 存储，iPad A16（`4.6 TB / 28 TB = 16.24%`）与 Apple TV「硬盘 16%」均系累加了全部分卷（`volume_1 + volume_2` 等），且 Apple TV `TVTasksView` 原未除以 `100` 存在单位隐患。已在 `NetworkMedia` 新增 [DSMStorageMetrics](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/DSMStorageMetrics.swift) 统一按主卷 `volume_1` 读取，修正 [DSMClient](ios/Nastart/Nastart/Core/Stores/DSMClient.swift)、[TVDSMClient](tvos/NastartTV/Sources/TVDSMClient.swift)、[AgentClient](ios/Nastart/Nastart/Core/Stores/AgentClient.swift)（不覆盖 DSM 存储）与 [TVNASViews](tvos/NastartTV/Sources/TVNASViews.swift)（`storageUsedRatio`）。`TaskAutomationTests` 4/4、iOS 定向 13/13 与 `NastartTVTests` 82/82 全过；`Nastart.app`（`6e9f6202…`）已覆盖 iPad A16（28/28，实采更新为 `375 GB / 7.0 TB = 5.25%`）与 iPhone 13（33/33），`NastartTV.app`（`0f81e7a2…`）已覆盖拉起 Apple TV（18/18），待 Muse 在三端复核。 [存储指标统一交接](docs/archive/handoffs/2026-11/CODEX-2026-11-30-STORAGE-METRICS-UNIFICATION.md)

2026-11-30 已完成 §B3 Agent 连接状态翻转与 iPad 未配对 UX 修复：分离心跳与完整刷新时间、补充 Agent 活跃 5 分钟自动保活及 `.local`/私网备用候选探测、引入 2 次瞬态失败防抖、`runTaskAutoDetection` 仅在 `.failed` 时判为中断（「待刷新」`.stale` 不再误报「NAS Agent 连接中断」）、「立即运行自动检测」改走真实联网探测；同时明确 `StoredAgentConnection` 为本机钥匙串单端配对，未配对设备（如 iPad A16）在「事项 → 自动监测」与 `AgentStatusView` 显示「未配对」并直达 `AgentSetupGuideView` 配对页。`LaunchpadAgentHealthTests` + `TaskNotificationTests` 12/12 与 `TaskAutomationTests` 3/3 通过；最新 `Nastart.app`（`572cc654…`）已保留数据安装至 iPad A16（28/28，已拉起）及 USB 安装至 iPhone 13（33/33），待 Muse 在双机复验。 [Agent 稳定性与配对交接](docs/archive/handoffs/2026-11/CODEX-2026-11-30-AGENT-STATE-STABILITY-AND-PAIRING.md)

2026-11-30 已修复第 6 号真机验收发现的 F2（「延后 1 天再次提醒」日期重算缺陷）。在 `TaskAutoSnapshotRecord` / `TaskItem` 新增可选 `nextReminderOverrideAt` 并修改 `AppDataStore.snoozeTask(_:days:now:)`：未来目标日期（如 `2027-02-03`）保持不变，仅将 `nextReminderAt` 从原提醒日（`2027-01-20`）推进 `+1` 天至 `2027-01-21`（已进入窗口/无目标日期从 `now` 起推，仅当目标已过期时同步推进 `targetDate`）。`TaskAutomationTests` 3/3、`TaskNotificationTests` 3/3（含新增 1 天延后不改目标日期校验）及 `NastartTVTests` 82/82 通过；已构建并保留覆盖 `Nastart.app`（`7b697d4e…`）至 iPad A16（28/28，已拉起）与 iPhone 13（USB，33 键保留），`NastartTV.app`（`acffcf4f…`）至 Apple TV（18/18，已拉起）。待 Muse 在 iPhone 13 复测 F2。 [延后日期修复](docs/archive/handoffs/2026-11/CODEX-2026-11-30-SNOOZE-DATE-FIX.md)

2026-11-30 第 7 号大目标（Apple TV 功能对照）已完成首轮核心能力补齐、单测验证与在位三台真机保留覆盖。`NetworkMedia` 新增 [TVPlaybackPreferences](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TVPlaybackPreferences.swift)（字号/垂直位置/`±0.5s` 延时、HDR 输出策略与 `SidecarSubtitleMatcher` 旁路字幕匹配）；Apple TV 新增 [TVEmbyView](tvos/NastartTV/Sources/TVEmbyView.swift) 与 [TVAccountVault](tvos/NastartTV/Sources/TVAccountVault.swift) Emby 槽位并在「连接管理 / 服务详情」开放独立媒体服入口；[TVModels](tvos/NastartTV/Sources/TVModels.swift)/[TVJellyfinClient](tvos/NastartTV/Sources/TVJellyfinClient.swift)/[TVViews](tvos/NastartTV/Sources/TVViews.swift) 补齐 Jellyfin 收藏筛选、详情收藏/标已看及焦点矩阵、顶栏 HDR 状态徽标、遥控字幕样式/延时微调与 HDR 模式切换；[TVUnifiedPlayback](tvos/NastartTV/Sources/TVUnifiedPlayback.swift)/[TVNASViews](tvos/NastartTV/Sources/TVNASViews.swift) 补全 DSM 文件同目录外挂旁路字幕加载、断点音字幕自动还原、KSPlayer HDR 透传与退出重置 `preferredDisplayCriteria`。`NetworkMediaTests` 定向 29/29（`TVPlaybackPreferencesTests` 3/3、`TaskAutomationTests` 3/3、`EmbyClientTests` 7/7、`MediaServiceDiscoveryTests` 16/16）、`NastartTVTests` 82/82 全过；最新 `NastartTV.app`（`d0fffd68…`）已覆盖拉起 Apple TV（18/18），`Nastart.app`（`639dbce8…`）已覆盖拉起 iPad A16（28/28）及经 USB 安装 iPhone 13（33 键）；iPhone 18 Pro Max 因用户外出携带待晚间补装，真机实片验收待 Muse 执行。 [TV 功能对照交接](docs/archive/handoffs/2026-11/CODEX-2026-11-30-APPLE-TV-FUNCTION-PARITY.md)

2026-11-30 第 6 号大目标（事项与通知）已完成跨端代码集成、离线回归与三机部署。`NetworkMedia` 新增 [TaskAutomation](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TaskAutomation.swift)（`TaskReminderPolicy`、`TaskAutoDetectionEngine`、`SyncedTaskWorkspacePayload`）；iOS 重构 [LocalTaskStore](ios/Nastart/Nastart/Core/Stores/LocalTaskStore.swift)（`UNUserNotificationCenter` 秒级调度与待发/已送达取消）、[AppStateStores](ios/Nastart/Nastart/Core/Stores/AppStateStores.swift) 自动巡检、[NastartApp](ios/Nastart/Nastart/App/NastartApp.swift) 前台横幅与点击跳转「事项」、及 [TasksView](ios/Nastart/Nastart/Features/Tasks/TasksView.swift) 权限引导/延后/巡检 UI；Apple TV 扩展 [CloudSyncRecord](ios/Nastart/Nastart/Core/Stores/CloudSyncRecord.swift)（`tasks`）、[TVCloudSyncStore](tvos/NastartTV/Sources/TVCloudSyncStore.swift) 双向任务同步与 [TVNASViews](tvos/NastartTV/Sources/TVNASViews.swift) 实时巡检。单测：`TaskAutomationTests` 3/3、`NetworkMediaTests`（跳过卡死的 `testArtworkRealRedirectPermissionByteBoundsAndCancellation`）388/388（6 跳过）、`NastartTVTests` 80/80 通过，`NastartTests` 定向执行 `TaskNotificationTests` 2/2 与 `NonPlaybackPolicyTests` 198 项（1 既跳过、1 既有 `MediaRangePolicy` 失败）。`NastartTV.app`（`61bdcc14…`）已覆盖拉起 Apple TV（18/18）；`Nastart.app`（`dbb6eb65…`）已覆盖拉起 iPad A16（28/28）并经 USB 覆盖 iPhone 13（33 项非诊断键），iPhone 18 Pro Max 因 `unavailable` 待补装；真机通知送达、巡检与跨端 CloudKit 容器待验，下一步可推进第 7 号（Apple TV 功能对照）。 [事项与通知交接](docs/archive/handoffs/2026-11/CODEX-2026-11-30-TASKS-AND-NOTIFICATIONS.md)

2026-11-30 第 5 号大目标（SFTP + FTP/FTPS 闭环）已完成代码落地、离线/回环单测与三端构建部署。`NetworkMedia` 新增 `NetworkMediaTLSAnchorRegistry` 并修复 [FTPWire](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/FTPWire.swift) TLS 会话复用导致的二次连接 `tlsUnverified` 缺陷；新增纯 Swift RFC SFTP v3 客户端 [SFTPClient](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SFTPClient.swift)（只读、禁符号链接/越根、文件变更 `staleFile` 校验、`128 KiB` 分片续传 `SFTPMediaResource`）、[LibraryViews](ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryViews.swift) SFTP 添加/编辑与 SSH SHA-256 TOFU 弹窗；iOS 与 tvOS 共同接入基于 `NIOSSH` 的 [NIOSSHSFTPTransport](ios/Nastart/Nastart/Core/Stores/NIOSSHSFTPTransport.swift)（`SFTPHostKeyStore` Keychain 固定密钥）并注册于 [NastartApp](ios/Nastart/Nastart/App/NastartApp.swift) / [NastartTVApp](tvos/NastartTV/Sources/NastartTVApp.swift)。`NetworkMediaTests` 386 项（6 跳过，0 失败）、`NastartTVTests` 79/79 通过，`NastartTests` 全量 824 项中 822 过（含 `SFTPTransportTests` 4/4；既有 `NonPlaybackPolicyTests` 1 项及并发下 `PlaybackNextCoreTests` 1 项失败，后者单独复跑 1/1 通过）。`NastartTV.app`（`626df8e6…`）已覆盖 Apple TV（19/19，已拉起），`Nastart.app`（`8c5d3b51…`）已覆盖 iPad A16（29/29，已拉起）与 iPhone 18 Pro Max（33/33，锁屏未拉起）；iPhone 13 USB 报 `AMDeviceValidatePairing (0xe800000b)` 阻塞待解锁重信后补装，真机 FTPS/SFTP 实播与第 6 号大目标（事项与通知）待接续。 [SFTP 与 FTPS 交接](docs/archive/handoffs/2026-11/CODEX-2026-11-30-SFTP-AND-FTP-CLOSURE.md)

2026-11-30 第 4 号大目标第 3 件（Plex）已完成 iPhone、iPad 与 Apple TV 全端开发、单测验证与四机覆盖安装。`NetworkMedia` 新增纯 Swift `PlexClient`（`plex.tv` PIN/OAuth 授权与多路线资源发现、直连 `X-Plex-Token` 校验、片库分区与剧集下钻、继续观看、搜索、Direct Play / HLS 转码与 `/:/timeline` 上报）；iOS 新增 `PlexStore`/`PlexLibraryView`（本地流代理隐藏令牌、Direct Play 失败自动转码回落）与服务入口接线；Apple TV 新增 `TVPlexView`（大屏 `plex.tv/link` 4 位 PIN + CoreImage 二维码）与 `TVPlaybackSourceAdapter.plex`；[KeychainStore](ios/Nastart/Nastart/Core/Stores/KeychainStore.swift) / `TVAccountVault` 实现站点与账号隔离。`NetworkMediaTests` 380 项（6 跳过，0 失败）、`iPhone 17e` 52/52、`Apple TV 4K` 79/79 全过；`NastartTV.app`（`414acf45…`）已覆盖 Apple TV（18/18，已拉起），`Nastart.app`（`7649b9e4…`）已覆盖 iPad A16（28/28，已拉起）、iPhone 18 Pro Max（32/32，已拉起）与 iPhone 13（33/33）。至此第 4 号大目标已收口，待真实服务联调；下一步可按路线推进第 5 号大目标（SFTP + FTP/FTPS 闭环）。 [Plex 交接](docs/archive/handoffs/2026-11/CODEX-2026-11-30-OTHER-MEDIA-PIECE-03-PLEX.md)

2026-11-30 第 4 号大目标第 2 件（Navidrome / Subsonic + 完整音乐队列）已完成 iPhone、iPad 与 Apple TV 全端源码落地、单测验证与四台真机保留覆盖。`NetworkMedia` 新增自研 Subsonic 1.16.1 客户端 `SubsonicClient`（加盐 MD5 令牌鉴权、专辑/艺人/歌单/搜索、原流直出/MP3/AAC 转码与封面拉取）、`SubsonicMusicQueueStore`（无凭据轻量队列快照持久化）并打通 `MediaServiceDiscovery` 原生入口；扩展 `OrderedPlaybackQueue` 支持 `append`、`insertNext` 与 `move`（iOS `NowPlayingListView` `onMove`、tvOS 队列菜单上下移与清空）；接入端点隔离 `KeychainStore` / `TVAccountVault` 与 iOS/tvOS 原生音乐库视图。`NetworkMediaTests` 378 项（6 跳过，0 失败）、`iPhone 17e` 48/48 与 `Apple TV 4K` 79/79 全过；`NastartTV.app`（`67e1fb42…`）已覆盖 Apple TV（18/18，已拉起），`Nastart.app`（`81ceed54…`）已覆盖 iPad A16（28/28，已拉起）、iPhone 18 Pro Max（32/32，已拉起）与 iPhone 13（33/33）。真实 Navidrome 服务端联调待现场验收，下一步可按路线推进第 4 号第 3 件（Plex）。 [Navidrome 交接](docs/archive/handoffs/2026-11/CODEX-2026-11-30-OTHER-MEDIA-PIECE-02-NAVIDROME-SUBSONIC.md)

2026-11-29 播放器基础功能第 6 件（全端睡眠定时）已完成实现、跨端测试与四机真机覆盖。共享 `PlaybackSleepTimer` 支持「关闭 / 播完当前后停止 / 15·30·60 分钟」，并已接入 iPhone/iPad 音频播放器（「…」菜单与工具栏倒计时胶囊）、iPhone/iPad 视频播放器（顶部胶囊与「更多设置」面板）、Apple TV 音频阶段（「定时」`.fullScreenCover` 面板）及 Apple TV 视频播放器（「更多设置」）；定时到达或本首播完后自动暂停播放器、阻止队列自动下一曲并清理锁屏 / 控制中心 `MPNowPlayingInfoCenter` 状态。`NetworkMediaTests` 372 项（6 既跳过，0 失败）、`iPhone 17e` 定向套件 51/51 与 `Apple TV 4K` 78/78 全过；最新 `NastartTV`（`f892a575…`）已覆盖 Apple TV（18/18，已拉起），最新 `Nastart`（`a476253f…`）已保留数据安装至 iPad A16（28/28，已拉起）、iPhone 18 Pro Max（31/31，已拉起）与 iPhone 13（32/32，锁屏待解锁点开）。至此播放器基础功能第 1–6 件代码已全部收口。 [第 6 件实现交接](docs/archive/handoffs/2026-11/CODEX-2026-11-29-PLAYER-BASICS-PIECE-06-SLEEP-TIMER.md)

2026-11-29 NAS 服务自动嗅探与防遗漏展示机制已落地全端并完成四机签名包更新。在 `NetworkMedia` 新增 `ServiceWebUIProber`（纯基础设施镜像过滤、Docker 白名单标签解析、32 KB 上限只读 HTTP WebUI 与 `<title>` 嗅探、零 IP/零密码脱敏指纹生成），同步接入 `agent/nastart_agent.py` Docker 标签采集、`AgentClient`、`DSMClient` 与 `TVDSMClient`；iPhone/iPad/Apple TV 启动台底部新增可折叠「其他已发现服务与容器」抽屉、一键置顶及详情页脱敏适配指纹导出。Agent 35/35、`NetworkMediaTests` 369/369（6 既跳过）、`Apple TV 4K` 77/77 全过；`iPhone 17e` 定向套件 245/246 通过（含全部嗅探/标签/缩略图/音频用例，仅 1 项无关既有 `MediaRangePolicy` 用例失败及 1 既跳过）。最新 `NastartTV`（`c7ab0351…`）已保留数据安装并拉起至 Apple TV（18/18）；最新 `Nastart`（`98065b81…`）已保留数据安装至 iPad A16（28/28，已拉起）、iPhone 18 Pro Max（31/31，锁屏待点开）与 iPhone 13（32/32，锁屏待点开）。 [自动嗅探与防遗漏交接](docs/archive/handoffs/2026-11/CODEX-2026-11-29-SERVICE-AUTO-SNIFFING-AND-ANTI-OMISSION.md)

2026-11-29 Apple TV 窄弹窗全面排查修复与全端群晖 Audio Station（含音频直通）接入已完成测试并部署至四台真机。针对 tvOS 长按「文件信息」等弹窗压缩问题，将 `TVNASFileInformation`、`TVNASFileSortOptions`、`TVTaskEditor/Detail`、`TVServiceQRView` 及 `NetworkMedia` tvOS 添加/复用目录弹窗全量改为宽屏 `.fullScreenCover` 并优化 `TVInformationCard` 键列宽度；同时在 `NetworkMedia` 抽出支持显式 `SYNO.API.Info + SYNO.AudioStation.Info` 鉴权与「音频直通原流 / 兼容转码 MP3 / WAV」策略的 `AudioStationClient`，并在 iPhone、iPad 与 Apple TV 的「存储与媒体」（与 Jellyfin 同级）和 Launchpad 接入原生 Audio Station 音乐库页面及歌词 JSON 解包。`NetworkMediaTests` 17/17、`iPhone 17e` 46/46 与 `Apple TV 4K` 76/76 全过；tvOS（`16be7fef…`，PID `5090`）与 iOS（`183f8c3f…`）已保留数据安装并拉起至 Apple TV（18/18）、iPad A16（28/28）、iPhone 18（31/31）与 iPhone 13（32/32）。实屏效果与 NAS 实机直通播放待现场验收，下一步推进第 6 件（睡眠定时）。 [弹窗与 Audio Station 交接](docs/archive/handoffs/2026-11/CODEX-2026-11-29-TV-SHEETS-AND-AUDIO-STATION.md)

2026-11-29 Apple TV 音频 UI（Spotify / DS audio 风格重构）与四端体验同步优化已完成并部署至全部四台真机。参考电视实屏反馈重构了 Apple TV 端：默认落地「专辑封面」大视觉主页、支持顶部/底部切换「封面 / 无边框遥控选词跳转歌词 / 列表」、修复底部全宽控制栏按键挤压并支持聚焦进度条左右快进快退；同步抽出跨端共用 `AudioFolderArtworkMatcher`（目录旁路封面图兜底）与 `AudioArtworkPalette`（专辑氛围调色板），顺延优化 iPhone 封面下实时歌词预览胶囊与 iPad 宽屏（`>= 760pt`）封面+歌词双栏舞台。`iPhone 17e`（46/46）与 `Apple TV 4K`（76/76）单测全过；最新 `NastartTV.app`（`051ee952…`，PID `5072`，18 项偏好全等）与 `Nastart.app`（`b98fed2b…`）已分别保留数据覆盖 Apple TV、iPad A16（28 项全等）、iPhone 18 Pro Max（31 项全等）与 iPhone 13（32 项全等）并拉起。电视端与移动端的真实目视交互体验待现场复核，下一步开发推进第 6 件（睡眠定时，兼顾 iOS 与 tvOS）。 [Apple TV 与四端音频交接](docs/archive/handoffs/2026-11/CODEX-2026-11-29-TV-AUDIO-AND-PICTURE-ADAPTATION.md)

2026-11-29 播放器基础功能第 5 件（视频手势与画面比例）已完成代码实现、四端真机保留安装与 iPhone 13 WDA 实机验收。已接入左右半屏双击 ±10 秒、左滑亮度/右滑系统音量、横滑时间预览、控制栏防误触与三档画面比例（适应/填充/拉伸）；实屏验收时定位并修复了 `KSVideoPlayer.Coordinator`「填充→拉伸」状态回弹缺陷（已补入单测）。`iPhone 17e`（4/4 `VideoPlayerGestureAndPictureTests`）与 `iPad (A16)` 模拟器（5/5）通过；Xcode 26.6 iOS 签名包（`15daf88b…`）已覆盖 iPhone 13、iPad A16（USB `devicectl`）、iPhone 18 Pro Max（Wi-Fi `devicectl`，31 项非诊断偏好全等），Xcode 27.2 tvOS 签名包（`2f4c7e40…`）已覆盖 Apple TV（Wi-Fi `devicectl`，18 项偏好全等且拉起 PID `5019`）；iPhone 13 经 WDA `8168` 实测双击 ±10s、亮度 `48%`、音量 `53%`、锁定与适应/填充/拉伸拉伸全屏均通过。已核查 Apple TV 端尚未适配 iOS 音频页/队列/歌词/断点与三档拉伸，下一步按需补齐 Apple TV 端音频播放与第 6 件（睡眠定时）。 [第 5 件实现](docs/archive/handoffs/2026-11/CODEX-2026-11-29-PLAYER-BASICS-PIECE-05-GESTURES-ASPECT.md)

2026-11-29 播放器基础功能第 4 件（音频断点续播）已完成接线与双机验收，且已无线更新至 iPhone 18。DSM 音频已接入 `LocalPlaybackResumeStore`、详情页「继续播放 / 从头播放」、播放/暂停/后台/退出保存与自然播完清零，自然切曲下一首从头播。`iPhone 17e` 模拟器 44 项（`MiniPlayerTests` 10/10）通过；Xcode 26.6 签名包 `2a4b53cf…` 已保留数据覆盖 iPhone 13 与 iPad A16，验证冷重启续播（`00:27`/`00:29`）、队列独立断点与从头播放通过，iPad 实证自然播完清零。用户终端已通过 Wi-Fi 完成 iPhone 18 Pro Max（`iOS 27.0`）保留数据安装与正常启动，31 项非诊断偏好安装前后全等、`connect.remembered.host` 保持不变、启动实见 `DS918+` 在线。下一步推进第 5 件（视频手势与画面比例）。 [第 4 件验收](docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-29-PLAYER-BASICS-PIECE-04-ACCEPTANCE.md)

2026-11-29 播放器基础功能第 3 件完成 F3 修复与双机验收。已将 `AppTabRootView` 各 Tab 及 iPad detail 改为 `VStack(spacing: 0)` 隔离 `NavigationStack` 与迷你条，并补 TabBar 不重叠单测。iPhone 17e 42 项及 iPad A16 8 项模拟器通过；Xcode 26.6 真机签名 Debug `f2773938…` 已保留数据覆盖 iPhone 13（iOS 16.3.1）和 iPad A16（iPadOS 26.6），验证 Tab 切换、底部滚动露白、暂停/恢复/下一曲/队尾置灰、展开歌词、自然播完消失、控制中心及音频迷你态起播视频互斥均通过（无封面实样与 Jellyfin 剧集留口）。下一步推进第 4 件（音频断点续播）。 [第 3 件双机验收](docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-29-PLAYER-BASICS-PIECE-03-ACCEPTANCE.md)

2026-11-29 播放器基础功能第 3 件已接入 iOS 迷你播放器。iOS Simulator 编译链接、iPhone 17e 41 项定向测试及 iPad A16 7 项迷你播放器测试通过。签名覆盖及真机锁屏、出声和布局待 Muse 验收。 [本批回执](docs/archive/handoffs/2026-11/CODEX-2026-11-29-PLAYER-BASICS-PIECE-03-MINI-PLAYER.md)

2026-11-29 Jellyfin F1 已定为源文件问题。S1E2/S1E3 在 Jellyfin Web、服务端 FFmpeg 与 NAS 原文件 ffprobe 对照中均失败。iOS Simulator 编译链接和 8 项 Jellyfin 定向测试通过。未找到健康副本，修复片源和 iPhone 13 出画待验。 [本批取证](docs/archive/handoffs/2026-11/CODEX-2026-11-29-JELLYFIN-ANSWER-ME-1988-F1.md)

2026-11-28 播放器基础功能第 2 件已接入音视频循环、随机及共用播放列表。iOS Simulator arm64 编译链接、34 项定向 XCTest 与 3 项隔离会话验证通过。iPhone 13 和 iPad 待 Muse 覆盖安装及验收。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-28-PLAYER-BASICS-PIECE-02-LOOP-SHUFFLE-QUEUE.md)

2026-11-28 播放器基础功能第 1 件已接文件夹共享队列、音视频切曲、自动推进和 Now Playing 刷新。iOS Simulator arm64 主目标编译链接通过，26 项定向单测及 1 项 VLC 模拟器交互测试通过。Muse 在 iPhone 13 验音频，视频与 Jellyfin 留有开口，iPad 未装。 [本批验收](docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-28-PLAYER-BASICS-PIECE-01-QUEUE-ACCEPTANCE.md)

2026-11-28 iOS 音频播放页已完成显示层繁转简、歌词点按跳转和自动居中、封面切换与音质徽标。iOS Simulator arm64 编译链接、19 项单测及 iPhone/iPad 模拟器 2 项交互测试通过。NAS 港版原文件真机验收待续。 [本轮交接](docs/archive/handoffs/2026-11/CODEX-2026-11-28-AUDIO-PLAYER-OPTIMIZATION.md)

2026-11-28 iPad 在线歌词已移入单次曲目加载，17 项定向 XCTest 和 iOS Simulator arm64 编译链接通过，原真机请求状态待取证。 [本轮交接](docs/archive/handoffs/2026-11/CODEX-2026-11-28-IPAD-ONLINE-LYRICS.md)

2026-11-28 DSM 文件浏览器已接视频缩略图本地兜底。Muse 确认目标目录 9 个 MP4 的 Thumb 均返回 404。原接口无图时从同一 File Station 原流异步抽帧，复用 PNG 缓存。iOS Simulator arm64 编译链接及 22 项定向回归通过，Mac MP4 抽帧受 VideoToolbox 解码错误阻塞。目标目录出图、二次打开及滚动待 Muse 真机验收。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-28-FILE-BROWSER-VIDEO-THUMBNAIL-LOCAL-FALLBACK.md)

2026-11-28 iOS 音乐播放页已接同名 LRC、内嵌歌词、Jellyfin 与 LRCLIB。曲目标题、歌手、专辑和封面接入标签读取。iOS Simulator arm64 编译链接和 14 项定向 XCTest 通过，真机及 LRCLIB 公网实测待 Muse。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-28-MUSIC-LYRICS.md)

2026-11-28 文件浏览器验收后定位到 Download 播放地址漏编码字面 `+`，已共用 DSM 查询编码并增补视频 Thumb 脱敏诊断。18 项定向 XCTest 通过。Muse 已核目标目录视频 Thumb 的 404 响应，两目录播放告警待逐文件复现。 [前批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-28-FILE-BROWSER-THUMBNAILS-FOLLOWUP.md)

2026-11-28 DSM「设备 → 文件」已接视频和图片缩略图，加载中或失败时保留原图标。iOS arm64 编译链接、完整单元测试源码类型检查及 15 项定向 XCTest 通过，iPhone 13 的显示、滚动和详情回归待 Muse。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-28-FILE-BROWSER-THUMBNAILS.md)

2026-11-28 DSM 文件夹含 `+` 的 GET 与表单 POST 已接入共用编码。修前两项失败，修后定向 XCTest 5 项通过，iPhone 13 待 Muse 覆盖复验。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-28-DSM-FOLDER-PLUS-ENCODING.md)

2026-11-28 Agent 接入体验第 3 件已加入一行安装、Pages 产物和五品牌 App 向导。脚本分支模拟、SPK 结构与 iOS Simulator 编译链接通过，已渲染五品牌 SwiftUI 预览，公网部署、干净 Linux 与 iPhone 流程待验。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-28-AGENT-INSTALL-WIZARD.md)

2026-11-28 Agent 接入体验第 2 件已接 QR 导入和 Bonjour 发现。22 项 Agent 离线回归、18 个 QR 样本与 iOS Simulator arm64 编译链接通过。独立发布器的 LAN 广播、iPhone 13/18 安装与截图待 Muse。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-28-AGENT-DISCOVERY-QR.md)

2026-11-28 Agent 已加入受保护的 HTTPS 配对页和 `show-config`。本地 TLS 回归核对日志、扫码、启动换码、旧码 401 与双 token。Docker/DSM 和 App 真机待 Muse 复验。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-28-AGENT-SHOW-CONFIG.md)

2026-11-27 iPhone 18 无线调试复核已找到 Mac Wi-Fi 的 IPv6 关闭。经用户授权切至「仅本地链接」，链路本地地址已取得。USB 已复连，待再次拔线核 Device Hub、`devicectl` 与已安装 WDA。 [本轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-27-IPHONE18-WIFI-DEBUG.md)

2026-11-27 Agent 0.5.0 已实现多设备 token、0.4.0 原 token 迁移和每次启动配对码轮换。17 项离线测试及 SPK 结构校验通过。Docker daemon 不可达，完整容器测试、Docker Hub 发布和 NAS 双机验收待续。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-27-AGENT-050-MULTI-DEVICE.md)

2026-11-26 第 4 号大目标第 1 件接入 iOS Emby 密码和 API Key 授权、媒体库、原流和 HLS 及续播上报。iOS 模拟器 arm64 编译链接及 29 项 macOS 定向 XCTest 通过。当前会话的回环、Docker 与模拟器受阻，真实 Emby 和设备验收待续。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-26-OTHER-MEDIA-PIECE-01-EMBY.md)

2026-11-26 第 3 号大目标第 4 件已接入 Release 构建脚本与版本规则。当前开发描述文件缺 iCloud capability，正式归档中止。`0.1.0/1` 的无签名归档和独立诊断导出成功，诊断 IPA 缺 CloudKit entitlement。模拟器已对照冷启动、DSM 回环、Agent 未连接、Plus 免费态和同步门控。正式包和真实服务验收待签名条件满足。 [本批证据](docs/archive/handoffs/2026-11/CODEX-2026-11-26-PLUS-RELEASE-PIECE-04-BUILD.md)

2026-11-26 第 3 号大目标第 3 件已交第三方许可审计与 iOS 中英文致谢页。当前 KSPlayer 与 FFmpegKit 按 GPL v3，MobileVLCKit 3.7.3 随附 LGPL v2.1。Debug 与 Release 构建通过，模拟器实点中英文入口和许可详情，两包离线资源校验通过。待 Muse 真机验收及用户选择 GPL 分发路径。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-26-PLUS-RELEASE-PIECE-03-LICENSES.md)

2026-11-26 第 3 号大目标第 2 件已加入 iOS 隐私清单和官网链接。Debug 与无签名 Release archive 均通过，包根目录清单与源码一致。模拟器实点 Safari 并返回通过。用户自填 HTTP 主机无法用固定域例外覆盖，ATS 保持现状。待 Muse 真机验收。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-26-PLUS-RELEASE-PIECE-02-PRIVACY.md)

2026-11-26 Agent 第 9-5 件 GitHub Pages 部署验收通过（`main` 的 `2f83dfb2`）。默认地址与自定义域名的 HTTP、HTTPS 入口均已复验，五页和 CSS 最终均经 HTTPS 返回 200，内容与仓库逐字节一致。 [Actions 运行](https://github.com/changlwtju/Nastart/actions/runs/45739237533)

2026-11-26 Agent 第 9-4 件更新日志与路线图已完成，记录 0.1.0 内部开发版五项内容和七项计划。390px 与 1280px 浏览器检查通过，其余四页页脚的「更新日志」均能打开本页。 [更新日志](website/changelog.html)

2026-11-26 Agent 第 9-3 件支持页与 FAQ 已完成。Chrome 实测 390px 和 1280px 下两页无溢出、404 或外部加载请求。三个支持入口已实点到 FAQ 对应位置，十题及导航链接均已核对。 [支持页](website/support.html) · [FAQ](website/faq.html)

2026-11-26 Agent 第 9-2 件隐私政策页已完成，复用官网样式和导航。Chrome 实测 390px 与 1280px，无横向滚动、文字溢出、404 或外部请求。生效日期、九项事实及链接均已核对。 [隐私政策](website/privacy.html)

2026-11-26 Agent 第 9-1 件官网静态骨架与落地页已完成。Chrome 实测 390px 和 1280px 布局均无横向滚动或文字溢出，首页仅两个本地请求且均为 200，四个页脚目标核对通过。待 Muse 本地复核。 [落地页](website/index.html)

2026-11-25 Agent 第 8 件 DSM 侧安装完成。DS918+ 用官方 Docker Project Worker 手动安装并启动 `0.4.0-0008`，HTTPS 200、版本 0.4.0，最小测试包不在已安装清单。Mac 模拟生命周期及 23 项单测通过。iPhone 13 重新配对、握手指纹及启动台状态待验。 [验收记录](docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-24-AGENT-PIECE-08-ACCEPTANCE.md)

2026-11-24 Agent 第 7 件完成 0.4.0 自签证书和默认 HTTPS。23 项 Python 测试及本机 Compose 验证通过，Docker Hub 发布镜像已核，待 Muse 复跑和 iPhone 13 用 HTTPS 重新配对。第 1–6 件已由 Muse 验收。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-24-AGENT-PIECE-07-AUTO-CERT.md)

2026-11-23 Cloud 同步第 5 件已完成本地双设备测试 harness。五类验收在 mock 中通过，Xcode 26.6 iOS 30 项、Xcode 27.2 tvOS 24 项通过。测试源码校验与复跑命令已交，待 Muse 复跑。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-23-CLOUD-SYNC-PIECE-05-TWO-DEVICE-HARNESS.md)

2026-11-22 Cloud 同步第 4 件已接 iOS 待同步、首次同步与本地化错误提示。Xcode 26.6 的 iPhone 17e 模拟器构建通过，26 项通过，待 Muse 复跑并覆盖安装验收。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-22-CLOUD-SYNC-PIECE-04-SYNC-STATUS-UI.md)

2026-11-22 Cloud 同步第 3 件已接入电视服务显示开关、共享记录和旧键迁移。三组真实 DSM 发现夹具双端同键，Agent 单独生成的卡片键仍不同。Xcode 26.6 的 iOS 18 项及 Xcode 27.2 的 tvOS 23 项定向测试通过。待 Muse 复跑与覆盖安装验收。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-22-CLOUD-SYNC-PIECE-03-TV-SERVICES.md)

2026-11-22 Cloud Sync 第 2 件已接入 iOS 待处理与历史事项删除、提醒取消和 30 天 tombstone。Xcode 26.6 模拟器 Debug 和无签名 iPhoneOS Release 构建通过，7 项新增 mock、7 项同步旧用例和 3 项关联回归通过。待 Muse 复跑并覆盖安装验收。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-22-CLOUD-SYNC-PIECE-02-TASK-TOMBSTONE.md)

2026-11-21 Cloud Sync 第 1 件已接入 iOS 三域记录、独立合并与 v1 标记迁移。Xcode 26.6 的 iOS Debug 模拟器与无签名 iOS Release 构建通过，7 项 mock 和 2 项关联回归通过。待 Muse 按 Debug 包复验。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-21-CLOUD-SYNC-PIECE-01-RECORD-SPLIT.md)

2026-11-21 Muse 确认服务详情三主题信息卡均 1620 pt。另两处窄弹窗「管理显示」「存储与媒体 → 连接管理」已改为 tvOS 整页导航，Xcode 27.2 Build for Testing 通过，18 项离线测试通过。两页可见卡片宽度和返回待 Muse 真机复测。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-21-TV-MANAGEMENT-PAGES-WIDTH.md)

2026-11-21 Muse 真机确认 Jellyfin 通过、Docker homepage 返回通过（其他容器及列表路径仍待测）。按用户要求仅修电视服务详情宽度：显式按视口设宽，宽度探针定位唯一卡片。17:22 Xcode 27.2 Build for Testing 通过，宽度待 Muse 复测。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-21-TV-SERVICE-DETAIL-WIDTH.md)

2026-11-21 每次从 Codex 转交 Muse 时，Codex 在回复中附上一段可直接复制的指令，由用户转发。指令写清工作区、源码或补丁、已有验证、Muse 要执行的更新与验收，以及失败时需要回传的证据。Muse 回传结果后，Codex 接续对应的代码修正。

2026-11-21 用户明确分工：Codex 基于 Muse 的反馈做源码修正和优化，完成代码审查、编译与相关离线测试，必要时使用模拟器。用户通过 Muse 负责安装更新和真机调试验收。电视三项修正已交代码，Xcode 27.2 标准构建和测试目标构建通过，Mac HTTP 测试 5 项通过。电视效果待 Muse 实测。 [代码交接](docs/archive/handoffs/2026-11/CODEX-2026-11-21-TV-THREE-ISSUES-FIX.md)

2026-11-21 16:56 Xcode 27.2 标准 App 构建及 Build for Testing 均已成功，产出 Apple TV 包和测试描述。当前命令会话签名信任校验失败，本批未安装，三项修后真机验收待续。 [构建记录](docs/archive/handoffs/2026-11/CODEX-2026-11-21-TV-THREE-ISSUES-FIX.md)

2026-11-21 电视三问题修正候选：补 Jellyfin 标准 token 头与认证诊断，调整容器导航/焦点及子页宽度。Xcode 27.2 工具链编译链接、UI 测试类型检查通过，5 项 Mac HTTP 夹具测试通过。标准签名包与三项修后电视真机验收仍未完成，当前设备查询超时。 [本轮修正及阻塞](docs/archive/handoffs/2026-11/CODEX-2026-11-21-TV-THREE-ISSUES-FIX.md)

2026-11-21 已按用户要求整理给 Muse 的完整接续，涵盖开发进展、环境阻塞、四端安装、本批编译与测试、30 项开放需求及待发布工作。用户最新分工为 Codex 主要负责代码优化，拟请 Muse 协助环境与真机验收，尚未代发消息。本次 Jellyfin 修复仍为 0 台安装。 [完整交接](docs/archive/handoffs/2026-11/CODEX-TO-MUSE-2026-11-21-DEVELOPMENT-AND-OPEN-ITEMS.md)

2026-11-21 用户截图确认当前为 ChatGPT Work 窗口。Mac 同时安装 ChatGPT.app 和 Codex.app；直接打开 Codex.app 返回 -10827，已核其可执行文件存在。待用户打开 Codex 本地项目后实测实际执行权限，新会话能否解除限制尚未验证。

2026-11-21 已尝试直接访问客户端界面，当前无桌面点击接口，AppleScript 前台查询失败（-10827），无法代为切换会话权限。本轮终端更新仍为 0。

2026-11-21 访问失败已定位到执行策略不一致，本机 Codex 配置为完整访问，当前对话仍以受管沙箱及禁网策略执行，USB 服务文件存在且权限开放。需客户端创建实际允许系统服务访问的本地执行会话，接续签名、设备核对与安装。本次终端更新仍为 0。 [环境复核](docs/archive/handoffs/2026-11/CODEX-2026-11-21-JELLYFIN-PLAYBACK-AND-SESSION.md#执行环境原因复核)

2026-11-21 12:54 安装接续再次受阻，当前会话签名身份不可用、USB/WDA 连接权限被拒、设备列表查询超时；指定可写缓存后 Xcode 仍不能完成依赖解析。本次更新终端为 0，资源登记已更正旧“当前源码已安装”标记。等待具备 Mac 签名与设备服务访问能力的执行会话完成签名包及覆盖。 [接续记录](docs/archive/handoffs/2026-11/CODEX-2026-11-21-JELLYFIN-PLAYBACK-AND-SESSION.md#1254-安装接续复核)

2026-11-21 已完成 Jellyfin 播放与会话修复的源码修改。iOS 和 tvOS App arm64 编译、链接通过，31 项离线测试通过；3 项回环 HTTP 夹具因会话权限超时。完整签名包、iPhone 18 覆盖及 Muse 真机验收待续。 [本批交接](docs/archive/handoffs/2026-11/CODEX-2026-11-21-JELLYFIN-PLAYBACK-AND-SESSION.md)

2026-11-20 18:30 已确认 Mac 用户设置与当前桌面对话的实际执行策略不同。当前会话无法申请 USB/回环权限，WDA 尚未接管。后续把输入验证、调试和收尾留在一次具备权限的工作窗口。 [单机链路记录](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md)

2026-11-20 18:28 按用户要求专查 iPhone 13 WDA。直接读取既有本机转发端口的 /status 在连接阶段均被当前会话拒绝，未建立 WDA 会话。接续优先恢复 WDA 访问与实际触控。 [权限复测](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md#1821-桌面会话复测)

2026-11-20 18:21 桌面会话复测 USB 和本机端口仍为 EPERM，单次只读审批在弹窗前被受管策略拒绝。16:36 包与 647 项源清单一致，系统签名复验仍受阻。未触碰设备。 [桌面复测](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md#1821-桌面会话复测)

2026-11-20 18:12 用户指定改在 Mac 桌面应用调试。已确认桌面 Codex 本地项目的手动审批入口，等待用户切换后复测只读 USB 和回环权限。 [桌面接续](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md#1812-改用-mac-桌面客户端接续)

2026-11-20 18:02 回查 iPhone 13 上午实际触控和 Nastart 实播，确认走可审批会话的现装 Runner、USB XCTest 与转发。当前桌面命令会话复测 usbmuxd 和回环绑定均为 EPERM。已将这条成功路线及优先级补入调试规范，最新包和新一轮触控待在具备权限的执行环境中核验。 [历史对照](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md#1802-历史对照与当前复测)

2026-11-20 17:33 Xcode 已核唯一 USB iPhone 13 并备份 Nastart 容器。WDA 启动预检已区分 USB 权限、端口占用和设备身份，并校验 Runner 配置。当前会话的 USB 与签名信任检查受阻，最新诊断包待覆盖，待验实际触控。 [单机链路记录](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md)

2026-11-20 17:14 已提交 Apple TV 本轮验证码。输入窗口关闭，Device Hub 仍显示不可用，NastartTV 未列出该真机运行目标。 [提交后复核](docs/archive/handoffs/2026-11/CODEX-2026-11-20-PLAYBACK-DEVICE-COMPARISON-AND-TV.md#1714-apple-tv-验证码提交后)

2026-11-20 17:06 Apple TV 已在 Device Hub 新扫描中重新出现并打开新的验证码页，开发连接待验。iPhone 13 的 USB 设备可识别，命令会话仍无 WDA 所需的 USB 服务访问。 [开发连接复查](docs/archive/handoffs/2026-11/CODEX-2026-11-20-PLAYBACK-DEVICE-COMPARISON-AND-TV.md#1706-开发连接复查)

2026-11-20 16:58 iPad 已通过 Xcode 原生 XCTest 完成实际点击及选中状态验证。WDA 曾启动，当前会话访问其 HTTP 端口被拒，临时测试已收尾。iPhone 13 仍卡在 XCTest 启动前的 `Logic Testing Unavailable`。Nastart 诊断版已通过 Xcode 构建，尚未部署。 [设备对照与电视排查](docs/archive/handoffs/2026-11/CODEX-2026-11-20-PLAYBACK-DEVICE-COMPARISON-AND-TV.md)

2026-11-20 16:29 Apple TV 仍待输入 Device Hub 验证码。Jellyfin 降档诊断用固定 Get 依赖定向验证 8 项通过，整包构建停在 SwiftPM 缓存写入权限。iPad 和 iPhone 13 的同条件实播仍待触控通道。 [设备对照与电视排查](docs/archive/handoffs/2026-11/CODEX-2026-11-20-PLAYBACK-DEVICE-COMPARISON-AND-TV.md)

2026-11-20 已核 iPhone 13、iPhone 18 与 iPad 签名包的主程序和播放代码内容相同。13 的 S19 出画后缓冲约 12.8 秒和 9.7 秒，降档匹配失败。iPad 真机已到片源详情，触控和同条件实播待验。Apple TV 在两版 Xcode 均无可运行目标，附近发现为空。 [设备对照与电视排查](docs/archive/handoffs/2026-11/CODEX-2026-11-20-PLAYBACK-DEVICE-COMPARISON-AND-TV.md)

2026-11-20 新查明 iPhone 13/18 既有备份保存相同 Jellyfin 设备 ID（物理 UDID 不同）；13 当前仍相同。Jellyfin 按账号＋设备 ID 重登撤销旧会话，存在互踢缺陷。今天 13 保存公网会话读库 401，未提交密码；具体撤销操作待服务端日志。S19 设备文件续播有画面但缓冲，采样不完整，窗口已收尾。 [诊断与接续](docs/archive/handoffs/2026-11/CODEX-2026-11-20-JELLYFIN-DUPLICATE-DEVICE-ID.md)

2026-11-20 11:30 iPhone 13 WDA 已恢复：最新源包、签名和安装回执复核通过，ready、会话、取图及文件夹打开/返回实测成功。Runner 与转发已退出，29 项偏好一致。后续从可审批的本机会话接续 Wi-Fi 冷启动读库和播放。 [恢复记录](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-WDA-RESTORED.md)

2026-11-20 Xcode 原生 USB 已实测识别 iPhone 13 并取图。后备 XCTest 配置已指向续签 Runner。10:50 USB 和回环访问仍被当前会话拒绝，已核本机 CLI 交互审批接续参数，WDA 自动化待恢复。 [开发通道记录](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-USB-NATIVE-RECOVERY.md)

2026-11-20 HLS 离线报告已能自动识别续播实际首段，重放四个历史 trace 与原证据相符，测试 160 项通过。iPhone 13 已装 WDA，本会话 USB 权限仍受阻，实播待续。 [本轮交接](docs/archive/handoffs/2026-11/CODEX-2026-11-20-HLS-OBSERVED-SEGMENT-REPORT.md)

2026-11-20 iPhone 13 播放预检已核最新 Debug 的 647 个源码输入与包哈希。本会话无 USB 开发服务权限，实播待续。历史 S19 从头窗已交付清单，首段四次请求未见响应头。离线诊断 158 项通过。 [预检与复盘](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-PLAYBACK-PREFLIGHT.md)

2026-11-20 iPhone 13 已通过 USB 保留数据覆盖 Nastart 和 WDA，29 项偏好一致。普通启动见启动台，WDA ready 通过并已收尾。签名至 11-27 07:27，播放待续。 [安装记录](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-USB-APP-WDA-INSTALL.md)

2026-11-20 NAS 已归档旧构建队列核完，四批合计核验并移除 1,599 个 Mac 重复副本，回收 85.44 GiB，收尾可用 74.23 GiB。 [空间清理](docs/archive/handoffs/2026-11/CODEX-2026-11-20-NAS-DEBUG-ARCHIVE-LOCAL-CLEANUP.md)

2026-11-20 Xcode 26.6 已与现有 Xcode 27.2 并排安装，26.6 已通过 USB 识别 iPhone 13。Nastart 待续签及保留数据覆盖。 [工具安装](docs/archive/handoffs/2026-11/CODEX-2026-11-20-XCODE-26.6-INSTALL.md)

2026-11-20 用户确认 iPhone 18 Pro Max 安装包已更新，本轮专注 iPhone 13。13 的 USB、最新源码包已复核，缺目标签名，兼容 Xcode 下载待 Apple 账户页处理。 [iPhone 13 接续](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-APP-UPDATE-FOCUS.md)

2026-11-20 iPhone 18 Pro Max 已通过 Wi-Fi 保留数据覆盖安装 Nastart 和 WDA，27 项偏好一致。00:38 无线 WDA ready 通过，Runner 已退出，App 首页待核。iPhone 13 USB 已确认，兼容 Xcode 下载仍待 Apple 开发者协议。 [安装记录](docs/archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE18-WIRELESS-APP-WDA-INSTALL.md)

2026-11-19 晚 iPhone 18 Pro Max 已回家，配对和 App 容器备份均可走无线，Xcode 仍找不到签名目标。iPhone 13 USB 正常，待兼容 Xcode 或有效描述文件。iPad 由用户使用。 [晚间接续](docs/archive/handoffs/2026-11/CODEX-2026-11-19-IPHONE13-IPHONE18-INSTALL-FOLLOWUP.md)

2026-11-19 A16 iPad 的新签名 Nastart 和 WDA 已保留数据覆盖安装，偏好一致。系统待开发者信任。iPhone 13 缺覆盖设备的新版描述文件，iPhone 18 Pro Max 已离开家中，两个手机待装。 [安装记录](docs/archive/handoffs/2026-11/CODEX-2026-11-19-APP-WDA-SIGNING-AND-INSTALL.md)

2026-11-14 15:32 iPhone 13 同包在 4G 冷启动直接读取 Jellyfin 公网资源库，距恢复约 12 分钟，无需再次认证。原 Wi-Fi 已恢复。待补蜂窝实播。 [公网冷启动](docs/archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-PUBLIC-COLD-RESTORE.md)

2026-11-14 iPhone 13 新包 4G 公网读库先失败后通过。首窗 401，次窗 `replacedRejected httpStatus=200` 后实际读库，无需重登。两窗均恢复原 Wi-Fi。 [4G 公网复核](docs/archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-PUBLIC-4G.md)

2026-11-14 15:11 iPhone 13 保留数据覆盖新包 `caa776f8…`，30 项偏好一致。旧包重登读库后，新包冷启动直接进入同一内网资源库，无需重登。公网备用项仍 401。 [覆盖对照](docs/archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-OVERLAY-VERIFIED.md)

2026-11-14 11:34 iPhone 13 在覆盖安装前已读库 401，登录表单预填新用户名。服务端同窗拒绝令牌，09:36 同账号曾换发。新包已签名，等待旧包建立有效会话做覆盖对照。 [覆盖前基线](docs/archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-OVERLAY-BASELINE.md)

2026-11-14 用户补充 Jellyfin 改名后覆盖更新常要重登。现有日志证实保存令牌 401，新用户名重登成功，同包也曾再发 401。公网拒绝后的同账号恢复已接入，7 项定向模拟器通过，真机覆盖前后对照待验。 [认证与恢复](docs/archive/handoffs/2026-11/CODEX-2026-11-14-JELLYFIN-PUBLIC-401-RECOVERY.md)

2026-11-14 Jellyfin 服务端日志在两个 401 窗口均记录令牌无效。昨晚内网失败前约一分钟，服务端撤销旧令牌并为同账号签发新令牌。设备归属待核，隔离夹具已复现旧公网会话挡住恢复。 [服务端日志关联](docs/archive/handoffs/2026-11/CODEX-2026-11-14-JELLYFIN-SERVER-401.md)

2026-11-14 09:29 iPhone 13 原 Wi-Fi 隔夜冷启动，Jellyfin 内网会话直接读库，公网备用项仍 401。设备已释放。11-13 旧内网 401 待服务端日志，实际听音仍待。 [隔夜读库](docs/archive/handoffs/2026-11/CODEX-2026-11-14-JELLYFIN-OVERNIGHT-SESSION.md)

2026-11-13 22:22 Jellyfin 内外网保存会话均曾返回 401。重登后一次冷启动恢复内网资源库，公网备用项仍 401。同份《变形金刚》ISO 补到 19.187 秒续播、内部首帧 3.223 秒、普通退出及资源归零。设备已释放，令牌被拒原因和实际听音待核。 [认证与退出](docs/archive/handoffs/2026-11/CODEX-2026-11-13-JELLYFIN-SESSION-ISO-EXIT.md)

2026-11-13 同一《变形金刚》(2007) UDF ISO 已补 Jellyfin 内网从头、跳转、普通退出和带字幕续播。Jellyfin 续播内部首帧 8.866 秒，驱动截止后原生收尾。22:12 冷启动补验再次 401，设备已释放，普通续播退出与听音仍待。 [双入口对照](docs/archive/handoffs/2026-11/CODEX-2026-11-13-TRANSFORMERS-ISO-JELLYFIN-COMPARISON.md)

2026-11-13 17:45 iPhone 13 原 Wi-Fi Jellyfin 已按用户要求重登，资源库和搜索实际可用，设备窗口已释放。本窗止于登录，ISO 对照可继续。 [重登记录](docs/archive/handoffs/2026-11/CODEX-2026-11-13-JELLYFIN-LAN-RELOGIN.md)

2026-11-13 iPhone 13 原 Wi-Fi 同包补到《碟中谍5》冷续播，70.058 秒起点、内部首帧 7.045 秒、实见中文字幕。《变形金刚2》UDF ISO 主片出画并正常退出。Jellyfin 资源库 401，ISO 对照待 App 内重登。设备已释放。 [补测记录](docs/archive/handoffs/2026-11/CODEX-2026-11-13-ISO-JELLYFIN-MKV-RESUME.md)

2026-11-13 用户已完成补样。iPhone 13 原 Wi-Fi 最新包实测《变形金刚》(2007) UDF ISO 主片、向前跳和带中文字幕续播；《碟中谍5》约 51.3 GiB MKV 已出画和跳转，确认杜比视界 P7 源。实际 Dolby 输出、听音和 Jellyfin 对照待补。 [新样本首轮](docs/archive/handoffs/2026-11/CODEX-2026-11-13-ISO-MISSION-IMPOSSIBLE-SAMPLES.md)

2026-11-13 W10 预热层字幕接入顺序修正，实际预热定向 6/6。iPhone 13 同包实测手动选轨优先，但原片候选未完成对齐，随后独立 HLS 降档提交并保留 PGS 9。原 Wi-Fi 和设备收尾已核，手动接管与现场听音继续开放。 [W10 修正与复测](docs/archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-W10-SUBTITLE-FIX.md)

2026-11-13 07:06 iPhone 18 已 USB 保留数据装最新签名 Debug `c7cf7671…`，包含 W10 字幕接入顺序修正。28 项偏好相等，DSM 保存配置保留。用户正在下载《变形金刚》ISO，样本就绪后开展独立专项。 [安装记录](docs/archive/handoffs/2026-11/CODEX-2026-11-13-IPHONE18-W10-SUBTITLE-INSTALL.md)

2026-11-13 W10 隔离模拟器复现预热层首次挂载时轨 9 被异步 URL 初始化清空，运行时误报关闭。先初始化再选轨、主动关闭和同 URL 画中画回挂三个对照通过。渲染器修正及修后真机、听音待验。 [字幕隔离验证](docs/archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-W10-SUBTITLE-SIM.md)

2026-11-13 W10 原切轨慢窗补到初始定位 16.716 秒、首个视频包 31.173 秒。丢字幕窗的旧 KSPlayer 在接管保存时已把 PGS 报为关闭。iPhone 13 两个无切轨降档窗都保留 PGS 9，其中 10 Mbps 窗有字幕实图。两次重叠操作均因 WDA 取控件超时未发送，体验问题和现场听音仍待，设备已释放。 [W10 复核](docs/archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-W10-FOLLOWUP.md)

2026-11-13 T5 的 W1–W10 换源协调行为均有真机证据。W6 在下一集加载中实际触摸旧集进度条和关闭字幕，下一集保持原请求并出画。W10 切轨内部首帧 46.410 秒，随后另一独立降档请求丢字幕。iPhone 13 空环境续播恢复 AC3 2 / PGS 9，实图有字幕，设备已释放。实际听音待现场确认。 [T5 回归结论](docs/archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-READBACK.md)

2026-11-12 18:17 iPhone 18 已通过 USB 保留数据装上最新 T5 签名 Debug `6beee7cb…`。28 项偏好相等，原 DSM 保存配置保留，安装后 App 未启动。 [安装记录](docs/archive/handoffs/2026-11/CODEX-2026-11-12-IPHONE18-T5-INSTALL.md)

2026-11-12 用户确认换集加载期忽略旧一集选轨和跳转。T5 已接线，签名 Debug `6beee7cb…` 装到 iPhone 13 和 iPad。iPad 首窗完成 W8 本地跳转重试及 W6 重复点下一集。iPhone 13 首窗 Jellyfin 401，用户重登后恢复。 [T5](docs/archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T5.md)

2026-11-12 T4 复核确认只有一次独立原片试探，系数保持 3.0。 [T4 与 T5 预检](docs/archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T4-T5-PREFLIGHT.md)

2026-11-12 iPhone 13 4G 补 V7/V10。《杀死比尔》38.1 Mbps 判定 fits，音轨要求使实际走 12 Mbps HLS，内部首帧 15.897 s。设备文件 S19 命中 10 Mbps 已验证 Jellyfin HLS，内部首帧 4.619 s，实图未确认。Wi-Fi 已复核，自有窗口结束。 [V7/V10](docs/archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-V7-V10.md)

2026-11-12 iPhone 13 4G S19 冷续播实图，12 Mbps HLS。新进程恢复 16 样本，33.6 Mbps 分段下界触发原片试探，供给不足后实际降至 10 Mbps，再次续播直接走 HLS。前后 15 秒内部恢复 697 / 784 ms。复算 4 条、0 不符，原 Wi-Fi 已核。 [4G 续测](docs/archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-PLAY.md)

2026-11-12 iPhone 13 公网 Jellyfin 已在 4G 重新登录，资源库加载完成，冷启动后同一公网会话再次加载。原 Wi-Fi 已核，13:28 自有资源全部收尾。本次按用户要求止于登录。 [重登记录](docs/archive/handoffs/2026-11/CODEX-2026-11-12-JELLYFIN-PUBLIC-RELOGIN.md)

2026-11-12 iPhone 13 的 4G 公网 Jellyfin 资源库返回 401，App 实见登录失效，未发 S19 续播。原 Wi-Fi 勾选和图标已复核，自有窗口结束。T2 需公网重新登录后继续。 [4G 复核](docs/archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-AUTH.md)

2026-11-12 iPad 同签名 Debug 补完 S19 内网 SMB 的普通退出、同进程续播和前后 15 秒。续播起点 22.285 秒，内部恢复 239 / 1,582 ms，三次有实图。Reader 53.26 / 56.32 Mbps，续播 16 KB 尾块排队 104 ms。持续供给卡顿与未配平轨道均留档。08:56 临时索引已撤，设备释放。 [本轮续测](docs/archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T3-RESUME.md)

2026-11-12 iPad 已用 WDA 进入 S19 的单影片 SMB 临时索引并出画。Reader 实测 46.4 Mbps，设备文件无背压 HTTP 六窗中位 68.5 Mbps，16 KB 尾部首块排队 192 ms、连接读取 4 ms。临时索引已撤，重试前 4 库和 4 连接相等，文件列表恢复名称升序。续播、跳转和轨道配平待补。已登记 M2TS、ISO 和杜比视界补样建议。 [T3](docs/archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T3.md) · [补样](docs/archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T3-PREFLIGHT.md)

2026-11-12 用户确认 NAS 恢复。iPhone 13 用同一签名 Debug 在 5G 打开公网 Jellyfin 资源库和 S19 详情，续播准备返回 HTTP 401。跳过原片的判定复算一致，未取得实际 HLS 档位或首帧。原 Wi-Fi 和窗口收尾已核。后续先补 iPad 内网 SMB 读数，T2 余项待公网播放可用。 [续测记录](docs/archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-RESUME.md)

2026-11-12 用户报告 NAS 疑似异常重启，播放验证暂停。iPhone 13 公网登录、S19 4/10 Mbps 选路已核，10 Mbps 从头窗 30 秒未出画，原 Wi-Fi 已恢复。iPhone 18 已于 06:38 通过 USB 保留数据装好签名 Debug `8025285b…`，28 项偏好全等，NAS 暂停期间未启动 App。 [T2](docs/archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2.md) · [18 更新](docs/archive/handoffs/2026-11/CODEX-2026-11-12-IPHONE18-LATEST-INSTALL.md)

2026-11-10 17:50 iPhone 13 的旧 Jellyfin 会话读取资源库返回 401。按用户要求用现有 WDA 在 Wi-Fi 下重新登录，已确认资源库实际加载。App 与 WDA 已收尾，设备交回 Claude。

2026-11-10 12:30 iPhone 13 蜂窝复测后，通过现有 WDA 恢复原 Wi-Fi。系统设置连接勾选与状态栏图标均已确认，截图已保存，设备已归还 Claude。

2026-11-10 12:05 iPhone 13 按用户要求用现有 WDA 再次切到蜂窝网络，设置页确认 Wi-Fi 关闭，状态栏显示 4G，已截图并收尾。

2026-11-10 10:22 iPhone 13 蜂窝测试后，已按用户要求通过现有 WDA 恢复原 Wi-Fi。系统设置的连接勾选和状态栏 Wi-Fi 图标均已确认，截图已保存，自有 WDA 已退出。

2026-11-10 08:56 iPhone 13 保持 4G，经用户授权用现有 WDA 登录 Jellyfin 成功，资源库已实际加载并截图。08:57 自有窗口收尾并交回 Claude，待接续蜂窝播放。

2026-11-10 08:35 iPhone 13 按用户要求通过现有 WDA 关闭系统 Wi-Fi，设置画面确认关闭，状态栏实见 4G。Codex 的 WDA 已收尾，设备交回 Claude 开始蜂窝预检；测试完恢复原 Wi-Fi。

2026-11-10 Claude 接续已就绪。iPhone 18 USB 保留数据更新到 `01a6ec56…`，离线前台与全部偏好保留已核。iPad 同包 SMB 起播后缓冲时仍收到约 28 MB 入站载荷，三入口等条件测量未完成，全部测试窗口已释放。 [Claude 接续](docs/archive/handoffs/2026-11/2026-11-10-0645-CODEX-TRANSITION-TO-CLAUDE.md)

2026-11-10 iPhone 13 按用户授权重登 Jellyfin，《护戒使者》原画实际出画、正常退出，冷启动直接恢复登录。iPad 已保留数据更新到同一签名包 `01a6ec56…`，SMB 346.993 秒以 AC3 2 / PGS 9 出画并显示字幕，保留缓冲。临时索引清理，两台自有窗口已关闭。 [本轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-10-IPHONE13-REAUTH-AND-SMB-TRACK.md)

2026-11-10 iPhone 13 原有 Jellyfin 会话用旧、标准认证头分别复测，域名库和内网身份请求均为 401。13 最新签名 Debug `01a6ec56…` 已保留数据安装。iPad `f6b9223f…` 的 S19 Jellyfin 与设备文件同为 346.993 秒、AC3 2 / PGS 9，均实图出画；SMB 有内部首帧，目标字幕未核。临时索引已撤，设备窗口已关闭。 [本轮回归](docs/archive/handoffs/2026-11/CODEX-2026-11-10-JELLYFIN-RECOVERY-HTTP-STATUS.md)

2026-11-09 最新签名 Debug `b9a6e09b…` 已保留数据安装到 iPhone 13 和 A16 iPad。Jellyfin 同账号内网会话恢复规则通过 3 项定向测试，13 的库请求仍是 401。iPad 用现有会话正常播放 S19 并出画；13 用设备文件原画出画，前后 15 秒均记录引擎恢复。22:28:23 两台自有窗口已收尾。 [最新回归](docs/archive/handoffs/2026-11/CODEX-2026-11-09-JELLYFIN-SAME-ACCOUNT-LAN-RECOVERY.md)

2026-11-09 iPhone 13 与 A16 iPad 已保留数据更新到当前签名 Debug `a827696b…`。iPad 在 S19 Jellyfin 原画切 HLS 时确认首段复用有效，但关闭组同样切换成功且略快，开关保持默认关闭。13 的设备文件原画从头出画、前后 15 秒均恢复；Jellyfin 资源库 401，未发出播放请求。两台自有窗口已收尾。 [真机回归](docs/archive/handoffs/2026-11/CODEX-2026-11-09-S19-CANDIDATE-SEGMENT-DEVICE.md)

2026-11-09 Apple TV 按用户要求暂停。Mac 有匹配的 tvOS SDK 与首选开发镜像，仍无电视开发端点；现有配对和网络保留。 [暂停前记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-APPLE-TV-DEVELOPER-MENU.md)

2026-11-09 默认关闭的 HLS 候选首段复用在模拟器通过七项；同一慢段上游 GET 由 6 降到 1，候选约 2.52 秒对齐，关闭时 12 秒内未解码。未更新真机包。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-S19-CANDIDATE-SEGMENT-RETRY.md)

2026-11-09 本机合成片源已分离原画正文断供、HLS 清单等待和首段等待。原画恢复送数后约 24–32 毫秒退出缓冲；候选首段慢 2.4 秒时约每 2 秒重试，12 秒测试窗未解码；模拟源站只共享首段准备、后段快时，约 2.60 秒解码并对齐。仅模拟器，产品代码与真机包未改。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-S19-RANGE-AND-HLS-TIMING.md)

2026-11-09 iPhone 13 和接回的 A16 iPad 已核同一签名包 `807b3c7e…`。S19 设备文件：13 独立取证确认约 8.04 秒缓冲、随后恢复且触控未断；iPad 冷启动从原书签 382.253 秒续播并实际出画。均已收尾，iPhone 18 已断开，本轮未操作。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-S19-INDEPENDENT-CAPTURE.md)

2026-11-09 iPhone 18 已经 USB 保留数据更新到签名 Debug `807b3c7e…`，正常首页和原域名＋端口的 DSM 会话已核。按用户授权更新了 18 的触控工具。18 的《护戒使者》设备文件原画有实际画面及前后跳转内部恢复，13 同包复测遇缓冲和触控断开，已收尾。iPad 不在本轮范围。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE18-13-S19-USB.md)

2026-11-09 合成 Matroska 已核尾部 Cues 慢读停在定位中，目标 Cluster 慢读则已定位但无帧提交。五窗各正常收尾，正式播放代码未改。A16 iPad 尚未重新接入。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-S19-MATROSKA-CUES.md)

2026-11-09 合成片源已区分两种起播等待：尾部索引延迟时定位尚未开始，目标正文过慢时定位成功但未接受或提交视频帧；供给较好时均能起播。诊断报告已保留同一会话的未推进退场。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-S19-PLAYER-RANGE.md)

2026-11-09 iPhone 13 的签名包 `807b3c7e…` 用现有 Jellyfin 登录在 App 冷启动后从 1709.641 秒续播《护戒使者》并出画。26.313 秒短断点重开未显示，服务端阈值未核；已收尾。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-S19-MATCHED-SMB-AND-RANGE.md)

2026-11-09 iPad 的 SMB 在同一临时库内保存 AC3 2 / PGS 9 后，从 346.993 秒实际出画，补齐三入口同起点同轨证据。已收回临时索引。本机 Range 夹具分别模拟短尾段响应延迟和大尾段正文限速。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-S19-MATCHED-SMB-AND-RANGE.md)

2026-11-09 A16 iPad 签名 Debug `807b3c7e…` 用 S19 的书签数值 346.993 秒定点复测，设备文件、Jellyfin、SMB 均实际出画，未复现设备文件黑屏。设备文件同段尾部交付 0.725 秒，首次黑屏窗约 7.46 秒。SMB 默认轨道与前两路不同。已恢复空环境并收回临时索引。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-S19-FIXED-START.md)

2026-11-09 iPad `fe63a311…` 补完 Jellyfin《护戒使者》内网原流续播、从头和切轨。停止上报和引擎续播均为 350.541 秒，实际出画和中文字幕，AC3/PGS 保留。三入口实际落点尚未配平，离线工具已按同 trace/plan 核引擎起点，145 项播放脚本测试通过。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-S19-JELLYFIN-CONTROLS.md)

2026-11-09 iPad 在签名 Debug `fe63a311…` 用同一部 128.8 GB《护戒使者》核实 Jellyfin、设备文件、SMB 内网原流。SMB 经共享 Reader 验证续播、重播、前后跳转及引擎选轨。设备文件首窗重开约 16 秒仍黑屏缓冲，邻近位置复测实际出画，内部首帧 2.80 秒。下一步固定引擎实际落点并补 Jellyfin 续播和切轨。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-S19-THREE-ENTRY.md)

2026-11-09 iPhone 13 在同一签名包 `fe63a311…` 用既有 13.0 GB MKV 完成 SMB、WebDAV 直连 Reader 出画、前进 15 秒及普通退出，索引逐项未变。三入口配对工具 13 项通过，下一窗核《护戒使者》同落点与轨道。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-READER-SMB-WEBDAV.md)

2026-11-09 iOS 网络存储 Reader 已接入共享原流代理，正常路径去掉第二个本地监听器，注册失败才启动旧桥接。定向模拟器 14 通过；NetworkMedia 30 通过、6 SMB 夹具跳过。签名 Debug `fe63a311…` 已保留数据安装 iPad 和 13；iPad 同一 13.0 GB 内网 MKV 的 SMB、FTP 都走直接 Reader，出画、前进 15 秒及普通退出成立；13 用原会话完成 Jellyfin 原流短播。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-NETWORK-READER-PROXY.md)

2026-11-09 原流首个 Range 响应接手：本机 20 项定向通过。签名 Debug `a444e8d9…` 保留数据更新 iPad 和 13，两机安装偏好相同。iPad 同包设备文件片头对照，实验交付 14,147 字节、首段只发一次，内部首帧 906/649 ms；13 的 Jellyfin 无 ETag，实验交付 34,441 字节，内部首帧 952/785 ms。每台仅一对，默认复核与收尾已完成。正常启动仍关闭，Reader 去桥接和续播、跳转、音字幕性能对照待续。 [当轮记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-ORIGINAL-RESPONSE-HANDOFF.md)

2026-11-09 10:02 两机原流核对。Jellyfin 的 206 无 ETag，设备文件有强 ETag。iPad 同包并行预读对照未命中，首个请求仍从 0 开始，内部首帧 645/712 ms。临时源码撤回，iPad 保留数据恢复正常包 `e6408d71…` 并启动，13 已是同一正常包。下一步验证预读与正式播放共用首个 Range 响应。 [iPad 对照](docs/archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-ASYNC-PREFIX-AB.md) [两机真实响应核对](docs/archive/handoffs/2026-11/CODEX-2026-11-09-ORIGINAL-VALIDATOR-AUDIT.md)。

2026-11-09 08:36 13 签名包 `542e9d2f…` 的 S19 内网默认原流窗未自然降档。独立 Debug 12 Mbps HLS 窗完成 AC3 和字幕关闭替换，确认第二候选采用首窗渲染准备耗时加 150 ms，内部对齐 11.60 / 7.70 秒，两窗条件有差异。普通退出与自有设备窗口收尾已核。自然降档配对、显示/听音及预读待续。 [回归记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-HLS-REPLACEMENT-REGRESSION.md)

2026-11-09 08:20 用户授权在 13 断开旧 Jellyfin 会话并重新登录。旧 401 已复现，新登录及不同进程冷启动均成功加载资源库，仍为签名包 `542e9d2f…`。设备窗口已收尾。[验证记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-JELLYFIN-RESUME.md)

2026-11-09 最新签名 Debug `542e9d2f…` 已保留数据装 13 和 iPad。iPad 冷启动恢复 Jellyfin 并完成 S19 续播、从头播放、跳转及选轨。13 已恢复正确账号，Jellyfin 仍返回 401，设备文件同片续播和跳转成立。HLS 候选计时已拆分，实际替换回归待补。两机窗口收尾。18 07:22 已 USB 更新至 `cef05828…`，用户带去单位。[真机回归](docs/archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-JELLYFIN-RESUME.md)

2026-11-09 继续视频优化：三入口共同准备已接真实设备网络路径，五项定向测试通过。正常签名 Debug `892228ff…` 已保留数据安装13/Pad，安装全偏好同。Pad以同一128.8GB S19实际核Jellyfin、设备文件、SMB三入口的Wi-Fi共享原流路线，覆盖起播/续播/从头/跳转/轨道选择；13文件入口补验，JF401待用户重登。仍有缓冲，内部首帧不当显示首帧，不作入口速度排名。临时索引恢复、所有自有窗口已停。下一步按同落点/音字幕取证，推进公共ByteReader和可消费预读，再补外网/弱蜂窝。[本批记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-SHARED-NETWORK-PLAYBACK.md)

2026-11-09 用户确认 iPhone 18 已解锁后复查。无线身份与配对认证通过，IPv4/IPv6 的 App 备份仍断开，安装查询服务也断开。尚未上传或发送安装。下一步定位无线 App 服务断开原因。[解锁后记录](docs/archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE18-UNLOCKED-WIFI-UPDATE.md)

2026-11-08 S19 中段跳转。13 同落点 A/B 将缓冲目标从 1 秒提高到 2.5 秒，首次恢复由 5.606 秒延至 9.715 秒，两轮均再次缓冲，候选已撤回并覆盖回正式签名包。iPad 正式包另一个中段落点约 2.714 秒恢复，后续约 27 秒未再次缓冲。iPhone 18 无线身份和签名已核，备份连接断开，安装尚未发出。下一轮优先查上游正文供给。[大幅跳转对照](docs/archive/handoffs/2026-11/CODEX-2026-11-08-S19-DEEP-SEEK-AB.md)

2026-11-08 S19 内网接续。A16 iPad 已保留数据覆盖为与 13 相同的签名 Debug `3ac44312…`。《护戒使者》128.8 GB 在 Pad 的设备文件、SMB、FTP 均实际原流出画和正常退出。设备文件开头 200 秒，Pad 记录 0 次缓冲，13 历史窗 1 次。Pad 中段定位恢复 3.052 秒，SMB 短窗 0 次缓冲，FTP 短窗 1 次。临时索引清理完成。NAS 同窗负载、实际 HDR/音频输出及 Pad 十分钟稳定性仍待。见[iPad 对照](docs/archive/handoffs/2026-11/CODEX-2026-11-08-S19-IPAD-LAN-COMPARISON.md)及[13 十分钟窗口](docs/archive/handoffs/2026-11/CODEX-2026-11-08-LORD-OF-THE-RINGS-PLAYBACK.md)。

2026-11-08 共享代理第一步已接入，最终6项隔离测试通过，签名正常Debug包 `97b35832…` 已装13。LAN FTP《赌侠》实际出画、206与桥接交付标签齐、前进15秒恢复约19.35秒。普通退出仍待，原生已停本窗。A16 iPad未在USB清单出现，尚未装该包，当前仍为上批bb4d。见[阶段记录](docs/archive/handoffs/2026-11/CODEX-2026-11-08-NETWORK-SOURCES-SHARED-PROXY-PHASE1.md)。

13 用户重新登录后，Jellyfin 资源库、搜索、详情及短时原流画面已在 bb4d 确认。2026-11-08 用户另确认了当前 Jellyfin 用户名，安装交接已记录本机私有备忘位置。

2026-11-08 Apple TV tvOS 27.2。22:45 PIN 认证成功，Device Hub 仍显示开发隧道断开。AirPlay 和 RemotePairing 在 IPv4/IPv6 可达，CoreDevice 和原生服务仍找不到可用开发目标。16:18 的配对前拒连和更早的隧道 1005 为历史分支。[22:45 现场](docs/archive/handoffs/2026-11/CODEX-2026-11-08-APPLE-TV-2245-PAIRING.md)。

此前 97b3 真机结果对应 main/4de732dd 加当时未提交改动。NetworkMedia 350 项中 344 通过、6 跳过，文档链接通过；静态预检仍有失败项。第二步公共 ByteReader 与可消费预读仍待，《指环王》本轮同样观测到预读 0 字节。补 iPad、SMB/WebDAV、真实帧时间、声音字幕及长时，30 项/114 格状态保持。
