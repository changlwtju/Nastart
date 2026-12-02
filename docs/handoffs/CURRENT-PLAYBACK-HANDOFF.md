# 当前接续：同网络环境三入口大文件播放

2026-12-02 **全端 Cinema Hero 海报详情页重构与 DS One 对标 UI 精修已在全四台真机上线（iOS `0b99cdc2…` / tvOS `28136299…`）**：
- 新增 `MediaAmbientPalette` 主色萃取画布与 `MediaCinemaDetailHero` 套件：iOS/iPadOS 详情页实现顶部全出血动态剧照平滑融底渐变、ClearLogo 与单一主播放胶囊（Jellyfin / Emby / Plex / 本地网络影库统一）；Apple TV 移除卡片框改用全屏剧照（`.ignoresSafeArea(.container, edges: [.top, .horizontal])`）+ 毛玻璃简介盒 + 圆形毛玻璃副按钮，并修复 `testOrderedDetailFocusRoundTrip` 横向聚焦与 80pt 坐标偏移；同步完成 `MineView` 双卡一屏紧凑化、`TasksView` 徽章色彩语义统一及 `EmbyCatalogView` 16:9 封面宫格升级。
- 终版回归：`NetworkMedia`（`371/6 skip/0 fail`）、`NastartTests`（`366/1 skip/0 fail`）、`NastartTVTests`（`84/84`）+ `NastartTVUITests` 离线 4 项（`4/4`）全通过；四台真机（`Appletv` `20 -> 20`、`常立文的iPad` `29 -> 29`、`iPhone 18 Pro Max` `39 -> 39` 域名保留、`iPhone 13` `38 -> 38` PID `31359`）均保数据覆装并拉起，详单见 [Cinema Hero 与 DS One 精修交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-CINEMA-HERO-AND-DSONE-POLISH.md)。

2026-12-02 **Apple TV Spotlight 精选按钮精修与启动台首页一体化收口上线 `Apple TV 4K`（`f719c15e…`）**：
- `TVJellyfinSpotlightCarousel` 去掉违和双按钮与冗余小竖海报，改用高对比 `56pt` 胶囊 + `56×56` 圆形毛玻璃翻页钮；`TVNASOverview` 将主机状态、内联遥测(`CPU/内存/硬盘`)、常用操作与「存储与媒体 + 已显示服务」统一收拢成控制台 + 连续 3 列主宫格，免去穿梭多个折叠分区的繁琐按键。
- `tvOS 27.2` 临时模拟器 `NastartTVTests` **84/84** + `NastartTVUITests` 离线 **4/4** 均通过，`Appletv` 保数据覆装（`20 -> 20` 零差异）并正常拉起，详单见 [TV Spotlight 与启动台一体化交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-TV-SPOTLIGHT-AND-UNIFIED-LAUNCHPAD.md)。

2026-12-02 **详情页 Hero 电影级动态海报重构与滑动流畅度修复已更新全四台真机（iOS `652f8019…` / tvOS `7d29bf5f…`）**：
- `MediaMotionBackdrop` 改用 `.task(id: motionEnabled)` `60ms` settle 后启动硬件仿射 Ken Burns 推拉（进入即动），清除 3 层 `.plusLighter` 扫光、小海报垂直晃动与 Emby/NetworkMedia 动态层 `.blur(...)` 卡顿源；接入 `mediaDetailScrollContainer()` 实现 iOS/iPadOS 详情页下拉弹性延伸缩放 + 上滑 `0.35x` 景深视差，并将实况片花/预告防抖缩至 `300ms`、多剧照轮播节拍提速（iOS `4.5s` / tvOS `5s`）。
- 回归与真机：`NetworkMedia`（过滤子进程 HTTP 后 `370/6 skip/0 fail`）、`NastartTests`（`366/1 skip/0 fail`）、`NastartTVTests`（`84/84`）+ `NastartTVUITests` 离线 `4/4` 均通过；`iPad`（`29 -> 29`）、`iPhone 18 Pro Max`（`39 -> 39`，域名保留）、`iPhone 13`（`38 -> 38`，PID `31294`）与 `Appletv`（`20 -> 20`）均保数据覆装并拉起，详单见 [Hero 动态海报与视差交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-HERO-MOTION-AND-PARALLAX.md)。

2026-12-02 **全屏视频「双击暂停/播放 + 横滑快进退」手势修正与 DS One「视频/音频/相册」主界面对标已完成（iOS/iPadOS 三机 `07f075e0…` 更新上线）**：
- `VideoPlayerGesturePolicy` 默认将双击统一为播放/暂停切换并附带居中播放态 HUD，横滑快进退胶囊补充方向图标与 `±秒数` 差值显示；`iPhone 17e` 单测 `365/366`（1 既有跳过，0 失败）通过；`iPad`（`29 -> 29`）、`iPhone 18 Pro Max`（`39 -> 39`，域名保留）与 `iPhone 13`（`38 -> 38`）全部保数据覆装启动成功。
- [DS One 全量拆解与对标方案](../research/DSONE-FULL-UI-UX-TEARDOWN-2026-12.md) 第 3 章已增补视频/音频/相册三大主界面对标及 P1/P2 改进路径，详单见 [视频手势与主界面对标交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-VIDEO-DOUBLE-TAP-PLAYPAUSE.md)。

2026-12-02 **Apple TV「事项」页聚焦切段（无需按确定）与全端同质功能按钮字体统一已更新至 `Apple TV 4K`（`226e1644…` / PID `6728`）**：
- 新增共享 `TVFocusSegmentedBar` 与 `TVHeaderActionButton` / `TVFormActionButton`，使「关注 / 待办 / 历史」随遥控方向键焦点即时切换且上下返回不跑偏，并将「立即检测 / 添加事项」及各页顶栏/子页同质操作按钮统一至 `TVType.body`（`26pt`）胶囊标准；临时 `tvOS 27.2` 模拟器 **87/87**（含新增 UI 聚焦与胶囊高度回归）通过，`Apple TV 4K` 保数据覆装 `PRE_KEYS: 20 -> POST_KEYS: 20` 零差异并正常拉起，详单见 [TV 事项聚焦与按钮统一交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-TV-TASKS-FOCUS-AND-BUTTON-UNIFICATION.md)。

2026-12-02 **竞品 DS One（v2.4.7）iPhone 13 真机 UI/UX 全盘拆解完成，已形成 Nastart P0–P2 优化方案（WDA 守护已安全终止）**：
- 在 iPhone 13 完成 DS One 全界面与交互拓扑只读采集（63 帧截图与 XML 控件树存于私有证据目录 `DebugEvidence/20261202-dsone-teardown/`），输出对标拆解与优化方案 [DS One 全量拆解与对标方案](../research/DSONE-FULL-UI-UX-TEARDOWN-2026-12.md)。
- 后续待按方案 P0（统一视觉令牌与 390pt 防裁切、详情页单主播放胶囊+紧凑图标动作条+防靠色遮罩、高密度一屏「我的」）逐批改造并跨 iPhone/iPad/Apple TV 验证。

2026-12-02 **详情页 2.5D 运镜光效 + Wi-Fi 12 秒正片精选片段循环已部署全部 4 台真机（`iPhone 18` / `iPhone 13` / `iPad` `36bf25a2…`、`Apple TV` `60dc5ce2…`）**：
- 完成全网络保底的显著 2.5D 运镜（`1.02->1.13`）+ 双色氛围光效 + 海报微视差，以及 Wi-Fi / 有线网络下无本地预告时自动取正片 ~18% 进度点 720p/4Mbps 12 秒静音循环片花（Jellyfin & Emby，iOS/iPadOS/tvOS 四端可用，设置中可单独关闭）；详情见 [2.5D与Wi-Fi片花交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-25D-MOTION-AND-WIFI-CLIP-PREVIEW.md)。
- 最终改动后回归：`NetworkMedia` (`407` pass / `6` skip)、`NastartTVTests` (`84` pass)、`NastartTVUITests` (`2` pass)、`NastartTests` (`366` pass / `1` skip)；4 台真机保数据覆装并截屏正常，三台移动端均确认 `REMEMBERED_HOST_PRESERVED: True`。

2026-12-02 **实况动态海报、`LocalTrailers` 静音预告与 Apple TV 首页精选轮播已更新全部 4 台真机（`iPhone 18 Pro Max` `6ce9795a…`、`iPhone 13` `6ce9795a…`、`iPad (A16)` `6ce9795a…`、`Apple TV 4K` `9109d382…`）**：
- 新增跨端 `MediaLiveTrailerOverlay` 与 `appearance.livePosterPreview` 开关，并在 tvOS `TVLibraryView` 顶部落地 `TVJellyfinSpotlightCarousel`；iPhone/iPad/tvOS Jellyfin 详介页统一接入本地预告流（静音防抖自动播放，无预告静默回落多剧照 Ken Burns 轮播），iOS/iPadOS Emby 详介页补充模糊海报背景。详单见 [实况预告交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-LIVE-TRAILER-AND-SPOTLIGHT.md)。
- 全套回归：`NetworkMedia` (`407` pass / `6` skip)、`NastartTVTests` (`83` pass)、`NastartTVUITests` (`2` pass)、`NastartTests` (`366` pass / `1` skip)；四台在线设备保数据覆装通过，`iPhone 18`（`39 -> 39`）与 `iPhone 13`（`38 -> 38`）均保持 `REMEMBERED_HOST_PRESERVED: True`。

2026-12-02 **Apple TV 启动台顶部收口、详情页剧照居中全宽与双端动态海报已更新真机（`iPhone 18 Pro Max` `68eebef2…`、`iPad (A16)` `68eebef2…`、`Apple TV 4K` `781d6f15…`）**：
- 收口 tvOS 启动台顶部为单栏 DSM 摘要+状态胶囊+刷新胶囊；解除 `MediaDetailSummary` 的 `840pt` 宽度上限并在 `MediaDetailHero` 改为垂直居中排版（同步覆盖 `TVEmbyDetailView`/`TVPlexDetailView`）；新增跨端 `MediaMotionBackdrop`（Ken Burns + 流光高光）及 Jellyfin 多背景轮播、`MediaPosterCard` 描边与焦点光泽。详单见 [动态海报与TV精修交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-TV-HEADER-HERO-AND-MOTION-POSTER.md)。
- 最终改动后回归：`NetworkMedia` (`407` pass / `6` skip)、`NastartTVTests` (`83` pass)、`NastartTVUITests` (`2` pass)、`NastartTests` (`366` pass / `1` skip)；三机保数据覆装与启动截图均核验（`iPhone 18` `39 -> 39` 且 `REMEMBERED_HOST_PRESERVED: True`），`iPhone 13` 仍未配对。

2026-12-02 **UI 规范统一、Apple TV 精修与三端 `#if DEBUG` Plus 主题一键解锁已部署真机（`iPhone 18 Pro Max` `713f04f2…`、`iPad (A16)` `713f04f2…`、`Apple TV 4K` `d5bb7c19…`，`iPhone 13` 仍未配对在 `00b44ffe…`）**：
- 本轮完成 Claude 统一令牌（圆角 `20`/徽章 `10`/`.nastartCompactListSpacing()`）、图 1 事项页/图 2 我的页/图 3 Agent 安装页重排、tvOS `.focusSection()` 与 `TVType.*` 规范、图 4 Jellyfin 影片详情页双向 L 形深色遮罩与胶囊按钮对齐、`TVAgentStatusView` 扩展（DSM 遥测 + `_nastart-agent._tcp` + 配对引导），以及三端 `#if DEBUG` 1 键解锁体验全部 3 套主题（详细见 [UI 精修交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-UI-OVERHAUL-AND-TV-CRAFT.md)）。
- 最终改动后回归：`NetworkMedia` (`407` pass / `6` skip)、`NastartTVTests` (`83` pass)、`NastartTVUITests` (`2` pass)、`NastartTests` (`366` pass / `1` skip)；三台在线设备保数据更新后截图验证首页与遥测正常，`iPhone 18 Pro Max` `PRE_KEYS: 38 -> POST_KEYS: 38` 且 `REMEMBERED_HOST_PRESERVED: True`。

2026-12-02 **T15 离线 Release 校验与配置收敛已完成：`C-P1-06` tvOS CloudKit 共享容器/权限/隐私清单对齐，无签名双端 Release Archive 及全量 871+83 单测通过（`iPad A16` `e1d28936…` / `Apple TV 4K` `8415bc92…`，`iPhone 13` 未配对、`iPhone 18` 外出未动）**：
- 已修复 `TVCloudSyncStore` 容器 ID 对齐 `iCloud.com.changliwen.nastart` 并分离 tvOS Debug/Release entitlements、补入 `PrivacyInfo.xcprivacy` 与双语 Bonjour `Info.plist`；双端无签名 Release Archive 编通且确认剥离 Debug Plus 覆写；完整 `NastartTests`（含 `PlaybackNextCoreTests` 505 项）**871 执行 / 2 既有跳过 / 0 失败**，`NastartTVTests` **83/83 0 失败**；详单见 [T15 离线 Release 报告](../archive/handoffs/2026-12/GEMINI-2026-12-02-T15-OFFLINE-RELEASE-READINESS.md)。当前所有可离线推进的代码与配置波次均已收口，等待 `iPhone 13` 解锁配对、`iPhone 18` 归位与付费开发者计划就位。

2026-12-02 **Phase 2 Wave 3B（`T13` + `T14`：三主题/对比度/确认收口与 1871 键中英本地化全对齐）已部署 `iPad A16`（`e1d28936…`）与 `Apple TV 4K`（`8415bc92…`）；Phase 2 代码开发全收口（`iPhone 13` 未解锁配对维持 `00b44ffe…`，`iPhone 18` 外出未动）**：
- 完成暗色高对比按钮统一、`ServiceListRow` 主题材质对齐、Audio Station 胶囊 tab、`DockerContainersView` 空态、3 处高风险确认框、6 款原生媒体库状态统一，以及 `en` / `zh-Hans` `Localizable.strings` **1871 == 1871 零缺口**；离线与模拟器测试 `NetworkMediaTests`（407/6 skip/0 fail）、`NastartTests`（366/1 skip/0 fail，不含重型 `PlaybackNextCoreTests`）与 `NastartTVTests`（83/0 fail）全通过；在位 `iPad A16`（29/29）与 `Apple TV 4K`（19/19）保留覆装与启动截屏通过。详见 [Wave 3B 交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-W3B-UI-LOCALIZATION.md)。后续待 `iPhone 13` 配对补装 UI/WDA 验收及 `iPhone 18` 归位进入 Phase 3（`T15`）。

2026-12-02 **Phase 2 Wave 3A（`T12`：`A-P1-09` Apple TV tvOS 播放对齐与 Plus 主题门禁）已完成 `NastartTVTests` 83/83 校验及 `Apple TV 4K` 保留数据覆装（`71cf42a0…`；`iPad A16` / `iPhone 13` 维持 Wave 2B `00b44ffe…`，`iPhone 18` 外出未动）**：
- `Apple TV 4K`（`00008110-000235903E99801E`）已覆装最新签名 `NastartTV.app`，`pre/post` 19 项偏好键无变化（`diff_keys: []`），冷启动 4K 截屏核验 `Synology DSM DS918+` 在线及 `cleanGrid` 主题恢复正常；详单见 [Wave 3A 交接](../../docs/archive/handoffs/2026-12/GEMINI-2026-12-02-W3A-TVOS-PARITY.md)。下一阶段为 Wave 3B（`T13` UI 细节微调 + `T14` 本地化与清理）。

2026-12-02 **Phase 2 Wave 2B（`T11`：`A-P1-07` + `A-P1-08` iOS/iPadOS 音视频播放器核心与交互收口）已完成验证并覆装 `iPad A16` / `iPhone 13`（`00b44ffe…`；`Apple TV` 未动、`iPhone 18` 外出未动）**：
- 本批（10 处文件改动）补齐 `AVPlayer` `defaultRate` 与动态 `AVTextStyleRule` 样式、KS/AV 片尾重播、`pipDidClose` `deferredEnd` 队列续播、`PlayerNowPlaying` 独立视频所有权、`VLCMediaPlayerSession.setSubtitleDelay`、字幕选轨保持面板、WebUI 统一 `greenfieldPlaybackCover`、跨曲保持音频倍速、`NowPlayingListView` 编辑状态一致及音视频顶栏 `AVRoutePickerView`（AirPlay）；`iPhone 17e` 模拟器 `56/56` + `PlaybackNextCoreTests` `505`（1 既跳过，0 失败）通过；`iPad A16`（PID `7487`，`29/29`）与 `iPhone 13`（PID `30711`，`38/38`）保留数据覆装，并在 `iPhone 13` 完成 WDA AirPlay 与更多菜单实屏核验，详情见 [Wave 2B 月度交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-W2B-PLAYBACK-ENGINE-PARITY.md)。

2026-12-02 **Phase 2 Wave 2A（`T09` + `T10` / `A-P1-06`：媒体库搜索、分页、Jellyfin 专辑展开与 Plex 续播时间戳校验）已完成验证并覆装家内三机（`30386a29…` / `09f076ad…`；`iPhone 18` 外出未动）**：
- 本批（12 处文件改动）补齐 `Jellyfin` `.musicAlbum` 展开、`Emby` 库内视频搜索、`Plex` 服务端时间戳优先续播与 `PlexChildrenView` 分页、`Navidrome`（100/页）与 `AudioStation`（200/页 + 专辑内搜索）加载能力；`NetworkMediaTests` `20/20`、`iPhone 17e` `NastartTests` `30/30` 通过；`iPad A16`（`29/29`）、`Apple TV 4K`（`19/19`）、`iPhone 13`（`38/38`）保留数据覆装并通过 iPhone 13 WDA `AudioStationTrackCollectionView` 检索验证，详情见 [Wave 2A 月度交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-W2A-MEDIA-LIBRARIES.md)。

2026-12-02 **Phase 2 Wave 1（Batch S1/S2：`T07` 同步触发与 Plus 门控、`T08` SFTP 并发首读/符号链接防护/即时取消、`A-P0-04` Plex/AudioStation 安全收紧）已完成验证并覆装家内三机（`ed78a716…` / `1ff37494…`；`iPhone 18` 外出未动）**：补全 `CloudSyncStore.bind` 写路径自动调度、`observePreferencesChange` 变更判定、`needsFollowUpSync` 及 Plus 到期实时暂停同步；消除 `SFTPMediaResource.StreamWorker` 并发首读重复建连与句柄泄漏、增加中间目录符号链接校验、错误/取消即刻释放句柄与 `SFTPNIOChannelStream` 即时取消；收紧 `PlexStore` 公网裸域名 `https://` 与自签传递，并修复 `AudioStation` 默认自签值。`NetworkMediaTests` 96/96（0 失败；6 项 SMB 缺 `impacket` 跳过）、`iPhone 17e` 48/48 及双端签包全过；已保留数据覆装 **iPad A16**（`26.6`，PID `7357`，29/29 键全等）、**Apple TV 4K**（`27.2`，PID `6449`，19/19 键全等）与 **iPhone 13**（`16.3.1`，PID `30432`，38/38 键全等）。下一步按 [全盘优化工作计划](../project/MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md) 推进 **Wave 2（`T09`/`T10` 媒体库 + `T11` iOS 播放器）**。 [S1/S2 交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-S1-S2-CLOUDSYNC-SFTP-AND-SECURITY.md)

2026-12-02 **Phase 1（`B-01` / `A-P1-08`）与 Phase 2 前序 13 文件批缺陷修复已验证并更新家内三机（`e4ebda50…` / `8a2d5c9f…`；`iPhone 18` 随用户外出）**：在 `iPhone 13` / `iPad A16` 实测 `Audio Station` 复播及双栏歌词基础上，完成 `B-01`（`AudioPlayerMoreMenu` 睡眠定时改为内联 `Section`）、`A-P1-08`（`"player.more_controls"` 无障碍标签）、`T07` 同步顺序与 Plus 校验及 `CloudSyncStore` 部分失败时间戳守卫、`A-P0-02`（iOS/tvOS `Navidrome` 越界守卫）、`A-P0-04`（AudioStation 会话失效与 POST 表单登录、Jellyfin 登出清 `fallbackEndpoints`）、`A-P1-06`（`EmbyLibraryStore.disconnect()` 去锁）、`A-P1-09`（`TVAudioPlayerView` 队列完播自动退出）与 `A-P3-01`（`MediaServiceViews` 动态标题）。最终源码重跑 `NetworkMediaTests` 11/11、`iPhone 17e` 46/46 及真机包双编全过；已保留数据覆装 **iPad A16**（`26.6`，PID `7340`，29 键全等）、**Apple TV 4K**（`27.2`，PID `6423`，19 键全等）与 **iPhone 13**（`16.3.1`，PID `30383`，38 键全等），并在 **iPhone 13** WDA 验证 `audio.player.more_menu` 标签与「睡眠定时」展开/点选「播完当前后停止」出「播完停止」胶囊后还原退出。下一步按 [全盘优化工作计划](../project/MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md) 继续清理 Phase 1 剩余真机验项及 Phase 2 其余审计子项。 [本批交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-PHASE1-V1-AND-FIXES.md)

2026-12-02 **Phase 0（Batch U0）Debug Plus 调试解锁与「流光 / 栈列」三主题实机验真已落地并更新家内三台真机（iPad A16 / iPhone 13 / Apple TV 4K）**：仅 `#if DEBUG` 下为 `EntitlementStore` 与 tvOS `TVPlusView` 补入持久化「调试模式 · 模拟 Plus 会员」开关（Release 零残留），修复 `PlusView` 忽略 `hasPlus` 及 `.commandCenter` 深色模式下左轨白字白底对比度缺陷，重绘三主题预览并统一圆角边线。`iPhone 17e` 30/30 单测及 iOS / tvOS Release 编校全过；签名包 `Nastart.app`（`76d7dd9d…`）与 `NastartTV.app`（`8935bfdc…`）已保留偏好安装并拉起 **iPad A16**（`26.6`，PID `7283`，28 键不变）、**Apple TV 4K**（`27.2`，PID `6383`，18 键不变）与 **iPhone 13**（`16.3.1`，PID `30334`，35 键不变，另经 WDA 实拍确认栈列/流光×浅深色四组效果并通过后恢复原设置）。当前 `iPhone 18` 随用户外出，后续按 [全盘优化工作计划](../project/MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md) 推进 Phase 1 与明日 Codex 协同开发。 [UI 与 U0 交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-CLAUDE-UI-AND-AGENT-OVERHAUL.md)

2026-12-02 **路线 A 第一轮 Claude UI 重塑 + Agent 四步引导已完成全部四台真机实签保留覆盖与实屏拉起验证（已于 `checkpoint/pre-claude-ui-2026-12-02` / `c71da95` 本地封存无损回退点）**：在保留三主题与 T01–T06/音频复播修复前提下完成全端 UI 落地后，基于 `6e2e50f1` 签名打包 `Nastart.app`（`a08b47c8…`）与 `NastartTV.app`（`e51febf5…`），已全部完成保留数据安装、偏好零损失核对、无参正常拉起及实屏截屏确认：**iPad A16**（`26.6`，PID `7261`，28 Nastart 键全等）、**iPhone 13**（`16.3.1`，PID `30288`，35/35 键全等且媒体组含 Jellyfin）、**iPhone 18 Pro Max**（`27.0`，PID `47199`，37 键全等且 `connect.remembered.host` 保持原域名+端口）及 **Apple TV 4K**（`27.2`，PID `6369`，18/18 键全等）。待用户在真机点按定版后推进路线 A 的 T07–T12、T14。 [UI 重塑交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-CLAUDE-UI-AND-AGENT-OVERHAUL.md)

2026-12-02 **音频复播缺陷返工已完成定位修复并交付 Muse 复验**：核实 iPhone 18 `5f5b679a` 在首播留存断点、视频 `stopAudio()` 释放会话后无法复播，核心源于被 `NavigationStack` 遮挡的父视图持有 `.confirmationDialog` 绑定且 `AudioStationTrackCollectionView` 的「播放全部」误经断点确认路径，叠加 `GreenfieldPlaybackPresenter.Coordinator` 音频过渡期 `close()` 丢 `afterClose` 与弹窗收起瞬间抢跑 `present` 的竞态。已在 [AudioStationLibraryView](../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)、[NavidromeLibraryView](../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift) 与 [GreenfieldVideoPlayerView](../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 修复并将双端复播回归纳入 `MiniPlayerTests`（`iPhone 17e` 24/24、`iPad (A16)` 19/19 通过）。待 Muse 重签新包并在 iPhone 18 实测会后释放复播、断点续播与睡眠定时。 [P0-P3 优化交接](../archive/handoffs/2026-12/GEMINI-2026-12-01-UI-BASELINE-P0-P3-FIXES.md)

2026-12-02 **P2 #6 返工已完成诊断修复并交付 Muse 复验**：核实 `caa3a787` 下 13 与 iPad 均为 43 项服务（13 `9+34`，iPad `10+33`），13 上 Jellyfin 已为 `.media` / `.online` / `.recognizedWebUI`，仅因本机历史 `serviceVisibilityOverrides == false` 被隐藏且在纯字母排序下沉于管理页屏外与「其他」抽屉第 13 行以后。已保留显式隐藏契约，新增 `LaunchpadDefaultVisibilityPolicy.sortedHiddenServices`，在「管理启动页服务」置顶展示「已手动隐藏」分区并在抽屉首行与副标题明确标注；`iPhone 17e` 模拟器 22/22 通过。待 Muse 重签复验（打开手动隐藏开关/置顶显示并下拉刷新确认 Jellyfin 稳定留在「媒体」）。 [P0-P3 优化交接](../archive/handoffs/2026-12/GEMINI-2026-12-01-UI-BASELINE-P0-P3-FIXES.md)

2026-12-01 **UI 基线（`528e4eef`）P0–P3 十项优化已完成源码交付与双端模拟器验证**：通过 iPhone 13 崩溃日志 `Nastart-2026-12-01-201648.ips` 定位 P0 Audio Station 单曲/「播放全部」闪退源于 `@EnvironmentObject AppPlaybackHost` 未由 `AppTabRootView` 注入，已统一为 `@Environment(\.appPlaybackHost)` 安全读取并补注 `.environmentObject(playbackHost)`（同步修复 `NavidromeLibraryView`）；完成「我的」第 7 行橙色圆角底板统一、事项页「Agent 配对/存储空间」区分及 Debug 换行、电影详情干净片名优先、iPad 表单/列表 `NastartReadableWidth` 宽屏延展、Launchpad 域登录下 `DSMClient.unverifiedFallbackEndpoint` 保留 Jellyfin、「添加 NAS」快速导入+实时地址预览+折叠高级选项、Audio Station 专辑过滤 `year == 0` 及 Jellyfin 搜索键盘避让。`NetworkMediaTests` 402 项（6 跳过，0 失败）、`iPhone 17e` 16/16 与 `iPad (A16)` 模拟器 32/32 全过；源码已交付用户交由 Muse 重签并做双机实测验收。 [P0-P3 优化交接](../archive/handoffs/2026-12/GEMINI-2026-12-01-UI-BASELINE-P0-P3-FIXES.md)

2026-12-01 **T06 iPad 验收通过、`d92ac07a` iPhone 13 独有三项失败与日历/同日延后语义已完成返工修复**：Muse 实测 `d92ac07a` 在 iPad A16（iPadOS 26.6）全过，而在 iPhone 13（iOS 16.3.1）实跑仍见 T05 旧码，定位为 Xcode 26 默认 `ENABLE_DEBUG_DYLIB = YES` 下 `ios-deploy` 覆盖未替换 `Nastart.debug.dylib`。Gemini 已将工程 `ENABLE_DEBUG_DYLIB` 显式设为 `NO`（回归单主二进制）、`TasksView` Debug 入口改 `Text(verbatim:)`、日历弹窗放宽宽度并实现 `sizeThatFits` 防止周日列被裁切、`snoozeTask` 同日目标延后推至明天同时间且取消静音，并串行化 `reconcile` 对活跃 `schedulingTasks` 的等待；`TaskAutomationTests` 8/8 与 iOS 模拟器 228 项（1 既跳过，0 失败，含 `TaskNotificationTests` 11/11）通过。请 Muse 重签单二进制新包，重点在 iPhone 13 复验三失败与周日点选、在 iPad 复验同日延后明天同时间及日历周日宽度；代码下一步推进 T07。 [T06 返工交接](../archive/handoffs/2026-12/GEMINI-2026-12-01-AUDIT-T06-REWORK-FIXES.md) · [T06 13 验收](../archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T06-IPHONE13.md) · [T06 iPad 验收](../archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T06-IPAD.md)

2026-12-01 **T05 双机真机验收通过（`e5b520b5`），T06（自动检测与通知调度）已完成实现并合入 `/Users/lagransun/workspace/Nastart`**：Muse 在 iPhone 13 / iPad A16 通过 `e5b520b5`（切网/119 无蜂窝窗记未测；小瑕疵「添加 NAS」缺「访问位置」字面标题已在 T06 补齐）。Gemini 已完成 **T06（`A-P1-03` + `A-P1-05` 事项部分）**：阻止 `.unknown` 状态抢跑、断连时不执行自动巡检、LAN 下探活 `primaryDomain`、启用 `certificateUntrusted`、合并同因域名/证书故障、同周期保留 Snooze、修复 `< 48h` 证书提醒与 `TaskDetailView` 静音/时间显示，并消除 `ReminderNotificationScheduler` `schedule` / `reconcile` 权限竞态及取消后迟到通知。`TaskAutomationTests` 8/8、iOS 模拟器 227 项（1 既跳过，0 失败）通过；请 Muse 重签构建并按 B-03 / B-05 验 T06 及「访问位置」标题，代码下一步推进 T07。 [T06 交接详情](../archive/handoffs/2026-12/GEMINI-2026-12-01-AUDIT-T06-AUTO-NOTIFICATIONS.md) · [T05 13 验收](../archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T05-IPHONE13.md) · [T05 iPad 验收](../archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T05-ENDPOINT-BROWSER-IPAD.md)

2026-12-01 Muse 已通过 `2550c2e2` 的 T04 返工双机验收；**T05（DSM 端点隔离迁移、覆盖探活、Tailscale/`accessLocation`、Wi-Fi→蜂窝清过期 LAN、`119` 会话重建、目录截断/误空/搜索与设备诊断真值）已合入 `/Users/lagransun/workspace/Nastart`** 并通过模拟器 33/33 回归。Muse 请基于当前源码重签构建后于 iPhone 13／iPad 验收目录、探活、状态一致与设备诊断（iPhone 18 仅在授权窗口核域名+端口与路线）；代码侧下一步推进 T06。 [T05 交接详情](../archive/handoffs/2026-12/GEMINI-2026-12-01-AUDIT-T05-ENDPOINT-BROWSER.md) · [T04 13 复验](../archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T04-REWORK-IPHONE13.md)

2026-12-01 Muse 已用签名包 `3176c582` 保留覆盖 iPhone 13、iPad A16。T01 回填保护和 T02 已有凭据重开读取通过，真实凭据的关闭记忆提交和写删已跳过，隔离宿主补验 6/6。iPhone 13 本轮无音频播放窗口，B-01 待实点。片尾「从头播放」未回传新包结果，归 T11。 [双机回传与隔离证据](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-AUDIT-T01-T02-DEVICE-ACCEPTANCE.md)

2026-12-01 Muse 在 iPhone 13 包 `0761620a` 验过 B-02 的双页签、延时读数和复位、切轨／重进／跨片持久化。待同一对白比较同步与 ±2 秒录屏、seek 后时序、SRT／ASS、竖屏、PiP 和其余设备。B-03 的日历收起和 60 秒提醒窗口流转通过，60 秒实弹及冷热点击待取证。T11 另核片尾 1:39:26 时重播、字幕选轨关面板和进度条实际 seek。旧包追加验证已结束，未回传新结论。 [旧包验收](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-B02-B03-IPHONE13-ACCEPTANCE.md)

2026-12-01 `PX-08` 与横屏 `PX-09` 已在 `iPhone 13`（`335e34cc`）真机通过，并针对 `PX-10` 延后/提前数值读数在横屏 `y=446` 不可见与误触「关闭字幕」问题完成 `.subtitles` 面板双页签改造（`轨道` | `样式与微调`，横屏 `276pt` 内免滚动直出全项控制与数值读数），并核实 `iPhone 13` 上《功夫》延时已清零无残留。Xcode 26.6 定向 47/47 通过；当轮签名包 `Nastart.app`（`0761620a…` / `ef820310…`）已保留数据覆装 `iPad A16`（27/27，已拉起）、`iPhone 18 Pro Max`（35/35，DSM 域名保持不变，已拉起）与 `iPhone 13`（USB，34/34），后续实测结果见本页最新记录。 [iOS 字幕调优交接](../archive/handoffs/2026-11/CODEX-2026-11-30-IOS-SUBTITLE-TUNING-PX08-09-10.md)

2026-11-30 第 5 件 **G1 已真机验收关闭**，**S1 待用户手指实点确认**：`iPhone 13` 改传 WDA 原生 `doubleTap` 竖屏坐标 `(195,633)` / `(195,211)` 后，媒体库《功夫》右半屏 `+10s`（`04:54→05:29` + `+10s` HUD）与左半屏 `-10s`（`05:29→05:47`）均通过，确认播放器无手势缺口；S1（`AudioPlayerMoreMenu` 嵌套「睡眠定时」子菜单）旧窗口曾停在菜单界面，需重开当前页面后手指实点确认，若打不开则改为顶层 `Section` 内联展开，确认后再一并覆装最新包 `335e34cc…`（含 `F1` 日历自动收起与 `PX-08/09/10`）。

2026-11-30 已完成 iOS / iPadOS 视频字幕样式缩放（`PX-08`）、垂直位置偏移（`PX-09`）与时间延迟微调（`PX-10`）代码实现、单测验证与真机签名打包，并修复 `NonPlaybackPolicyTests` 既有 `MediaRangePolicy` 旧断言：`VideoPlayerInteractionPolicy` 新增 `PlaybackSubtitleAppearanceStore`（4 档缩放 + 归一化垂直位置）、`PlaybackSubtitleLayoutPolicy` 与按视频保存的 `PlaybackSubtitleDelayStore`（`±0.5s`）；`GreenfieldKSPlayerRenderer`、`CJKSubtitleOverlayModel`、`PlaybackSubtitleViewport`、`GreenfieldPiPSubtitleCompositor` 与 `SharedBuiltInPlayerView` `.subtitles` 面板均已打通并在 seek/切轨/PiP 间同步保持。Xcode 26.6 定向 245 项（1 既跳过，0 失败）通过；最新签名包 `Nastart.app`（`335e34cc…` / `3f90e64c…`）已生成，因不抢占 Muse 正在 `iPhone 13` 上的现场验收窗口，本轮未向真机下发覆盖，待 Muse 结束当前复验后安装验收 `PX-08/09/10`（同时待 `iPhone 18 Pro Max` 短接 USB 或唤醒 CoreDevice 后补装）。 [iOS 字幕调优交接](../archive/handoffs/2026-11/CODEX-2026-11-30-IOS-SUBTITLE-TUNING-PX08-09-10.md)

2026-11-30 已完成第 6 号 §B1 F1 跟进小修（新建提醒日历选完日期自动收起）：将 `ReminderCreateView` 的系统 `.compact` `DatePicker` 替换为受控 `Button` + `.popover`（内嵌基于 iOS 16+ `UICalendarView` 的 `ReminderCalendarPopoverPicker` 与 `ReminderDateSelectionHelper`，切换月/年不误关，点选任意日期即写回并收起弹窗），保证下方「提前提醒」步进器立即可点；保留 `0` 天提前 60 秒试触、15 秒调试按钮与通知跳转逻辑不变。`LaunchpadAgentHealthTests` + `TaskNotificationTests` 14/14 通过；最新 `Nastart.app`（`3e01ae3f…` / `c512829d…`）已保留覆盖并拉起 iPad A16（28/28）及经 USB 保留覆盖 iPhone 13（33/33），`iPhone 18 Pro Max`（`unavailable`）待回宅补装，iPhone 13 选日自动收起与 60 秒通知待 Muse 复验。 [F1 日历自动收起交接](../archive/handoffs/2026-11/CODEX-2026-11-30-F1-DATEPICKER-AUTO-COLLAPSE.md)

2026-11-30 已完成第 6 号 §B1 F1（1 分钟/15 秒本地通知送达可测闭环与点击跳转「事项 → 待处理」）：支持新建提醒选择提前 `0` 天（「当天提醒（60 秒后试触）」），并在 `#if DEBUG` 下为「事项 → 自动监测」提供「测试本地通知（15 秒后送达）」入口；同步修复 `NastartAppDelegate` + `AppTabRootView` + `TasksView` 冷/热态点击通知切换至 `.tasks` 及 `.pending`。`LaunchpadAgentHealthTests` + `TaskNotificationTests` 13/13 通过；最新 `Nastart.app`（`63417add…`）已保留覆盖并拉起 iPad A16（28/28）及经 USB 覆盖 iPhone 13（33/33），`iPhone 18 Pro Max`（`unavailable`）待回宅补装，15 秒/60 秒实机弹出与点击跳转待 Muse 验收。 [F1 通知送达交接](../archive/handoffs/2026-11/CODEX-2026-11-30-F1-QUICK-NOTIFICATION-DELIVERY.md)

2026-11-30 已统一并修正 DS918+ 三端存储占用百分比：在 `NetworkMedia` 新增 `DSMStorageMetrics` 统一选取主数据卷 `volume_1`（避免多卷合并 `4.6 TB / 28 TB = 16.24%`）；修正 `AgentSnapshotMerger.merge` 在已有 DSM 存储时不以 Docker 容器 `disk_usage("/")`（`20.05 GB / 469.01 GB = 4.27%`）覆盖主卷；修正 Apple TV `TVTasksView` 误将 `0...100` 百分数按 `0...1` 比例传入的问题。`TaskAutomationTests` 4/4、iOS 定向 13/13 与 `NastartTVTests` 82/82 通过；`Nastart.app`（`6e9f6202…`）已保留覆盖 iPad A16（28/28，更新后实采 `375 GB / 7.0 TB = 5.25%`）与 iPhone 13（33/33），`NastartTV.app`（`0f81e7a2…`）已保留覆盖拉起 Apple TV（18/18），`iPhone 18 Pro Max` 待晚间回宅补装，三端一致展示待 Muse 验收。 [存储指标统一交接](../archive/handoffs/2026-11/CODEX-2026-11-30-STORAGE-METRICS-UNIFICATION.md)

2026-11-30 已完成 §B3 Agent 连接状态翻转与 iPad 未配对 UX 修复：`AgentClient` 增加 2 次瞬态退避重试与私网 HTTP 备用主机兜底；`AppDataStore` 分离 15 秒心跳与完整刷新时间、新增 5 分钟 Agent `/v1/handshake` 活跃保活、2 次瞬态失败防抖及 `runTaskAutoDetection` 忽略 `.stale` 误报，并将「立即运行自动检测」改为先实时探活；`TasksView` / `AgentStatusView` 区分本机单端「未配对（直达 `AgentSetupGuideView`）/ 已连接 / 待刷新 / 未连接」。`LaunchpadAgentHealthTests` + `TaskNotificationTests` 12/12 与 `TaskAutomationTests` 3/3 通过；最新 `Nastart.app`（`572cc654…`）已保留覆盖并拉起 iPad A16（28/28）及经 USB 覆盖 iPhone 13（33/33），`iPhone 18 Pro Max`（外出）待晚间补装，真机巡检与配对体验待 Muse 复验。 [Agent 稳定性与配对交接](../archive/handoffs/2026-11/CODEX-2026-11-30-AGENT-STATE-STABILITY-AND-PAIRING.md)

2026-11-30 已修复第 6 号验收 §B2 F2（「延后 1 天再次提醒」改写目标日期缺陷）：通过 `TaskAutoSnapshotRecord.nextReminderOverrideAt` 与 `TaskItem.nextReminderOverrideAt` 解耦延后提醒日期与 `targetDate`，修正 `AppDataStore.snoozeTask(_:days:now:)` 使未过期提醒保持原目标日期不变、仅推后下次提醒日期并按新周期重新排定系统通知。`TaskAutomationTests` 3/3、`TaskNotificationTests` 3/3 与 `NastartTVTests` 82/82 全过；最新 `Nastart.app`（`7b697d4e…`）已覆盖 iPad A16（28/28，已拉起）与 iPhone 13（USB，33 键），`NastartTV.app`（`acffcf4f…`）已覆盖拉起 Apple TV（18/18）。待 Muse 复验 F2。 [延后日期修复](../archive/handoffs/2026-11/CODEX-2026-11-30-SNOOZE-DATE-FIX.md)

2026-11-30 第 7 号大目标（Apple TV 功能对照）已完成代码集成与在位三机保留部署：新增共享 `TVSubtitlePreferences` / `TVHDRPreferences` / `SidecarSubtitleMatcher`；Apple TV 补齐原生 `TVEmbyView`（账号密码 + API Key）、`TVAccountVault` 端点隔离、`连接管理` 独立 Emby/Plex/Navidrome 入口；Jellyfin 增补「仅看收藏」筛选与详情「收藏 / 标已看」动作（纳入 `MediaDetailFocusMap`）；播放器补全 DSM 同目录外挂旁路字幕自动加载、断点音字幕还原、字幕字号/位置/`±0.5s` 延时与顶栏 HDR 徽标及动态范围策略（停止时清 `preferredDisplayCriteria`）。`NetworkMediaTests` 定向 29/29、`NastartTVTests` 82/82 通过；`NastartTV.app`（`d0fffd68…`）已覆盖并拉起 Apple TV（18/18），`Nastart.app`（`639dbce8…`）已覆盖并拉起 iPad A16（28/28）及 USB 安装 iPhone 13（33 键），iPhone 18 Pro Max 随用户外出待晚间补装。第 6、7 号真机实测与第 8 号暂缓项待接续。 [TV 功能对照交接](../archive/handoffs/2026-11/CODEX-2026-11-30-APPLE-TV-FUNCTION-PARITY.md)

2026-11-30 第 6 号大目标（事项与通知）已完成 iOS、iPadOS 与 tvOS 全端代码集成、单测验证与三机保留安装：`NetworkMedia` 抽入 `TaskReminderPolicy` / `TaskAutoDetectionEngine` / `SyncedTaskWorkspacePayload`（SHA-256 确定性 `stableID` + 30 天 tombstone + 恢复归档）；iOS 重构 `ReminderNotificationScheduler`（授权状态追踪、静音/完成/过期/删除同步清除 pending+delivered、秒级 `<= 120s` 触发）、`NastartAppDelegate` 前台提醒与点击跳转「事项」、`DSMDataSnapshot` 自动巡检与 `TasksView` 交互；Apple TV 新增 `NastartTasks` 同步、旧任务迁移与 `TVDSMClient.statusSnapshot()` 巡检。`NetworkMediaTests` 排除卡住的 redirect 测试后 388 执行/6 跳过/0 失败（`TaskAutomationTests` 3/3），`NastartTVTests` 80/80 通过，iOS `TaskNotificationTests` 2/2 与 `NonPlaybackPolicyTests` 198 执行/1 既跳过/1 既有 `MediaRangePolicy` 失败。`NastartTV.app`（`61bdcc14…`）已覆盖并拉起 Apple TV（18/18）；`Nastart.app`（`dbb6eb65…`）已覆盖并拉起 iPad A16（28/28）及经 USB 安装 iPhone 13（33 键），iPhone 18 Pro Max（`unavailable`）待解锁唤醒补装。真机通知实弹与 Apple TV 功能对照（第 7 号大目标）待续。 [事项与通知交接](../archive/handoffs/2026-11/CODEX-2026-11-30-TASKS-AND-NOTIFICATIONS.md)

2026-11-30 第 5 号大目标（SFTP + FTP/FTPS 闭环）已完成 iOS、iPadOS 与 tvOS 代码实现、单元测试与三机部署：新增 `NetworkMediaTLSAnchorRegistry` 衔接 `CertificatePinStore`，并关闭 `FTPWire` TLS 会话复用以避免二次流连接丢失 `FTPTrustState` 误报 `tlsUnverified`；新增纯 Swift RFC SFTP v3 客户端与 `SFTPMediaResource`（`NetworkMedia` 仍保持零外部远程包依赖），并通过 `NIOSSHSFTPTransport` + `SFTPHostKeyStore`（TOFU SHA-256 确认与变更拒连）在 iOS 与 Apple TV 全端启用 SFTP。`NetworkMediaTests` 386 项（6 跳过，0 失败）、`NastartTVTests` 79/79 通过；`NastartTests` 全量 824 项中 `SFTPTransportTests` 4/4 通过，仅余既有 `NonPlaybackPolicyTests` 1 项与并发下失败但单跑通过的 `PlaybackNextCoreTests` 1 项。`NastartTV.app`（`626df8e6…`）已覆盖并拉起 Apple TV（19/19），`Nastart.app`（`8c5d3b51…`）已覆盖 iPad A16（29/29，已拉起）与 iPhone 18 Pro Max（33/33，锁屏未拉起）；iPhone 13 USB 报 `AMDeviceValidatePairing (0xe800000b)` 待解锁重信后补装，真机 FTPS/SFTP 实测及第 6 号（事项与通知）待续。 [SFTP 与 FTPS 交接](../archive/handoffs/2026-11/CODEX-2026-11-30-SFTP-AND-FTP-CLOSURE.md)

2026-11-30 第 4 号大目标第 3 件（Plex）已完成 iPhone、iPad 与 Apple TV 全端源码落地、单测验证与四机部署：`NetworkMedia` 新增自研 `PlexClient`（`plex.tv` PIN/OAuth、多路线服务器发现、直连验证、分区/剧集浏览、继续观看、Direct Play / HLS 转码、`/:/timeline` 上报与封面拉取），接入 `MediaServiceViews`；iOS 新增 `PlexStore`/`PlexLibraryView`（`AuthenticatedMediaStreamProxy` + HLS 自动回落），tvOS 新增 `TVPlexView`（大屏 PIN 码 + 扫码二维码 + `TVPlaybackSourceAdapter.plex`），双端按站点独立保存 `KeychainStore`/`TVAccountVault` 会话。`NetworkMediaTests` 380 项（6 跳过，0 失败）、`iPhone 17e` 52/52、`Apple TV 4K` 79/79 全过；`NastartTV`（`414acf45…`）已装并拉起 Apple TV（18/18），`Nastart`（`7649b9e4…`）已装 iPad A16（28/28，已拉起）、iPhone 18 Pro Max（32/32，已拉起）与 iPhone 13（33/33）。第 4 号大目标代码侧全部完成、待真机服务联调，下一步按路线推进第 5 号大目标（SFTP + FTP/FTPS 闭环）。 [Plex 交接](../archive/handoffs/2026-11/CODEX-2026-11-30-OTHER-MEDIA-PIECE-03-PLEX.md)

2026-11-30 第 4 号大目标第 2 件（Navidrome / Subsonic + 完整音乐队列）已完成全端接入、单测与四台真机部署。`NetworkMedia` 新增自研 `SubsonicClient`（Subsonic/OpenSubsonic 1.16.1 加盐令牌认证、专辑/艺术家/歌单/搜索、封面、原流与转码）与 `SubsonicMusicQueueStore` 并开放 `MediaServiceDiscovery` 原生入口；`OrderedPlaybackQueue` 与双端播放会话补全 `append`/`insertNext`/`move` 调序及跨会话队列恢复；iOS/iPadOS 与 tvOS 分别新增原生库与 `KeychainStore`/`TVAccountVault` 端点隔离会话。`NetworkMediaTests` 378 项（6 跳过，0 失败）、`iPhone 17e` 48/48、`Apple TV 4K` 79/79 全过；`NastartTV`（`67e1fb42…`）已装并拉起 Apple TV（18/18），`Nastart`（`81ceed54…`）已装 iPad A16（28/28，已拉起）、iPhone 18 Pro Max（32/32，已拉起）与 iPhone 13（33/33）。下一步待真机实测真实 Navidrome 服务并可推进第 4 号第 3 件（Plex）。 [Navidrome 交接](../archive/handoffs/2026-11/CODEX-2026-11-30-OTHER-MEDIA-PIECE-02-NAVIDROME-SUBSONIC.md)

2026-11-29 播放器基础功能第 6 件（睡眠定时）已完成全端落地、单元测试与四台真机安装：在 `NetworkMedia` 新增 `PlaybackSleepTimer`（关闭 / 播完当前后停止 / 15·30·60 分钟倒计时、owner 令牌隔离清理及锁屏清理），并全面接入 iOS 音视频播放页（`AudioPlayerView` / `FolderPlaybackPresentation` / `GreenfieldVideoPlayerView` / `PlayerControlsView`）与 tvOS 音视频播放页（`TVAudioPlayerView` / `TVPlaybackPresentation` / `TVUnifiedPlayback` / `TVPlaybackSession`）。`NetworkMediaTests` 372 项（6 既跳过，0 失败）、`iPhone 17e` 51/51 与 `Apple TV 4K` 78/78 全过；`NastartTV`（`f892a575…`）已装并拉起 Apple TV（18/18），`Nastart`（`a476253f…`）已装并拉起 iPad A16（28/28）与 iPhone 18 Pro Max（31/31），同时保留数据覆盖 iPhone 13（32/32，锁屏待解锁点开）。至此播放器基础功能第 1–6 件全部完成代码集成。 [第 6 件交接](../archive/handoffs/2026-11/CODEX-2026-11-29-PLAYER-BASICS-PIECE-06-SLEEP-TIMER.md)

2026-11-29 NAS 服务自动嗅探与防遗漏展示机制已落地全端并覆盖四台真机。`NetworkMedia` 新增 `ServiceWebUIProber` 负责纯基础设施镜像过滤、Docker 白名单标签解析、32 KB 只读 WebUI `<title>` 嗅探及脱敏指纹格式；同步打通 `nastart_agent.py` 标签采集、`AgentClient`、`DSMClient`（同时补全此前未提交的 `SYNO.AudioStation.Info`、`formEncodedQuery` 与 `fileThumbnail`）及 `TVDSMClient`，并在 iPhone / iPad / Apple TV 启动台底部增加可折叠「其他已发现服务与容器」抽屉与详情页「复制脱敏适配指纹」。Agent 35/35、`NetworkMediaTests` 369/369（6 既跳过）、`Apple TV 4K` 77/77 全过；`iPhone 17e` 定向套件 245/246 通过（含新增嗅探/标签与既缩略图/音频用例，仅 1 项既有 `MediaRangePolicy` 用例失败及 1 既跳过）。最新 `NastartTV`（`c7ab0351…`）已装并拉起 Apple TV（18/18）；最新 `Nastart`（`98065b81…`）已保留数据覆盖 iPad A16（28/28，已拉起）、iPhone 18 Pro Max（31/31，锁屏未拉起）与 iPhone 13（32/32，锁屏未拉起）。解锁两台 iPhone 并复核四端真实 Docker/套件显示后，继续第 6 件（睡眠定时）。 [自动嗅探与防遗漏交接](../archive/handoffs/2026-11/CODEX-2026-11-29-SERVICE-AUTO-SNIFFING-AND-ANTI-OMISSION.md)

2026-11-29 Apple TV 窄弹窗全量修复与 iOS/iPadOS/tvOS 全端 Audio Station（音频直通）接入已完成并覆盖四台真机。tvOS 端长按「文件信息」及排序、待办、服务二维码、网络目录添加/复用等 `.sheet` 已全部改为宽屏 `.fullScreenCover` 并调宽表格信息展示；跨端新增 `AudioStationClient`（显式校验 `SYNO.AudioStation.Info` 权限，提供「音频直通原流 / 转码 MP3 / WAV / 蜂窝自动降级」）及在「存储与媒体」（与 Jellyfin 同级）中的全端入口，支持专辑/文件夹/歌曲/艺术家/播放列表、封面、歌词 JSON 解包与断点续播。`NetworkMediaTests` 17/17、`iPhone 17e` 46/46、`Apple TV 4K` 76/76 全过；`NastartTV`（`16be7fef…`，PID `5090`）与 `Nastart`（`183f8c3f…`）已分别保留数据覆盖 Apple TV（18/18）、iPad A16（28/28）、iPhone 18 Pro Max（31/31）和 iPhone 13（32/32）。真机实操待现场验收，下一步继续第 6 件（睡眠定时）。 [弹窗与 Audio Station 交接](../archive/handoffs/2026-11/CODEX-2026-11-29-TV-SHEETS-AND-AUDIO-STATION.md)

2026-11-29 Apple TV 音频 UI（Spotify / DS audio 风格重构）与四端（iPhone 13 / iPad A16 / iPhone 18 / Apple TV）音频体验同步优化已完成并部署上线。tvOS 新增默认「专辑封面」主视觉舞台、无边框可聚焦选词跳播的歌词页、全宽不挤压底栏与进度条方向键微调，保留此前三档画面比例（`适应/填充/拉伸`）；跨端抽入目录封面图匹配兜底（`AudioFolderArtworkMatcher`）与专辑取色氛围背景（`AudioArtworkPalette`），并为 iPad 宽屏新增封面+歌词双栏分屏、为 iPhone 封面模式新增实时歌词预览胶囊。`iPhone 17e` 46/46 与 `Apple TV 4K` 76/76 单测通过；tvOS `051ee952…` 已装 Apple TV（18 项偏好全等、PID `5072`），iOS `b98fed2b…` 已装 iPad A16（28 项全等）、iPhone 18 Pro Max（31 项全等）与 iPhone 13（32 项全等）并全部拉起。电视端与移动端真机交互效果待现场目视确认，下一步推进第 6 件（睡眠定时，兼顾 iOS 与 tvOS）。 [Apple TV 与四端音频交接](../archive/handoffs/2026-11/CODEX-2026-11-29-TV-AUDIO-AND-PICTURE-ADAPTATION.md)

2026-11-29 播放器基础功能第 5 件（视频手势与画面比例）已完成源码接入、四端签名覆盖与 iPhone 13 真机验收（含修复「填充→拉伸」状态回弹并复验通过）：左右半屏双击 ±10 秒、左滑亮度/右滑系统音量、横滑预览、控制栏防冲突与「适应/填充/拉伸」均已在 iPhone 13 实测通过；iOS 包 `15daf88b…` 已装 iPhone 13 / iPad A16 / iPhone 18（31 项非诊断偏好一致），tvOS 包 `2f4c7e40…` 已装 Apple TV（18 项偏好一致，PID `5019` 正常拉起）。已确认 Apple TV 端尚缺音频页/队列/歌词/断点及三档拉伸适配，后续可按需优先补齐 Apple TV 端适配或推进第 6 件（睡眠定时）。 [第 5 件交接](../archive/handoffs/2026-11/CODEX-2026-11-29-PLAYER-BASICS-PIECE-05-GESTURES-ASPECT.md)

2026-11-29 播放器基础功能第 4 件（音频断点续播）已完成代码接线、44 项模拟器回归及真机包 `2a4b53cf…` 在 iPhone 13 与 iPad A16 的冷重启续播、队列独立保存、从头播放与自然播完清零验收；iPhone 18 Pro Max 已通过本机终端经 Wi-Fi 保留数据安装同包（`ipaSHA256: 6f349be3…`）并正常启动实见 `DS918+` 在线，安装前后 31 项非诊断偏好与 `connect.remembered.host` 一致。下一步推进第 5 件（视频手势与画面比例）。 [第 4 件验收](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-29-PLAYER-BASICS-PIECE-04-ACCEPTANCE.md)

2026-11-29 播放器基础功能第 3 件已完成 F3（迷你条遮挡 Tab Bar 及 `NavigationStack` 底部滚动）修复与双机验收。已改用各 Tab 内 `VStack(spacing: 0)`，iPhone 17e 42 项与 iPad A16 8 项模拟器通过；真机签名 Debug `f2773938…` 已保留数据覆盖 iPhone 13 与 iPad A16，验证跨 Tab、底部滚动、迷你控制、自然结束、视频互斥与控制中心通过。下一步转入第 4 件（音频断点续播）。 [第 3 件验收记录](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-29-PLAYER-BASICS-PIECE-03-ACCEPTANCE.md)

2026-11-29 播放器基础功能第 3 件转 Muse。以当前源码签名并保留数据覆盖 iPhone 13 和 iPad，验迷你条跨 Tab、锁屏、自然及手动切歌、停止和视频互斥。 [本批回执](../archive/handoffs/2026-11/CODEX-2026-11-29-PLAYER-BASICS-PIECE-03-MINI-PLAYER.md)

2026-11-29 Jellyfin F1 定位至 Answer Me 1988 S1E2/S1E3 的 NAS 文件，服务端读 MKV 头失败。恢复健康片源后复验两集出画；可先用健康连续两集独立验剧集切换。 [本批取证](../archive/handoffs/2026-11/CODEX-2026-11-29-JELLYFIN-ANSWER-ME-1988-F1.md)

2026-11-28 文件夹队列第 2 件转 Muse。用当前签名 Debug 逐台覆盖 iPhone 13 与 iPad，验循环、随机、队列管理、VLC/KSPlayer/AVPlayer 实际播放及 Jellyfin 导航。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-PLAYER-BASICS-PIECE-02-LOOP-SHUFFLE-QUEUE.md)

2026-11-28 Muse 在 iPhone 13 验证文件夹队列第 1 件的音频排序、切曲、3 秒规则和队尾停止，控制中心部分通过。iPad 未装，KSPlayer 卡住、AVPlayer 未测、Jellyfin 剧集准备失败。 [第 1 件真机验收](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-28-PLAYER-BASICS-PIECE-01-QUEUE-ACCEPTANCE.md)

2026-11-28 全屏音频页已完成双端模拟器交互回归。后续从优化交接继续核真实 NAS 港版文件、歌词点击后进度、封面切换，并采集旧 iPad 在线失败的请求日志。 [本轮交接](../archive/handoffs/2026-11/CODEX-2026-11-28-AUDIO-PLAYER-OPTIMIZATION.md)

2026-11-28 iPad《晴天》在线歌词接续批已修正触发并加入脱敏日志。旧包真机原故障仍待分辨，Muse 用本批签名包复验 iPad 和 iPhone 13。 [本轮交接](../archive/handoffs/2026-11/CODEX-2026-11-28-IPAD-ONLINE-LYRICS.md)

2026-11-28 DSM 文件浏览器视频缩略图已接本地抽帧。Muse 用最新签名包在 iPhone 13 验 `photo/Private/video/` 的 MP4 出图、返回再进及冷启动缓存、JPG 对照、滚动和断网回落。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-FILE-BROWSER-VIDEO-THUMBNAIL-LOCAL-FALLBACK.md)

2026-11-28 iOS 音乐歌词代码已交。Muse 先用最新签名包在 iPhone 13 验内嵌、在线和同名旁路各一首，并记录实装哈希、实际出声、歌词来源及封面切换。再按可用窗口验 iPhone 18 和 iPad。 [样本与验收](../archive/handoffs/2026-11/CODEX-2026-11-28-MUSIC-LYRICS.md)

2026-11-28 iPhone 13 缩略图验收后补齐 File Station Download URL 的 `+` 编码。Muse 已确认目标目录的 9 个 MP4 的 Thumb 为 404，无加号 MP4 的播放告警仍需逐文件证据。 [前批追查](../archive/handoffs/2026-11/CODEX-2026-11-28-FILE-BROWSER-THUMBNAILS-FOLLOWUP.md)

2026-11-28 DSM 文件列表已接视频和图片缩略图。Muse 用最新包在 iPhone 13 复验有图、断网或无图回落、滚动、排序与文件夹导航，并回归视频播放和图片 QuickLook。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-FILE-BROWSER-THUMBNAILS.md)

2026-11-28 DSM「设备 → 文件」含 `+` 的目录修复已交。GET 与 POST 共用表单编码，五项定向回归通过。Muse 待覆盖 iPhone 13 并复验原目录及普通目录。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-DSM-FOLDER-PLUS-ENCODING.md)

2026-11-28 Agent 接入体验第 3 件已交一行安装、官网产物生成和五品牌 App 向导。由 Muse 发布 Pages，复验干净 Docker、原生 systemd 安装，以及 App 下载、复制、转配对入口。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-AGENT-INSTALL-WIZARD.md)

2026-11-28 Agent 接入体验第 2 件已交 QR 导入与 LAN Bonjour 发现。22 项定向测试、18 个 QR 样本及 iOS Simulator 编译链接通过，待 Muse 对应 NAS 架构构建发布器、保留数据覆盖 iPhone 13/18 并验收。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-AGENT-DISCOVERY-QR.md)

2026-11-28 Muse 已复验 Agent 0.5.1 的 `show-config` Docker 入口，21 项通过。DSM SPK 已构建，NAS 复验待用户安装。 [验收记录](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-28-AGENT-SHOW-CONFIG-ACCEPTANCE.md)

2026-11-27 NAS Agent 0.5.0 多设备配对源码和离线回归已交。Mac Docker 发布受阻，续跑容器验证及原地升级步骤见交接，iPhone 13 原连接及 iPhone 18 新配对待 Muse 验收。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-27-AGENT-050-MULTI-DEVICE.md)

2026-11-27 iPhone 18 首轮拔线后 Device Hub 不可用。Mac Wi-Fi 已启用本地 IPv6，手机已重新插线并在 Available，等待重新拔线复核无线调试和 WDA。 [连通性记录](../archive/handoffs/2026-11/CODEX-2026-11-27-IPHONE18-WIFI-DEBUG.md)

2026-11-26 iOS Emby 源码已接入授权、分页、原流与 HLS 和续播上报，模拟器 arm64 编译链接和 macOS 29 项测试通过。实播与写回待在独立 Mac Emby 环境复验，安装由 Muse 接续。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-26-OTHER-MEDIA-PIECE-01-EMBY.md)

2026-11-25 Agent 第 8 件 DS918+ 已通过官方 Worker 安装并启动 `0.4.0-0008`，HTTPS 200、版本 0.4.0。Container Manager 中 Agent 和代理均运行，最小包不在已安装清单。接续核 iPhone 13 最新 App 后重新配对、对照 TLS 握手指纹并确认启动台。 [验收记录](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-24-AGENT-PIECE-08-ACCEPTANCE.md)

2026-11-24 Agent 第 7 件已交 0.4.0 自动证书。Mac Compose 验证 HTTPS、指纹、到期与密钥权限通过。Docker Hub 发布镜像已核，Muse 接续独立复跑及 iPhone 13 用 HTTPS 重新配对验收。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-24-AGENT-PIECE-07-AUTO-CERT.md)

2026-11-23 Cloud 同步第 5 件已交本地双设备验收套件。iOS 30 项、tvOS 24 项通过，五类 mock 验收齐全。本批代码改动限测试，Muse 接续复跑。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-23-CLOUD-SYNC-PIECE-05-TWO-DEVICE-HARNESS.md)

2026-11-22 Cloud 同步第 4 件已交 iOS 待同步、首次同步和失败文案。Xcode 26.6 iPhone 17e 模拟器构建和 26 项定向测试通过，Muse 接续复跑与指定设备保留数据覆盖验收。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-22-CLOUD-SYNC-PIECE-04-SYNC-STATUS-UI.md)

2026-11-22 Cloud 同步第 3 件已交电视服务显示记录、旧键迁移与双端 DSM 键核对。iOS 18 项、tvOS 23 项定向测试通过，Agent 单独生成的卡片键差异已记录。Muse 接续 mock 复跑与指定设备保留数据覆盖验收。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-22-CLOUD-SYNC-PIECE-03-TV-SERVICES.md)

2026-11-22 Cloud Sync 第 2 件已交 iOS 事项删除与 30 天 tombstone。Xcode 26.6 的模拟器 Debug 构建及 17 项定向测试通过。Muse 接续 mock 复跑和指定设备保留数据覆盖验收。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-22-CLOUD-SYNC-PIECE-02-TASK-TOMBSTONE.md)

2026-11-21 Cloud Sync 第 1 件已接入 iOS 三域记录、独立合并与 v1 标记迁移。Xcode 26.6 的 iOS Debug 模拟器与无签名 iOS Release 构建通过，7 项 mock 和 2 项关联回归通过。待 Muse 按 Debug 包复验。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-21-CLOUD-SYNC-PIECE-01-RECORD-SPLIT.md)

2026-11-21 Muse 确认服务详情三主题信息卡均 1620 pt。另两处窄弹窗「管理显示」「存储与媒体 → 连接管理」已改为 tvOS 整页导航，Xcode 27.2 Build for Testing 通过，18 项离线测试通过。两页可见卡片宽度和返回待 Muse 真机复测。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-21-TV-MANAGEMENT-PAGES-WIDTH.md)

2026-11-21 Muse 真机确认 Jellyfin 通过、Docker homepage 返回通过（其他容器及列表路径仍待测）。按用户要求仅修电视服务详情宽度：显式按视口设宽，宽度探针定位唯一卡片。17:22 Xcode 27.2 Build for Testing 通过，宽度待 Muse 复测。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-21-TV-SERVICE-DETAIL-WIDTH.md)

2026-11-21 用户明确分工：Codex 基于 Muse 的反馈做源码修正和优化，完成代码审查、编译与相关离线测试，必要时使用模拟器。用户通过 Muse 负责安装更新和真机调试验收。电视三项修正已交代码，Xcode 27.2 标准构建和测试目标构建通过，Mac HTTP 测试 5 项通过。电视效果待 Muse 实测。 [代码交接](../archive/handoffs/2026-11/CODEX-2026-11-21-TV-THREE-ISSUES-FIX.md)

2026-11-21 16:56 Xcode 27.2 标准 App 构建及 Build for Testing 均已成功，产出 Apple TV 包和测试描述。当前命令会话签名信任校验失败，本批未安装，三项修后真机验收待续。 [构建记录](../../docs/archive/handoffs/2026-11/CODEX-2026-11-21-TV-THREE-ISSUES-FIX.md)

2026-11-21 电视三问题修正候选：补 Jellyfin 标准 token 头与认证诊断，调整容器导航/焦点及子页宽度。Xcode 27.2 工具链编译链接、UI 测试类型检查通过，5 项 Mac HTTP 夹具测试通过。标准签名包与三项修后电视真机验收仍未完成，当前设备查询超时。 [本轮修正及阻塞](../archive/handoffs/2026-11/CODEX-2026-11-21-TV-THREE-ISSUES-FIX.md)

2026-11-21 用户安排 Codex 主要负责代码优化，拟由 Muse 协助环境排查和真机验收。已整理完整开发状态、设备安装、构建/测试边界与开放项，后续先完成本批 Jellyfin 的有效签名包、覆盖和真机反馈闭环。 [Muse 接续](../archive/handoffs/2026-11/CODEX-TO-MUSE-2026-11-21-DEVELOPMENT-AND-OPEN-ITEMS.md)

2026-11-21 已核本机完整访问配置与当前受管沙箱的实际策略不一致。当前命令无法访问 USB、回环和完整构建所需服务，需客户端重新创建具备相应权限的本地执行会话，继续签名包和安装。 [环境复核](../archive/handoffs/2026-11/CODEX-2026-11-21-JELLYFIN-PLAYBACK-AND-SESSION.md#执行环境原因复核)

2026-11-21 12:54 当前受管会话重新验证签名、USB/WDA、设备列表和完整构建均受阻，本次修复安装数为 0。已更新资源登记，下一执行窗口先完成签名包及目标机身份核对、保留数据覆盖，Muse 随后验收。 [接续记录](../archive/handoffs/2026-11/CODEX-2026-11-21-JELLYFIN-PLAYBACK-AND-SESSION.md#1254-安装接续复核)

2026-11-21 两份 Jellyfin 交接的播放与会话代码已完成并编译链接，离线定向测试通过。待生成有效签名包后由 Muse 核对 iPhone 18 覆盖、13/18 双向读库、iPad/13 S19 的首帧、进度条和异常退出续播，以及电视重登后读库。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-21-JELLYFIN-PLAYBACK-AND-SESSION.md)

2026-11-20 18:21 当前桌面命令会话 USB/回环 EPERM，自动审批策略禁止发起本次只读请求。16:36 Debug 源和哈希复核一致，验签、覆盖及触控均未开始。待确认 Nastart 本地 Codex 对话能否发出单次审批。 [桌面复测](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md#1821-桌面会话复测)

2026-11-20 18:12 用户指定在 Mac 桌面客户端调试。接续用 Codex 的 Nastart 本地项目及 Ask for approval，先单次核 USB 和回环访问，再走上午验证过的兼容 Runner。当前会话尚未切换。 [桌面接续](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md#1812-改用-mac-桌面客户端接续)

2026-11-20 18:02 历史对照已核 11:28 WDA 实际点击和 11:56 Nastart 实播。当前命令会话 USB 套接字和本地端口绑定均被拒，重回可审批的 USB 兼容路线接续。Xcode 直接启动测试错误与最新 App 签名复验分别保留。 [历史对照](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md#1802-历史对照与当前复测)

2026-11-20 17:33 用户暂时断开 iPad，本轮仅 iPhone 13。Xcode 26.6 已核 USB 身份并下载 Nastart 容器。16:36 最新诊断包 `5c51e0fe…` 已核哈希与目标 profile，系统签名验证仍受阻，尚未覆盖原 07:33 包。WDA 启动工具已补只读 USB 预检与 Runner 路径核对；当前命令会话 usbmuxd 拒绝访问，未派发触控或播放。接续先完成包覆盖与真机输入验收。 [单机链路记录](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md)

2026-11-20 16:58 iPad 原生 XCTest 已验证实际触控。其 WDA 曾启动，当前会话到设备 HTTP 端口仍被拒，已停止 WDA 并移除本轮临时验证 Runner。iPhone 13 经 Xcode 26.6 可识别，但 WDA 和标准宿主 XCTest 都在启动前报 `Logic Testing Unavailable`。Nastart 诊断版 Xcode 构建成功，尚未安装，双机同条件实播待验。 [本轮设备记录](../archive/handoffs/2026-11/CODEX-2026-11-20-PLAYBACK-DEVICE-COMPARISON-AND-TV.md)

2026-11-20 新查明 iPhone 13/18 既有备份保存相同 Jellyfin 设备 ID（物理 UDID 不同）；13 当前仍相同。Jellyfin 按账号＋设备 ID 重登撤销旧会话，存在互踢缺陷。今天 13 保存公网会话读库 401，未提交密码；具体撤销操作待服务端日志。S19 设备文件续播有画面但缓冲，采样不完整，窗口已收尾。 [诊断与接续](../archive/handoffs/2026-11/CODEX-2026-11-20-JELLYFIN-DUPLICATE-DEVICE-ID.md)

2026-11-20 11:30 iPhone 13 现装 WDA 已恢复，ready、会话、取图、单次元素点击和 Home 返回均有实际图证。当前源包和有效签名已复核，无重装；Runner/转发已收尾，原有 Nastart 进程保留，全部偏好相等。后续 fresh 开窗后先核原 Wi-Fi 冷启动/Jellyfin 读库，再补既定蜂窝播放待验。 [恢复记录](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-WDA-RESTORED.md)

2026-11-20 Xcode 已实际连接 iPhone 13 原生 USB 并取图。后备 XCTest 配置已指向今早续签 Runner，原配置保留。当前 Codex 命令进程 USB 与回环访问仍受限，自动审批拒绝提权，WDA 未起。 [开发通道记录](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-USB-NATIVE-RECOVERY.md)

2026-11-20 iPhone 13 开发通道仍受权限阻塞，复用现装 WDA 待续。离线工具已补从头与续播的实际首次 HLS 分段请求，历史 S19 续播段 166 / 3 可自动取数，160 项通过。后续保留原 Wi-Fi 读库及 S19 蜂窝起播取证顺序。 [本轮交接](../archive/handoffs/2026-11/CODEX-2026-11-20-HLS-OBSERVED-SEGMENT-REPORT.md)

2026-11-20 10:20 iPhone 13 预检核实 `39299886…` 与 647 个源码输入，当前会话 `usbmuxd` 拒绝访问，系统签名信任链复核也受阻。未开真机窗口。历史 S19 蜂窝从头窗已定位到首段无响应头，设备文件黑屏另有完整分段交付与内部首帧。恢复开发通道后先验原 Wi-Fi 冷启动和 Jellyfin 读库，再做蜂窝实播，分开记录首段供给与实际出画。 [预检与复盘](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-PLAYBACK-PREFLIGHT.md)

2026-11-20 iPhone 13 USB 已覆盖正常 Debug `39299886…` 与 WDA，29 项偏好一致，实际启动台和 WDA ready 均核，App、Runner 与转发已退出。签名北京时间 11-27 07:27 到期。下个播放窗口先 fresh 核包与设备。 [安装记录](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-USB-APP-WDA-INSTALL.md)

2026-11-20 NAS 已归档旧构建队列核完，四批合计核验并移除 1,599 个 Mac 重复副本，回收 85.44 GiB，收尾可用 74.23 GiB。归档只读，原诊断、偏好、Runner 与当前产物保留。 [空间清理](../archive/handoffs/2026-11/CODEX-2026-11-20-NAS-DEBUG-ARCHIVE-LOCAL-CLEANUP.md)

2026-11-20 Xcode 26.6 已验签并排安装，`xcdevice` 经 USB 识别 iPhone 13。下窗可用 26.6 续签，核证后用 USB 覆盖 Nastart。 [工具安装](../archive/handoffs/2026-11/CODEX-2026-11-20-XCODE-26.6-INSTALL.md)

2026-11-20 用户确认 iPhone 18 Pro Max 安装包已更新，本轮优先 iPhone 13。USB 和现有构建源码均已复核，待兼容 Xcode 续签后保留数据覆盖。Apple 账户页待用户处理。 [iPhone 13 接续](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-APP-UPDATE-FOCUS.md)

2026-11-20 iPhone 18 Pro Max 已通过 Wi-Fi 保留数据覆盖安装 Nastart 和 WDA，27 项偏好一致。00:38 无线 WDA ready 且已收尾，待补实际首页、DSM 实际会话。iPhone 13 USB 可达，现有签名未覆盖，兼容 Xcode 下载待用户审阅 Apple 协议。iPad 用户使用中。 [安装记录](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE18-WIRELESS-APP-WDA-INSTALL.md)

2026-11-19 晚更新接续。iPhone 18 Pro Max 无线身份及容器可读，Device Hub 待恢复开发连接后重签。iPhone 13 仍需兼容工具或同团队新 profile。两台手机均未发安装，iPad 用户使用中。 [晚间接续](../archive/handoffs/2026-11/CODEX-2026-11-19-IPHONE13-IPHONE18-INSTALL-FOLLOWUP.md)

2026-11-19 优先收尾当前三机安装任务。iPad 新签名 Nastart `e15ca935…` 及 WDA 已装，开发者信任通过后复验启动。iPhone 13 需兼容 Xcode 或明确覆盖设备的有效描述文件。iPhone 18 Pro Max 回原局域网后恢复无线部署。原播放待验项见下文。 [安装记录](../archive/handoffs/2026-11/CODEX-2026-11-19-APP-WDA-SIGNING-AND-INSTALL.md)

2026-11-14 15:32 iPhone 13 `caa776f8…` 在 4G 从新进程直接恢复公网保存会话，原 Wi-Fi 和资源收尾通过。下一步继续原 T2 蜂窝实播待验项，过期会话恢复期间网络变化的失败保留。 [公网冷启动](../archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-PUBLIC-COLD-RESTORE.md)

2026-11-14 iPhone 13 `caa776f8…` 4G 公网首窗 401、次窗换用已验证的同账号内网会话并读库成功。两窗原 Wi-Fi 和收尾通过。后续核公网会话再次冷启动持久性及网络变化时的稳定性。 [4G 公网复核](../archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-PUBLIC-4G.md)

2026-11-14 iPhone 13 在旧包 WDA 授权登录后保留数据覆盖 `caa776f8…`，冷启动直接读库。内网 200，公网备用项 401。设备已释放，后续优先核公网作为主入口的恢复，App 签名至 11-15 08:30。 [覆盖对照](../archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-OVERLAY-VERIFIED.md)

2026-11-14 11:34 iPhone 13 旧包、新用户名预填，未更新已获内外网 401。新签名 Debug `caa776f8…` 已核，尚未安装。由用户在旧包 App 内重登，随即做同一会话的保留数据覆盖对照。签名至 11-15 08:30。 [覆盖前基线](../archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-OVERLAY-BASELINE.md)

2026-11-14 Jellyfin 保存令牌被拒与新用户名表单提交已区分。公网 401 恢复修正已通过 7 项定向模拟器；待 iPhone 13 同会话覆盖前后成对验证及公网实际读库。App 旧签名 11-15 08:30 到期。 [认证与恢复](../archive/handoffs/2026-11/CODEX-2026-11-14-JELLYFIN-PUBLIC-401-RECOVERY.md)

2026-11-14 已取得 Jellyfin 两天日志。22:12 内外网 401 和 09:29 公网 401 均关联服务端 Invalid token；22:11 同账号发生令牌撤销及重签发。隔离夹具已复现轮换后的旧公网条目阻塞恢复。下一步评审 401 后的同服务器同账号恢复，其余真机继续遵守签名和窗口门槛。 [服务端日志关联](../archive/handoffs/2026-11/CODEX-2026-11-14-JELLYFIN-SERVER-401.md)

2026-11-14 09:29 iPhone 13 原 Wi-Fi 隔夜冷启动，Jellyfin 内网 200 且实见资源库，公网备用项仍 401，设备已释放。需用 Jellyfin 和公网代理日志关联 11-13 22:12 与 11-14 09:29。后续真机窗留意 App 签名 11-15 08:30 到期。 [隔夜读库](../archive/handoffs/2026-11/CODEX-2026-11-14-JELLYFIN-OVERNIGHT-SESSION.md)

2026-11-13 22:22 Jellyfin 重登后一次冷启动读库成功，内网 200、公网备用项 401；此前失败窗两边均为 401，服务端拒绝原因未知。《变形金刚》同一 ISO 已补 19.187 秒续播、正常退出回详情、ISO 资源归零。原 Wi-Fi 和设备收尾已核，长期会话持久性及实际听音待核。 [认证与退出](../archive/handoffs/2026-11/CODEX-2026-11-13-JELLYFIN-SESSION-ISO-EXIT.md)

2026-11-13 22:12 iPhone 13 同一《变形金刚》(2007) ISO 已完成 Jellyfin 从头、跳转及带字幕续播。首播普通退出时 ISO 资源归零，续播窗到期走原生收尾。补验冷启动内网资源库再次 401，恢复记录 `waitingForIdentity` 和 `candidateIneligible`，待查会话恢复及续播普通退出。原 Wi-Fi 和全部自有资源已核。 [双入口对照](../archive/handoffs/2026-11/CODEX-2026-11-13-TRANSFORMERS-ISO-JELLYFIN-COMPARISON.md)

2026-11-13 17:45 iPhone 13 原 Wi-Fi Jellyfin 已重登，日志 `login_succeeded`、`library_loaded stage=completed`，实见资源库和搜索。窗口已释放，本窗未发 ISO 搜索或播放。接续核 Jellyfin 同一份《变形金刚》ISO。 [重登记录](../archive/handoffs/2026-11/CODEX-2026-11-13-JELLYFIN-LAN-RELOGIN.md)

2026-11-13 17:30 iPhone 13 原 Wi-Fi 补《碟中谍5》70.058 秒冷续播实图和中文字幕，内部首帧 7.045 秒；《变形金刚2》UDF ISO 主片出画，正常退出后 ISO 资源归零。Jellyfin 资源库返回 401，尚未搜索 ISO，待用户在 App 内重新登录。原 Wi-Fi 和设备收尾已核。 [补测记录](../archive/handoffs/2026-11/CODEX-2026-11-13-ISO-JELLYFIN-MKV-RESUME.md)

2026-11-13 17:16 两组下载完成，最新包 iPhone 13 内网设备文件验证《变形金刚》ISO UDF 主片、跳转和带中文字幕续播，以及《碟中谍5》MKV / DV P7 原片出画、跳转。两者均普通退出，Wi-Fi 与自有资源收尾已核。下一轮可补 Jellyfin ISO、MKV 续播和现场听音，其他 ISO 已见文件。 [新样本首轮](../archive/handoffs/2026-11/CODEX-2026-11-13-ISO-MISSION-IMPOSSIBLE-SAMPLES.md)

2026-11-13 07:14 iPhone 13 最新包 `c7cf7671…` 受控 W10 复测。手动选轨确实放弃了旧自动降档，原片选轨候选预热后未能对齐接管，出现「无法准备播放」。独立 HLS 降档后来提交并保存 PGS 9，内部首帧 30.045 秒。复算 5 条、0 不符，原 Wi-Fi 及窗口收尾已核。字幕修正有实际预热模拟器回归，仍缺手动候选接管后的真机验证和听音。 [W10 字幕修正与真机](../archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-W10-SUBTITLE-FIX.md)

2026-11-13 07:06 用户要求更新 iPhone 18，USB 保留数据覆盖最新签名 Debug `c7cf7671…` 已完成，28 项偏好完全一致。App 未启动，原 DSM 配置保留，实际会话和实播待验。用户正在下载《变形金刚》ISO，首部就绪后先验设备文件入口。 [安装记录](../archive/handoffs/2026-11/CODEX-2026-11-13-IPHONE18-W10-SUBTITLE-INSTALL.md)

2026-11-13 W10 字幕清空机制已在隔离模拟器复现。预热层首次挂载先选轨 9，异步 URL 初始化后 `track=nil known=true off=true`。先初始化 URL 的对照保留轨 9，明确关闭和同 URL PiP 回挂对照通过。真机当时的内部切换顺序及修后验收仍待。 [字幕隔离验证](../archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-W10-SUBTITLE-SIM.md)

2026-11-13 05:57 W10 已查到旧切轨候选初始定位 16.716 秒、首个视频包 31.173 秒，丢字幕的旧 KSPlayer 存档已报关闭。两次同包重跑均未发手动切轨，自动降档各自提交并保留 PGS 9，其中 10 Mbps 窗有字幕实图。下一次取证集中核预热渲染器接入时的字幕状态，实际听音待核。iPhone 13 已正常退出，原 Wi-Fi 和自有资源收尾已核。 [W10 复核](../archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-W10-FOLLOWUP.md)

2026-11-13 T5 的 W1–W10 换源协调行为均有真机证据。W4/W5/W7 的服务端跳转顺序、W6 的旧集输入保护及 W10 的选轨优先均已核。W10 选轨内部首帧 46.410 秒，其中 38.783 秒在候选首次预览前；随后独立降档请求已带关闭字幕。留待体验复查和现场听音。 [T5 回归结论](../archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-READBACK.md)

2026-11-13 00:44 iPhone 13 原 Wi-Fi 空环境 S19 原片续播核对完成。轨 2 / PGS 9，内核首帧 4.343 秒，第 30 秒实图有简体字幕。此窗自动降档请求仍带 PGS 9，普通退出时取消候选，未验其接管。主屏幕和 Wi-Fi 图标已核，App、Runner、8161、采集归零。 [正常续播回读](../archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-READBACK.md#原-wi-fi-正常续播回读)

2026-11-12 18:17 用户要求更新 iPhone 18，已 USB 保留数据装 T5 签名 Debug `6beee7cb…`。28 项偏好相等，设备窗口释放。该机本窗实际 DSM 会话及实播未验。 [安装记录](../archive/handoffs/2026-11/CODEX-2026-11-12-IPHONE18-T5-INSTALL.md)

2026-11-12 T5 已接线，签名 Debug `6beee7cb…` 已保留数据装到 iPad、iPhone 13。iPad 首窗补到 W6 连点下一集及 W8 本地跳转重试，14:50 原 Wi-Fi 下空启动复核和清理完成。iPhone 13 首窗 Jellyfin 401，用户重登后恢复。 [T5](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T5.md)

2026-11-12 T4 结案，`6E7E223A` 是唯一独立 `explore` 起播，试探系数保持 3.0。T2 冷起播问题已交回，V8 严格配对及 HLS 音轨时序未验。 [T4 与 T5 预检](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T4-T5-PREFLIGHT.md)

2026-11-12 iPhone 13 4G 补 V7 与 V10。《杀死比尔》38.1 Mbps 容量判 fits、音轨要求 HLS 12 Mbps，内部首帧 15.897 s。设备文件 S19 以 22.08 Mbps 探测匹配 10 Mbps verifiedJellyfinHLS，内部首帧 4.619 s，24 秒图黑。原 Wi-Fi 勾选和图标及全部自有资源收尾已核。严格配对 V8、HLS 音轨待补，T4 仅 1 次 explore，未调。 [V7/V10](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-V7-V10.md)

2026-11-12 iPhone 13 4G S19 冷续播 12 Mbps HLS；重启恢复 16 样本、33.6 Mbps 下界触发原片，实际自动降至 10 Mbps，再打开按交付证据直接走 HLS。HLS 前后 15 秒内部恢复 697 / 784 ms。复算 4 条、0 不符，13:43 原 Wi-Fi 和全部自有资源收尾核对通过。V7、V10、HLS 音轨及严格配对 V8 待补。 [4G 续测](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-PLAY.md)

2026-11-12 iPhone 13 经用户授权在 Nastart 内单次重登公网 Jellyfin。4G 同窗 `login_succeeded`，资源库实际载入。正常冷启动仍加载公网资源库，13:28 原 Wi-Fi 已复核并释放本轮窗口。用户本次只要求登录，T2 播放余项未派发。 [重登记录](../archive/handoffs/2026-11/CODEX-2026-11-12-JELLYFIN-PUBLIC-RELOGIN.md)

2026-11-12 用户授权直接操作空闲 iPhone 13。09:04 同签名包切到 4G，公网 Jellyfin 返回 `library_failed httpStatus=401`、`session_rejected stage=library`，实见登录失效，未发播放。原 Wi-Fi 勾选与状态图标双核，09:05 App、Runner、采集及转发归零。接续需用户在有界蜂窝窗口的 App 内完成公网登录。 [4G 复核](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-AUTH.md)

2026-11-12 iPad 同包 S19 内网 SMB 补正常退出、22.285 秒续播与前后 15 秒实图和内部恢复。Trace `8B4F0558` / `8DC91166` 为 `sharedReader`，Reader 53.26 / 56.32 Mbps，续播 16 KB 尾块排队 104 ms、连接读 4 ms，最长卡顿 3.596 秒归连接读取。音轨 1、字幕 8，未与 HTTP 配平。08:56 临时索引及自有窗口已收尾。 [续测](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T3-RESUME.md)

2026-11-12 iPad T3 的 S19 SMB 原画已出画，Trace `5B2DB9A5` Reader 分段 33 个窗口、46.4 Mbps。16 KB 尾部首块 196 ms 中排队 192 ms。设备文件 30 秒无背压 HTTP 六窗中位 68.5 Mbps，30 秒取证黑屏。续播、跳转和轨道配平待补。单影片临时索引已撤，重试前 4 库与 4 连接核相等，文件列表恢复名称升序，08:04 自有窗口归零。用户已授权后续自行 WDA 操作 iPad SMB 来源。 [T3](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T3.md)

2026-11-12 用户确认 NAS 恢复。iPhone 13 在 5G 实际加载公网资源库；S04 无搜索结果，S19 从 688.501 秒续播在播放准备收到 HTTPS 401。复算 1 条、0 不符，未产生 HLS 档位或首帧。07:10 原 Wi-Fi 勾选和图标核对。后续设备文件补查留有未由自动化派发的原画 trace，未验证 V10 已匹配 HLS；收尾见 Wi-Fi 图标，原网络勾选待复核。试探系数未调。用户已授权 Codex 自行用 WDA 点 iPad SMB 来源；已存 SMB 索引没有 S19，T3 用仅包含目标文件的临时本机索引。 [T2](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-RESUME.md) · [T3 预检](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T3-PREFLIGHT.md)

2026-11-12 用户报告 NAS 疑似异常重启，播放验证暂停。iPhone 13 公网登录、S19 4/10 Mbps 选路已核，10 Mbps 从头窗 30 秒未出画，原 Wi-Fi 已恢复。iPhone 18 已于 06:38 通过 USB 保留数据装好签名 Debug `8025285b…`，28 项偏好全等，NAS 暂停期间未启动 App。 [T2](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2.md) · [18 更新](../archive/handoffs/2026-11/CODEX-2026-11-12-IPHONE18-LATEST-INSTALL.md)

2026-11-12 iPhone 13 重启后 WDA 实际操作恢复。Wi-Fi 内网重登成功；5G 公网旧会话库请求 401，V3 停在播放前。App、Runner 和采集已收尾，原 Wi-Fi 已复核。续接公网登录与 iPad T3。 [T2](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2.md)

2026-11-12 用户已授权 WDA 执行 T2 的两次网络切换。iPhone 13 在三次有限预检窗验证 4G 和原 Wi-Fi 恢复，未发出播放。原 Wi-Fi 下打开 Jellyfin 资源库时现有会话 HTTP 401，随后用户授权使用历史登录信息，已找到唯一对应项。USB 和既有配对 Wi-Fi 的 DVT 均在握手断开，WDA 未能再次启动，登录信息未提交，自有转发和采集已释放。续接先恢复开发通道并重登，再由 Codex 续跑 T2。 [T2](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2.md)

2026-11-12 本阶段由 Codex 接手，按 [播放策略真机总交接](../archive/handoffs/2026-11/2026-11-11-1950-CLAUDE-DESIGN-TO-DEVICE-DEBUG.md) 执行。HEAD `8db1cc64` 加开工 122 个变更路径；签名 Debug `8025285b…` 已保留数据装到 13/iPad，App 描述文件至 11-15 08:30:17。iPad 兼容 Runner 经用户授权续签并部署，T1 的 V1/V2 路线与降档规则通过，续播的重复缓冲和候选未提交保留。iPad App、Runner 和转发已释放。iPhone 13 的 Runner 也已按用户授权续签和部署，T2 网络切换以本页最新记录为准。 [T0](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T0.md) · [T1](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T1.md)

2026-11-10 17:50 iPhone 13 在已装签名 Debug `8752a125…`、Wi-Fi 下用现有 WDA 重登 Jellyfin。旧会话读取资源库返回 401，新会话登录成功且资源库实际加载。17:50:41 自有 App、Runner 和转发已收尾，设备交回 Claude。

2026-11-10 12:30 iPhone 13 蜂窝复测后的原 Wi-Fi 已通过现有 WDA 恢复，连接勾选与状态栏图标均已确认。自有 WDA 窗口已收尾，Claude 接续恢复其测试期间修改的 AC3 音轨选择。

2026-11-10 12:05 iPhone 13 按用户要求通过现有 WDA 切回蜂窝。已截图确认 Wi-Fi 关闭和 4G，WDA 与转发已停止，设备交回 Claude。原网络由下一轮蜂窝测试收尾恢复。

2026-11-10 10:22 iPhone 13 蜂窝窗口结束。通过现有 WDA 恢复原 Wi-Fi，系统设置连接勾选及状态栏图标均已复核。Codex 的 WDA 与转发已收尾，设备归还 Claude。

2026-11-10 08:56 iPhone 13 同签名包 `851e1619…`，使用现有 WDA 在 4G 下重登 Jellyfin，登录成功诊断与资源库截图均已确认。未派发播放，08:57 App、Runner 和转发收尾，设备交回 Claude。原 Wi-Fi 恢复仍由后续蜂窝播放窗收尾。

2026-11-10 08:35 iPhone 13 已按用户要求通过现有 WDA 切到蜂窝，系统设置 Wi-Fi 关闭，状态栏实见 4G。旧 Wi-Fi 连接已私存，本轮无媒体播放，Codex 窗口收尾并归还 Claude。进入蜂窝测试前核对现场，结束恢复原 Wi-Fi。

2026-11-10 06:45 后续调试由用户转给 Claude，先读 [完整接续](../archive/handoffs/2026-11/2026-11-10-0645-CODEX-TRANSITION-TO-CLAUDE.md)。iPad 同包 S19：SMB 二次缓冲的 8 个完整一秒窗口仍有 27,999,696 字节入站，三入口同轨重开没做成，优先量 Reader、代理交付与播放器推进。iPhone 18 06:42:57 已 USB 保留数据装 `01a6ec56…`，离线前台及全偏好一致，未连 DSM。两台自有窗口已关闭；13 的同包和 Jellyfin 冷启动恢复证据保留。

2026-11-10 05:14 两台已核同一签名 Debug `01a6ec56…`。iPhone 13 按用户授权重登一次，Jellyfin 恢复，S19 从头原画实图和普通退出，冷启动直接加载三个资源库。iPad SMB 重开从 346.993 秒以 AC3 2 / PGS 9 出画、有字幕、普通退出，实图保留缓冲。临时索引已撤，原 3 库 4 连接一致，所有自有窗口关闭。下轮用同包匹配三入口的读取与缓冲条件，旧会话被拒原因保留历史待查。 [本轮记录](../archive/handoffs/2026-11/CODEX-2026-11-10-IPHONE13-REAUTH-AND-SMB-TRACK.md)

2026-11-10 03:42 13 已保留数据安装最新 `01a6ec56…`。域名库 HTTPS 401 后，已验证的内网端点用该端点自己的已保存会话和标准认证头实际探测仍 401。优先关联服务端认证日志，保持客户端现场。iPad 的专项证据归 `f6b9223f…`，S19 Jellyfin 和设备文件以 346.993 秒及 AC3 2 / PGS 9 实际出画；SMB Reader 206、内部首帧，目标字幕未核，临时索引已撤并逐项复核。后续要核 SMB 菜单目标轨道，再做同轨、同缓存条件的重复。两台 Wi-Fi 和收尾均确认。 [本轮回归](../archive/handoffs/2026-11/CODEX-2026-11-10-JELLYFIN-RECOVERY-HTTP-STATUS.md)

2026-11-09 22:28 最新签名 Debug `b9a6e09b…` 已保留数据装 13/iPad，两台核 Wi-Fi 与空环境。Jellyfin 恢复可验证较早的同账号内网会话，3 项定向通过；13 实机库请求仍 HTTPS 401，同服务器探测先完成，但现有日志不说明内网认证/守卫哪一步停止。先补安全的阶段与响应码，保持原会话。iPad 普通 Jellyfin S19 原画从头实图和字幕，内部首帧 598 ms；13 普通设备文件原画从头实图，内部首帧 879 ms，前后跳内部恢复 1.602/0.457 秒，两张跳转后图为暗场。22:28:23 自有窗口均关闭。HLS 首段探针默认关闭；后续用同供给位置及相同分段做对照，再扩到网络存储，保持同网络统一路线。 [最新回归](../archive/handoffs/2026-11/CODEX-2026-11-09-JELLYFIN-SAME-ACCOUNT-LAN-RECOVERY.md)

2026-11-09 22:16 两台 USB 真机的当前签名 Debug `a827696b…` 已核包并保留数据安装。iPad 用 S19 的 AC3/简体 PGS 测了同档 HLS 接手，开启组第二读端复用同一次请求并交付 606,864 字节；开启/关闭的候选对齐为 10.907/10.529 秒，均有片头与切换后中文字幕。限速夹具对复用首段与普通正文不同，单对不作性能结论。13 普通设备文件从头出画，前进/后退 15 秒内部恢复 2.871/1.887 秒，保留一次可见缓冲；Jellyfin 资源库 HTTPS 401 在播放之前，同账号的私网 HTTP 会话存在且已验证同服务器，未见认证接管。iPad 重新核空环境首页；22:15:59 自有窗口全部关闭。下一步先核 13 恢复策略为何未用同账号内网会话，以及补齐 HLS 首段等条件对照，再按同一网络路线扩展入口。 [真机回归](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-CANDIDATE-SEGMENT-DEVICE.md)

2026-11-09 App 代理内首个合格 HLS 候选分段的同会话重试复用在前一轮模拟器验证中默认关闭。合成 AVPlayer 同条件 6 次读且 12 秒未解码 → 1 次读、2.516 秒对齐；取消、Range、会话与路由隔离已核。真机证据见本页较新的回归。 [模拟器记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-CANDIDATE-SEGMENT-RETRY.md)

2026-11-09 Apple TV 按用户要求暂停。Mac 的匹配 SDK 与首选开发镜像已核，原生开发端点仍无；配对和网络保留。 [暂停前记录](../archive/handoffs/2026-11/CODEX-2026-11-09-APPLE-TV-DEVELOPER-MENU.md)

2026-11-09 已完成本机合成原画断供与候选计时。原画数据恢复后 24–32 毫秒退出缓冲；HLS 清单慢和分段正文慢可区分，2.4 秒正文延迟触发六次同段重试，12 秒内无解码。源站模拟仅首段共享准备时约 2.60 秒解码并对齐；各段持续慢时能解码但仍不能对齐。下一步在 App 代理内验证同路由同分段范围的上游复用、取消隔离和实际连续供给；13 和 iPad 下轮 fresh 核包，18 断开后仍未操作。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-RANGE-AND-HLS-TIMING.md)

2026-11-09 当前真机是 iPhone 13 与接回的 A16 iPad；iPhone 18 断开，本轮不操作。两台已核现有签名 Debug `807b3c7e…`，Wi-Fi 正常启动。S19 设备文件：13 原画缓冲约 8.04 秒后恢复，独立画面和同一触控会话正常退出均确认；iPad 382.253 秒普通冷续播，4.872 秒内部首帧，有画面和中文字幕。20:39:22 全部自有设备窗口关闭。离线 Swift 回放已核 19 次判断、10 个正文窗口：只放宽波动门槛会在恢复与持续低速分歧前发出请求，且距实际缓冲仅 0.728 秒，未采用。下一步用本机可控片源量化低余量时的实际 Range 交付和候选准备耗时，再按最新包及独占规则做三入口同条件复测。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-INDEPENDENT-CAPTURE.md)

2026-11-09 当前用 iPhone 18 与 iPhone 13，不等 iPad。18 19:44 USB 保留数据更新 `807b3c7e…`，原 DSM 域名＋端口已在实际会话核对，19:52 更新触控 Runner 后完成 S19 设备文件原画、前后 15 秒内部恢复和普通退出。13 同包复测内部首帧后供给不足、请求降档，触控随后断开，跳转未发。两台窗口均已关闭。下轮先分离 13 降档/缓冲与触控，18 补正常续播及其他入口。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE18-13-S19-USB.md)

2026-11-09 合成 Matroska 以 14 秒起点完成五窗。延迟 Cues 退场是定位中，目标 Cluster 过慢则定位成功、有首包但无帧提交；两种减轻后均可起播。Mac 上签名 `807b3c7e…` 源包匹配。A16 iPad 尚未接回，真机回归未发出。接回后先 fresh 核包、正常首页/Wi-Fi，做设备文件 S19 346.993 秒同轨回归，以 Range 和退场定位判断卡点。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-MATROSKA-CUES.md)

2026-11-09 合成 MP4 的原流代理和 KSPlayer 五窗完成。索引长延迟时定位未开始；正文重度限速时定位返回成功、有视频包但未接受或提交帧。两窗减轻故障后均推进；工具现单列未推进退场。模拟器、源站及临时源码已收尾。下一窗先用尾部 Cues 合成 Matroska 复核，再捕捉 iPad 真片慢窗的同会话退场阶段。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-PLAYER-RANGE.md)

2026-11-09 iPhone 13 已核 `807b3c7e…`。Jellyfin 正常内网流程在普通退出上报 1709.641 秒后，冷启动在同一实际引擎位置出画，4.288 秒内部首帧；26.313 秒短断点重开未显示。18:29:23 自有 App、Runner、转发均已停。下窗用可解码合成片源隔离 Range 元数据等待与正文限速。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-MATCHED-SMB-AND-RANGE.md)

2026-11-09 iPad 的 SMB 已按同一真实起点 346.993 秒和 AC3 2 / PGS 9 补完定点出画，使用原签名包 `807b3c7e…`。三入口均有同起点同轨证据，缓存未配平。iPad 临时索引已收回。新增本机 Range 定向故障开关。下一窗用可解码合成片源分别放慢小尾段和大尾段，检查播放器初始定位、解码和无推进退场日志，再决定优化点。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-MATCHED-SMB-AND-RANGE.md)

2026-11-09 A16 iPad 已保留数据装当前签名 Debug `807b3c7e…`。S19 三入口通过显式 Debug 定点使用 346.993 秒，均实际出画。设备文件未复现黑屏，同段尾部在黑屏窗和本次分别于 intent 后 7.458 / 0.725 秒交付，发出时刻和 HTTP 正文阶段均有差异。SMB 新临时库默认轨道为 1/8，另两路为 2/9。下一窗先在同一临时库保存 2/9 后再复测。用受控延迟区分前序 Range 与正文供给，并在独占窗口更新核验 13。iPad 18:07:45 收尾，空环境首页及原 3 库 4 连接均核。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-S19-FIXED-START.md)

2026-11-09 iPad 签名 Debug `fe63a311…` 已补 Jellyfin《护戒使者》正常原流的续播、从头、跳转、DTS/AC3/PGS 引擎切换。停止上报与续播同为 350.541 秒，3.073 秒内部首帧，续播实图、中文字幕与轨道选中状态均确认。17:20:16 自有窗口已关闭。三入口实际续播点为 350.541 / 353.666 / 358.072 秒，配对工具现在要求同 trace/plan 的引擎起点。下一窗先固定实际起点，优先重现设备文件黑屏，再分离 Range 供给、定位和解码等待。iPhone 13 已核 USB，可在独立窗口补测。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-S19-JELLYFIN-CONTROLS.md)

2026-11-09 A16 iPad 已核签名 Debug `fe63a311…`。同一 128.8 GB S19 三入口均有内网原流实图。Jellyfin 保留会话并起播。SMB 经共享 Reader 验证续播、重播、跳转、引擎选轨与普通退出。设备文件首窗保存 346.993 秒后重开约 16 秒仍黑屏，邻近复测的实际引擎起点 353.666 秒，内部首帧 2.80 秒且有画面字幕。16:28:57 已收尾，原 3 库 4 连接全等。下一窗先核包与独占，再按引擎实际秒数配对，分开采集 Range 供给、初始定位和解码，并补 Jellyfin 续播、从头和切轨。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-S19-THREE-ENTRY.md)

2026-11-09 [13 的 SMB / WebDAV 回归](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-READER-SMB-WEBDAV.md)已结束。当前源的签名 Debug `fe63a311…` 安装身份重新核实，未重装。既有同一 13.0 GB MKV 两路均走 `sharedReader`、206，实图出画，前进 15 秒恢复，普通退出，库和连接未变。WebDAV 为 Wi-Fi 公网域名分类，未独立证明实际网络对端。下一窗用 iPad 同包串行对照《护戒使者》三入口，现存网络索引无本片，沿已验证方式做单片临时 SMB 索引并回收。配对工具已支持三入口；落点、音字幕、缓存及实际网络等需逐项核对后再比较。

2026-11-09 [网络存储 Reader](../archive/handoffs/2026-11/CODEX-2026-11-09-NETWORK-READER-PROXY.md) 已接 iOS 共享代理；普通路径只用一个 loopback 监听器，原有每窗上限、版本、背压和撤销边界保留。14 项模拟器和 30 项包测试通过，6 项 SMB 外部夹具跳过。签名 Debug `fe63a311…` 已保留数据覆盖 iPad 和 13。iPad 用同一 13.0 GB 内网 MKV 确认 SMB、FTP 均走 `sharedReader`，起播、前进 15 秒、普通退出成立，库索引全等。13 原会话完成 Jellyfin S19 原流短播，记录一次缓冲。两机已收尾。下一窗补 WebDAV 与 13 的 Reader，随后按同一落点对照《护戒使者》三入口的续播、从头、跳转和音字幕。

2026-11-09 [首个 Range 响应接手](../archive/handoffs/2026-11/CODEX-2026-11-09-ORIGINAL-RESPONSE-HANDOFF.md)。同一上游任务可由渲染器接手，iOS Debug 初始原流显式启用，正常/Release 不触发。20 项模拟器定向通过。签名 Debug `a444e8d9…` 保留数据覆盖 iPad/13。iPad S19 设备文件同包实验接手并送达 14,147 字节，无重复首段 GET，内部首帧 906/649 ms；13 的 Jellyfin 无 ETag 仍实际交付 34,441 字节，无重复首段，内部首帧 952/785 ms。两机各两窗实际出画、普通退出及默认复核均收尾。下一步做交替顺序的起播复验，另推进共享代理持有 NetworkMedia ByteReader 的无桥接路径，再按入口和网络配对续播、跳转、音字幕响应。

2026-11-09 10:02 iPad 同包 S19 原流非阻塞预读对照结束。准备阶段发起 32 KiB，原流首个请求仍从 0 开始，任务约 2 ms 后以 0 字节结束，未进入 If-Range 续读。645/712 ms 为两窗内部首帧，无提速结论。临时源码撤回，正常包 `e6408d71…` 已恢复并空环境启动，13 同一正常包，所有窗口已收尾。真实版本前置见下方审计。接续先用夹具实现正式播放采用同一个上游初始 Range 响应，保留表示完整性和取消，再选 13/Pad 及三入口做匹配回归。 [iPad 对照](../archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-ASYNC-PREFIX-AB.md) [两机真实响应核对](../archive/handoffs/2026-11/CODEX-2026-11-09-ORIGINAL-VALIDATOR-AUDIT.md)。

2026-11-09 08:36 13 签名包 `542e9d2f…` 的 S19 内网默认原流窗未自然降档。独立 Debug 12 Mbps HLS 窗完成 AC3 和字幕关闭替换，确认第二候选采用首窗渲染准备耗时加 150 ms，内部对齐 11.60 / 7.70 秒，两窗条件有差异。普通退出与自有设备窗口收尾已核。自然降档配对、显示/听音及预读待续。 [回归记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-HLS-REPLACEMENT-REGRESSION.md)

2026-11-09 08:20 13 已在用户授权下退出返回 401 的旧 Jellyfin 会话并重登。签名 Debug `542e9d2f…` 无重装，新登录与不同 PID 冷启动均载入资源库。当前可接续有限 HLS 对照，旧 401 是历史失败证据，长期会话仍待观察。自有进程和转发已收尾。[回归记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-JELLYFIN-RESUME.md)

2026-11-09 [最新组合包回归](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-JELLYFIN-RESUME.md)。main/8db1cc64 加本地未提交改动，签名 Debug `542e9d2f…` 装 13/Pad，安装偏好全等、默认环境启动。Pad 已有会话冷启动有效，S19 原流续播和从头播放、前后 15 秒、选轨及普通退出成立。13 正确恢复账号后仍 401，设备文件同片续播和前后跳转通过有限窗。两机均无本包 HLS 候选运行证据，计时改动有前一包 7 项定向、恢复策略有本包 6 项定向。下一窗先核 13 认证响应与服务器日志，播放优先补同落点 HLS 分段，ByteReader 和预读仍待。窗口已释放。18 `cef05828…` 已 USB 覆盖后由用户带走。[18 安装](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE18-USB-UPDATE.md)

2026-11-09 [三入口本批](../archive/handoffs/2026-11/CODEX-2026-11-09-SHARED-NETWORK-PLAYBACK.md)已落盘。main/8db1cc64加三个产品文件和一个测试文件dirty，正常签名Debug `892228fffe884f2a…`（主程序540b18ae…）已保留装13/Pad并核正常首页；18未发送新包。五项隔离测试通过。Pad同一S19三入口均实际出画，默认路径wifi/非昂贵/非受限，共享KSPlayer/localRangeProxy；续播轨道保留成立，速度与缓冲详见结构化结果，0新增完整P。13 JF401待用户重登，Pad JF登录有效；SMB临时索引已移除，原3库4连接JSON全等。两机安装偏好同，播放后只诊断/书签变化。04:47:57全部自有App/Runner/转发已停、资源释放。下一窗先fresh身份/源包与独占，再以同落点/音字幕分段看供给/输出恢复；ByteReader、预读0、WAN/弱蜂窝、长时及真实听音/帧时间仍待。下文3ac/97b3等包结论为历史。

2026-11-09 [18 解锁后复查](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE18-UNLOCKED-WIFI-UPDATE.md)。用户已解锁，当前无线身份与配对认证通过，两个地址族的 App 备份及安装查询服务仍断开，原生 RSD 无可用目标。尚未上传或发送安装，待定位服务连接问题。正式包保持 `3ac44312…`，设备窗口已释放。

2026-11-08 [S19 中段对照](../archive/handoffs/2026-11/CODEX-2026-11-08-S19-DEEP-SEEK-AB.md)。13 同落点试验 2.5 秒缓冲门槛后仍二次缓冲且首次恢复更晚，已回退到正式包 `3ac44312…` 并实看首页。iPad 同正式包另一落点约 2.714 秒恢复，随后约 27 秒未再缓冲。下一窗优先定位上游正文供给。18 本轮已认证无线身份，安装前备份服务断开，尚未发送安装，解锁后先 fresh 核对备份。

2026-11-08 用户补充 Jellyfin 当前账号。覆盖安装 Nastart 时保留数据与登录。需要重新登录时，先核对本机 `~/Library/Application Support/Nastart/PrivateHandoff/jellyfin-account.md` 的用户名。

2026-11-08 22:45 Apple TV 新截图对应 PIN 认证成功，Device Hub 配对回执已是 `Disconnected`。Mac 能到同一电视的 AirPlay 和 RemotePairing，两套开发设备查询均无可用目标。主机已有 tvOS DDI 条目。本次未观察到新的 1005。下次对既有配对条目同步采集开发发现与隧道申请。[22:45 现场](../archive/handoffs/2026-11/CODEX-2026-11-08-APPLE-TV-2245-PAIRING.md)。

2026-11-08 S19 [iPad 内网对照](../archive/handoffs/2026-11/CODEX-2026-11-08-S19-IPAD-LAN-COMPARISON.md)。A16 iPad 已保留数据覆盖签名 Debug `3ac44312…`。设备文件对齐开头 200 秒，Pad 记录 0 次缓冲，13 历史窗 1 次。Pad 中段恢复 3.052 秒，SMB/FTP 同片共享代理原流短播与正常退出成立，FTP 记录一次缓冲。已移除两次临时索引，原有 3 库 4 连接等值。NAS 同窗负载、Safari 转码原因、WebDAV 同片、实际 HDR/声音和 iPad 十分钟稳定性仍开放。下方 iPad 尚未更新为前轮记录。

2026-11-08 晚间接续：[《指环王：护戒使者》样本现场](../archive/handoffs/2026-11/CODEX-2026-11-08-LORD-OF-THE-RINGS-PLAYBACK.md)。产品快照 `main/d3dbc9c4` 已推送；签名 Debug `3ac44312…` 已在 13 保留数据覆盖并启动，iPad A16 已重新识别、本轮未安装。13 Wi-Fi 设备文件原流实画成立，50% 定位首次恢复后再次缓冲，十分钟原流观察记录 9 次缓冲。Jellyfin 库返回 401；源 Dolby Vision Profile 7，实际显示输出、声音、iPad 和 NAS 负载对照待验。此前 97b3/BB4D 与断连描述为历史结果。

2026-11-08 用户将《指环王》样本调试交给 Codex。完整 NAS 路径保存在本机私有交接原件，公开的[新样本一节](../archive/handoffs/2026-11/2026-11-08-0130-CLAUDE-TRANSITION-TO-CODEX.md#新样本11-08-1720用户经-radarr-下载)记录了样本边界和待测项。先核 NAS 可用性、样本元数据和目标设备最新包，再串行测起播、跳转、长时、HDR、TrueHD 与 NAS 负载。Safari 的黑屏和约 60% CPU 为用户提供的前序观察，Codex 尚未独立复现。

2026-11-08 Apple TV 已升级至 tvOS 27.2（24K122）。16:18 截图的两次 DeviceKit 5000/-1 均发生在验证码认证前，广播的手动配对 TCP 55747 在 IPv4/IPv6 拒连，16:21 复核仍拒连且同主机 AirPlay 7000 可连。下次重新进入电视配对页后先核对新广播和端口。此前 13:08/13:09 两次配对成功后报开发隧道 1005，13:11 条目转为不可用。独立 Mac 对照暂缓。[升级后日志](../archive/handoffs/2026-11/CODEX-2026-11-08-APPLE-TV-27-2-DEVICE-HUB-LOGS.md)。

回查历史，同一电视 10 月 18 日配对后也报过 1005，10 月 24 日已有可用开发会话并成功安装。此前刷新 Mac 用户级设备服务只恢复过发现，未恢复当时安装能力。成功连接首次出现的触发动作未留证。[历史核对](../development/APPLE-TV-PREPARATION.md)。

2026-11-08 当前包为正常签名 `97b35832…`，源为 main4de732dd+dirty，542项清单 `fae72d6dccea751980dd8708a688a8309edd760e550b60b0680ae19d96660318`。13已fresh保留覆盖并真机FTP短播+短跳转，App/Runner/转发/采集收尾。iPad截至10:12:39不在USB，用户暂不方便接回，仍保留此前bb4d安装证据。源码映射、两阶段测试失败及修正、完整包SHA与私有路径见 [最新阶段](../archive/handoffs/2026-11/CODEX-2026-11-08-NETWORK-SOURCES-SHARED-PROXY-PHASE1.md)。下文bb4d与Range为前批现场，非当前13包。

当前接续为同包iPad安装及真机回归，补13正常退出及协议对照，再接公共ByteReader、可消费预读。TV配对认证已成功，重启后仍缺开发服务。接同一路由器网线后复查仍无开发目标。现有配对保留，下次复现时可同步采集隧道日志及该电视的定向网络流量。iPhone18仍仅按明确请求安装。

2026-11-08 [Jellyfin恢复及TV连接](../archive/handoffs/2026-11/CODEX-2026-11-08-JELLYFIN-LOGIN-AND-APPLE-TV-CONNECTION.md)。13同源bb4d保留安装，用户重登后资源库/搜索/详情恢复，《赌侠》原流短时实际画面由两种截图证实。续播、seek、声音、字幕、普通退出及全程帧时间待验，预读仍0。客厅TV认证配对成功，重启后开发连接仍不可用。30项/114格无新增验收。

最新批次：[Range前置与两机结果](../archive/handoffs/2026-11/CODEX-2026-11-08-RANGE-PREREQUISITE-AND-DEVICE-BASELINE.md)。此前[Claude总接续](../archive/handoffs/2026-11/2026-11-08-0130-CLAUDE-TRANSITION-TO-CODEX.md)、[接收核对](../archive/handoffs/2026-11/CODEX-2026-11-08-TRANSITION-INTAKE.md)、[代理方案审查](../archive/handoffs/2026-11/CODEX-2026-11-08-SHARED-PROXY-PLAN-REVIEW.md)保留归属，后续均由Codex接手；具体余额未知。资源见[登记](../development/AGENT-RESOURCE-STATE.json)。

## 当前源、包与设备

main HEAD4de732dd、继承dirty保持；整批Claude代码接受审查尚待，NetworkMedia/LibSMB2整体未跟踪不可遗漏。本批Codex修改DevicesView的Range边界及PlaybackNextCoreTests，不提交/不改真实index。选定542仓库输入冻结（非外部SDK全量传递清单），正常Debug构建/31核签及22SMB导入绑定过，iOS Release仅编译过。

最终正常包 main `384be2453843e34fa463b6f75f6aa8232c669f87abbf5b6dfdbf6cc40a65fdff`、dylib `bb4defd4dcd424acfe0b7e3c540da8f0869d0d8b52cabec510a2e01e242c7c39`，profile到11-15 08:30:17+08；冻结包和原始证据通过私有指针 `/tmp/nastart-codex-device-resume-path`。旧4744/到期09:08状态已过时，不能继续当当前候选。

13 iPhone14,5/16.3.1/USB与Pad iPad15,7/26.6/wired，均fresh核名/UDID/连接、核签/当前源码后保留数据覆盖同包。首个627c安装13于08:44:17、Pad08:44:46，成功+lookup，安装前后29/20项及全部偏好同；默认无测试环境启动。复用既有有效Runner，无重新部署。

627c基线（不是最终包播放回归）：13正常首页/Wi-Fi和FTP《赌侠》短时实际片头图；Jellyfin401已停止重试，等待用户App内重登。控制条合成触摸两次无变化、seek/普通关闭未验，未判页面缺陷。旧cleanup BrokenPipe，独立fresh原生通道08:55:59精确停，App/Runner0；最终只诊断/续播偏好变化。Pad：正常首页/存储页，FTP/SMB各2292，与旧交接不同；WebDAV未选/待首次整理。未合成点媒体库行，手动入详情未获结果，09:06:37收窗，0播放/App/Runner0/全偏好同。Pad首轮预检finally误停已知App但缺当次画面/偏好备份的工具缺陷已修并留证。

两机自有syslog和8102/8104转发已结束，未知8101不接管。iPhone18仅枚举无操作，用户/Claude08:30报告9a17仅为其归属；未装本批bb4d，仍仅按明确请求安装，不启动/测试。TV无运行窗口。

最终测试文件变化后正常重构建，五个Mach-O哈希改变，已冻结bb4d（私有normal-package-final）。最终542输入清单SHA `4d99ee1bce4cc990497f825e7c866c4834ec9e31634f9e3e8aa08616da196918`，与627c仅测试文件不同；产品源码相同不替代安装核对。13于09:16:53、Pad09:17:26再次fresh保留安装成功及lookup，全部偏好安装时同。最终正常首页两机实看/Wi-Fi，13收窗09:18:31、Pad09:19:38，App/Runner0、自有转发停，最终仅诊断偏好变化。**bb4d没有播放回归；627c FTP画面不能当最新包结果。** 原13控制/JF401与Pad手动入口待验分别保留。

## 验证与下一步

1. Range边界/跨窗等8项、补充5项及1项12次异常交换分批通过；继承夹具3.84秒不足两个2秒采样窗，仅延长测试载荷后5/5通过。一次构建重叠已中断自有补测/实例删除，不接受该结果；失败保留。空416/忽略Range/If-Range后200/206总长度变动均正确拒绝。
2. 前批记录的第一代理接入当时未实现：NetworkLibraryPlayerPresentation注册原流、路由lease/迟到取消、稳定trace/扩展名、桥接上限至少4和诊断测量边界，一起接入后同源正常包重新逐机核验。
3. 前批13控制条输入机制/Jellyfin用户重登、Pad手动入口后FTP/SMB/WebDAV实播待补。不重复猜密码，不以自动化派发等同实际交互。iPad不要合成点network.library.source，包括通过label绕过也不允许。
4. 第二步公共ByteReader路由与可消费共享预读由Codex继续；默认Observing IO不物化导致0字节已定位，Range元数据不是缓存字节。补可靠首帧呈现及网络/读取/解码分段。按实际网络环境统一链路、FTP/SMB限LAN。

NAS业务可只读访问，原文件/目录/配置/VPN不得修改；密码/TMDB令牌由用户App内输入、不读实际Keychain/密码眼睛。TMDB真实API/UI、NAS安全收尾/样本缺口、声音/字幕实际呈现/帧时间/PiP/长时仍待。需求编号仅在唯一总账，30项/114格保持。

## 2026-11-20 晚 – 2026-11-21 早：Jellyfin 大文件播放（iPad + iPhone 13，指环王1）

详见 [PLAYBACK-JELLYFIN-IPAD-IPHONE13-2026-11-20-21.md](PLAYBACK-JELLYFIN-IPAD-IPHONE13-2026-11-20-21.md)。iPad 续播首帧 <8 秒，重测 45 秒实时播放无缓冲；第一遍在 1:50 左右停住 80 秒以上未自恢复，进度条点按 seek 无效，续播点未更新（仍显示 1:00）；过夜 9 小时仅走 88 分钟内容。13 已登录，点海报起播首帧 <5 秒，35 秒窗内 1:04→1:40 无缓冲；详情页“继续观看”/“从头播放”对 WDA 点按无反应且树里找不到，续播点显示 00:00:00 但实际从 ~1:00 起播。给 Codex 的任务：断流恢复、进度保存、进度条 seek、13 详情页按钮、续播点显示一致。
