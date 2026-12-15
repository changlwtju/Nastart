# 2026-12-15 三端界面一致性 Batch 3：影音库、音乐库与服务管理详情（iPhone / iPad / Apple TV）

## 范围与目标

在保持已有真机部署回执（[Batch 2 部署回执](MUSE-2026-12-15-UI-CONSISTENCY-BATCH2-DEVICE-DEPLOY.md)）与 P0/P1/Batch 2 成果不重测、不动真机/NAS/账号/端点/证书/配对/Plus 门控/CarPlay/TV Release 签名门槛及播放状态机的前提下，完成 [三端审计清单](../../../design/CLAUDE-THREE-PLATFORM-P1-AUDIT.md) 所列 **Batch 3**：覆盖三端影音库（Emby / Plex / 直连媒体设置）、音乐库（Navidrome / Audio Station 分类·歌手·专辑·歌单·收藏·最近播放）、启动台服务管理/详情弹窗与共享外置播放器选择表单，仅迁移界面画布、顶距与说明对比度。

**三端统一落点（保留各自布局与交互分工）**：
- **画布统一（`continuousCanvas: true`）**：消除 `commandCenter` 在页面顶部附加的主题色渐变色带，确保浅色/深色下顶栏下方、组内与滚动余白为连续画布；保留 `glassDeck` 质感与启动台海报墙特化表面。
- **页首节奏与说明对比度**：iPhone / iPad 普通列表子页统一接入 `AppTheme.inlineContentSpacing`（`16 pt`）与 `DeviceInformationStyle.note`；Apple TV 音视频列表与详情说明接入 `TVTheme.note` 与 `tvPageTheme(continuousCanvas: true)`，保持电视焦点高亮与 Back 回焦。
- **不改项**：`LaunchpadConnectionViews`、`FileBrowserView`、`NASConnectionWelcomeView`、`Plus/Appearance/ThirdPartyAcknowledgements`、启动台海报墙、`TVMediaDetailOfflineScene` 以及播放控制主控与状态机均保持原状。

---

## 本批源码改动

### iPhone / iPad (`ios/Nastart`)
- [EmbyLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)：列表根目录、筛选空态、错误与提示文案切入 `continuousCanvas: true` 与 `DeviceInformationStyle.note`。
- [PlexLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/PlexLibraryView.swift)：库列表、分区详情、错误/空态文案切入 `continuousCanvas: true` 与 `DeviceInformationStyle.note`。
- [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)：分类首页、歌手页、专辑页、歌单页、收藏与最近播放切入 `.nastartStackedPageList(continuousCanvas: true, topMargin: AppTheme.inlineContentSpacing)`（含 `.nastartListTopMargin()`）与 `DeviceInformationStyle.note`。
- [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)：库首页、合集页、分类页、我喜欢、最近播放切入 `continuousCanvas: true`、`topMargin: AppTheme.inlineContentSpacing` 与 `DeviceInformationStyle.note`。
- [LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift)、[LaunchpadDirectMediaSetupView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadDirectMediaSetupView.swift)：通用媒体入口、库配置及直连设置页切入 `continuousCanvas: true`、`16 pt` 内联顶距与 `DeviceInformationStyle.note`。
- [LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)、[LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift) (`LaunchpadMediaDestinations`)、[GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) (`SharedPlaybackExternalPicker`)：启动台服务搜索/详情/管理服务弹层、媒体目录与外置播放器选择页切入 `continuousCanvas: true`、`topMargin: AppTheme.inlineContentSpacing` 与 `DeviceInformationStyle.note`。
- [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)：新增 `testBatch3MediaAndServiceConsistency`，覆盖启动台搜索→服务详情→返回→管理服务，及浅色标准/深色 `AccessibilityXL` 下 Navidrome 分类→歌手→专辑→返回前原行锚点。

### Apple TV (`tvos/NastartTV`)
- [TVEmbyView.swift](../../../../tvos/NastartTV/Sources/TVEmbyView.swift)、[TVPlexView.swift](../../../../tvos/NastartTV/Sources/TVPlexView.swift)：影视服务目录与媒体详情切入 `.tvPageTheme(continuousCanvas: true)`，保留卡片焦点与 Back 回原卡。
- [TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift)、[TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)：音乐分类、歌单、歌手与专辑页切入 `.tvPageTheme(continuousCanvas: true)` 与 `TVTheme.note`。
- [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)、[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)、[TVTaskViews.swift](../../../../tvos/NastartTV/Sources/TVTaskViews.swift)：影音入口枢纽与直连/服务关联页切入 `.tvPageTheme(continuousCanvas: true)`，不改启动台与播放器控制。
- [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift)：新增 `testBatch3TVMediaConsistency`，采集 `TVVideoServicesView`→Emby 目录→Emby 详情→返回、`TVNavidromeView` 歌单列表→歌单详情→返回同数据前后图。

---

## 同数据 BEFORE / AFTER 对比与最终离线复验（全部在最终源码编辑后执行）

1. **视觉 BEFORE / AFTER 对照**（同合成数据、同视口；`b3_*_before.png` vs `b3_*_after.png`，共 17 对 PNG）：
   - `iPad A16` 浅色标准字号（启动台搜索→服务详情 / 管理服务）：消除顶部粉红渐变色带，组块内文字基线与返回按钮/完成键行为保持一致。
   - `iPad A16` 深色 `AccessibilityXL`（Navidrome 分类→歌手→专辑→返回歌手）：消除顶部棕褐渐变色带，`1 张专辑` 与 `2024 · 2 首` 说明改用高对比语义色，返回保持选中行可见；`NavigationSplitView` 大字号标题与分段条排布同改前保持不变。
   - `Apple TV 4K`（影音服务列表→Emby / Navidrome 歌单→详情→返回）：顶部暖棕渐变收敛为连续深炭画布，焦点白框与十尺说明对比度保持清晰。
2. **`iPhone 13` 模拟器 (`FB419079-E9C7-40A0-97D9-7F884CED5777`)**：
   - 定向 UI：`OfflineMediaUITests` `7/7` 通过（`0` 失败，`243.287 s`，含 `testBatch3MediaAndServiceConsistency`、`testStackedLaunchpadServiceSheetsAndSearchSubpages`、`testStackedNavidromePlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow`、`testStackedAudioPlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow`、`testStackedAlbumKeepsCoverActionsAndReturnsToCatalog`、`testStackedSeriesPathFromLibraryToSeasonAndBack`、`testBatch2DevicesAndMineRoundTrip`）。
   - 单元测试：`NonPlaybackPolicyTests`（`201` 项，含 `1` 既有跳过 `testDeviceEnvironmentPublicEndpoints`）＋ `TaskNotificationTests`（`11` 项）共 `212` 项，`1` 跳过、`0` 失败（`5.677 s`）。
3. **`iPad A16` 模拟器 (`E34E8DD8-0C53-4D24-BB2A-E896E7366544`)**：
   - 说明：`E34E8DD8` 首次运行因 SpringBoard 旋转状态未触发横→竖切换导致 `testStackedAudioPlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow` 失败；在备用 `iPad A16`（`C4B7761A`，`1/1` `26.165 s`）复核旋转正常并通过后，重启 `E34E8DD8` 完整复跑 `OfflineMediaUITests` `6/6` 全部通过（`0` 失败，`160.769 s`，含横→竖收栏与 `b3_after` 截图导出核验）。
4. **`Apple TV 4K` 模拟器 (`52498E46-CF40-46DA-BDE2-1BF10826D7ED`，未加 `CODE_SIGNING_ALLOWED=NO` 以保留 Keychain 权限)**：
   - 单元测试：`NastartTVTests` `142/142` 通过（`0` 失败，`37.958 s`）。
   - 定向 UI：`NastartTVUITests/TVLaunchTests` `6/6` 通过（`0` 失败，`184.907 s`，含 `testBatch3TVMediaConsistency`、`testOfflineStackedVideoServicesReturnToOriginalCards`、`testStackedNavidromePlaylistAndArtistSplitRemoteNavigation`、`testStackedAlbumRemoteMovesToTracksAndReturnsToPoster`、`testOfflineStackedSeriesPathSwitchesSeasonAndRestoresOriginalPosterFocus`、`testBatch2TVDevicesAndMineRoundTrip`）。
5. **通用无签名构建 (`ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`)**：
   - `generic/platform=iOS`：`Debug` `BUILD SUCCEEDED`；`Release` `BUILD SUCCEEDED`。
   - `generic/platform=tvOS`：`Debug` `BUILD SUCCEEDED`；`Release` `BUILD SUCCEEDED`。

---

## 未验项与后续工作

- **真机现场待 Muse 验收**（模拟器不替代下列真实环境）：
  1. iPhone / iPad 原生 **VoiceOver** 在启动台服务管理、Navidrome / Audio Station、Emby / Plex 与外置播放器选择器的朗读顺序与返回焦点。
  2. iPad 真实双 App **Split View** 分屏窄宽切换下媒体库双栏→单栏收起、选中项及滚动位置保持。
  3. 真实授权库（Emby / Plex / Navidrome / Audio Station / SMB）下服务搜索与音频合集列表连续画布及返回定位（不重跑已通过播放画质/字幕/片头尾项）。
  4. Apple TV 实体 **Siri Remote** 方向键/Select/Back 核查 `TVVideoServicesView`→Emby→Back、`TVNavidromeView` 歌单→详情→Back 及十尺距离对比度；按需再单列真机安装更新。
- **代码侧下一阶段（P2）**：抽取共享主题画布/内联顶距/说明对比度的轻量校验防回归，继续全站长标题截断与辅助字号边界审计（不改播放引擎、Plus 门控或网络凭据逻辑）。
