# 三主题启动台首页同构、主题预览中性清理、我的页与主题列表顶栏主题化及全 App 行高统一

- 日期：2026-12-16
- 工作区：`/Users/lagransun/workspace/Nastart`（保留全部未提交改动，未执行 `git reset` / `clean` / `revert`，未覆装真机，未修改 NAS、账号、凭据、DSM 域名＋端口、证书策略、Agent 配对、Plus 门控/商品、CarPlay 或播放状态机）
- 承接真机回执：[MUSE-2026-12-16-TYPOGRAPHY-SIDEBAR-VERIFICATION.md](MUSE-2026-12-16-TYPOGRAPHY-SIDEBAR-VERIFICATION.md)（其验收包为 `02:48 a61eafd0…`，已收口该回执所列「发现 1–4」与「不一致 7–8」）

## 一、明确结论：结构基准与高度令牌数值

### 1. 三主题结构基准
- **以清流（`cleanGrid`）已优化结构为唯一标准**：清流（`cleanGrid`）、栈列（`commandCenter`）、流光（`glassDeck`）三套主题在启动台首页全部使用同一套结构与交互流程（[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) `launchpadContent` 统一渲染 `ProductLaunchpad`），仅主题颜色、背景渐变与材质令牌随主题切换；已移除仅服务栈列/流光分支的 `CommandCenterLaunchpad`、`CommandServiceRailRow`、`GlassDeckLaunchpad`、`GlassGroupSection`、`GlassCollapsedGroupRow`、`GlassServiceRow`、`LaunchpadServiceAlerts` 与 `LaunchpadServiceColumns` 布局分叉。
- 统一结构组成：连接摘要卡（`DeviceSummaryPanel`） → 存储与媒体入口（`LaunchpadMediaShortcuts`） → 「服务分组」分组头＋按需叹号按钮（`CleanLaunchpadAttentionHeader`，无告警不显示、`! N` 打开只含需关注条目的分组弹窗） → 收藏/媒体连续分组容器（`NastartGroupedCard`，服务行使用 `36 pt` 图标＋`0.75 pt` 文字左沿对齐内缩分割线＋右对齐色点及次级状态 `NastartStatusLabel`） → 工具与已发现容器（`LaunchpadSecondaryTools`）。

### 2. 全 App 功能行／卡片高度与内边距令牌（[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)）
- `standardRowMinHeight`：`56 pt`（`cardRowMinHeight = 56`，`settingsRowMinHeight = 56`）
  - 配合 `rowIconSize = 36` 与 `cardVerticalInset = 12`（上下共 `24 pt`），标准导航行与列表行实际渲染最小高度为 **`60.0 pt`**（满足 `>= 56 pt` 下限）
- `twoLineRowMinHeight`：`68 pt`（`List` 内 `twoLineRowContentMinHeight = 44`＋上下 `12 pt` → **`68.0 pt`** 最小高度）
- `cardHorizontalInset`：`16 pt`；`cardVerticalInset`：`12 pt`
- `rowIconSize` (`iconBadgeSize` / `informationIconWidth`)：`36 pt`；`rowIconCornerRadius` (`iconBadgeCornerRadius`)：`10 pt`
- `cardRowCornerRadius`：`16 pt`；边框与连续卡片分割线线宽：`0.75 pt`；分割线左侧内缩至文本起始列 `16 + 36 + 12 = 64 pt`（`NastartCardDivider` / `NastartListRowInsets`）
- `sectionHeaderHeight`：`40 pt`（`NastartSectionHeader40`）
- Dynamic Type 约束：所有高度值均为最小值（`minHeight`），在系统辅助大字号（`AccessibilityXL` 等）下随文案折行/右侧值落入第二行自然增高，无截字或叠压。

## 二、本批改动文件清单（含对照 `MUSE-2026-12-16` 补充收口）

1. [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)：
   - 新增行高与内边距令牌（`56 / 68 / 12 / 16 / 36 / 10 / 40`）、`NastartRowDensity`、`NastartStatusLabel`、`NastartGroupedCard`、`NastartCardDivider`；
   - 为 `NastartIconRowLabel`、`NastartIconValueRow`、`NastartPrivacyActionLabel`、`NastartSavedCredentialRow`、`NastartPlayerDefaultsRows` 与 `NastartLaunchpadCardOptionLabel` 统一强制 `36 pt` 图标列、`standardRowContentMinHeight`（`36 pt` → `60 pt`）、`.alignmentGuide(.listRowSeparatorLeading)`（`64 pt`）与 `NastartTextRole`；`NastartHelpTopicLabel` 与 `NastartPrivacyDataRows` 统一 `twoLineRowContentMinHeight`（`44 pt` → `68 pt`）；
   - 为 `NastartAdaptiveMenuRow` 补齐 `LocalizedStringKey` 构造并让 `NastartListSectionStyle` 在三套主题下统一应用 `12 / 16 pt` 内边距；
   - 新增 `NastartNavigationBarAppearanceBridge` 让三主题与亮暗模式渐变/画布顺滑延展到顶部导航栏与 scroll edge 下方；在 `--offline-ui-tabs` 模式下隐藏底部调试横幅以防遮挡 iPhone `TabBar`。
2. [AppTabRootView.swift](../../../../ios/Nastart/Nastart/App/AppTabRootView.swift)：iPad `iPadSidebarPanel` 传入 `boxed: false` 保持侧栏简洁线性图标。
3. [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)：`launchpadContent` 取消主题布局分叉，三主题共用 `ProductLaunchpad`。
4. [LaunchpadSharedViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadSharedViews.swift)：`DeviceSummaryPanel` 收敛为共享 `NastartNavigationRowCard(density: .standard)`＋`NastartRowIcon(symbol: "server.rack")`＋`.rowTitle`＋右对齐 `NastartStatusLabel`＋次级「连接详情 >」。
5. [ServiceCardView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/ServiceCardView.swift)：`ServiceIconView` 对齐至 `AppTheme.rowIconSize`（`36 pt`）与 `rowIconCornerRadius`（`10 pt`）。
6. [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)：清理栈列/流光专属启动台布局分叉并保留 `LaunchpadResourceWarning`；将 `CleanLaunchpadAttentionHeader` 弹窗（`nastartListSection`＋`NastartGroupedCard`）、`ServiceGroupSection`（`NastartGroupedCard`＋`NastartCardDivider`）、`ServiceListRow`、`CollapsedServicePreview`、`LaunchpadMediaShortcuts`、`LaunchpadSecondaryTools` 与 `OtherDiscoveredServicesDrawer` 全量统一至共享令牌。
7. [LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)：将 `ServiceDetailView` 访问地址行升级至 `twoLineRowContentMinHeight`（`68 pt`）、局域网提示与动作行统一 `standardRowContentMinHeight`（`60 pt`）与文字左沿内缩分割线（消 `MUSE-2026-12-16` 44 pt 不一致）。
8. [LaunchpadThemeTaskPreview.swift](../../../../ios/Nastart/Nastart/Features/Mine/LaunchpadThemeTaskPreview.swift)：移除假影视元素与媒体符号，改为中性 `"square.grid.2x2"` / `"doc.text"` 与统一 `36 pt` 图标、`68 pt` 双行样式行。
9. [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)：
   - `MineView`、`LaunchpadThemeGalleryView`、`LaunchpadThemePreviewDetailView` 与 `PlusView` 统一使用 `.nastartPageTheme(continuousCanvas: true)`，彻底消除「我的」与「启动台主题（`shot13_17`）」等页面的纯白顶栏断层；
   - `AppearanceModeRows`（「语言 / 显示模式」）由裸 `Picker`（`35 pt` 内层菜单）重构为 `NastartAdaptiveMenuRow`（`36 pt` 图标、`60 pt` 行高、AX 大字号自动折行第二行）；
   - `LaunchpadThemeGalleryView` iPad 内嵌行升级为 `16 pt` 圆角、`16/12 pt` 内边距、`56 pt` 最小高度；`PlayerSettingsView`（「视频播放」消 `shot13_23` 4 pt 顶部挤压）、`LaunchpadGroupOrderView`、`iCloudSyncSettingsView`、`Privacy` / `Keychain` / `DataExport` / `Help` 全部节头升级为 `NastartSectionHeader40` 并锁定 `standardRowContentMinHeight`；`LaunchpadThemePreviewArtwork` 三套缩略图统一为中性 `unifiedPreview`。
10. [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)：`ReminderWatchRow` 与 `TaskRow`（历史）切换至 `36 pt` 图标、`standardRowContentMinHeight` 与右对齐 `NastartStatusLabel`；`TaskRow`（待处理双行）与 Debug 通知测试行使用 `twoLineRowContentMinHeight`（`68 pt`）。
11. [DeviceStatusViews.swift](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift)：恢复 `agentValueKey` 并统一 `DiagnosisRow` 为右对齐 `NastartStatusLabel` 语义色状态点＋次级字。
12. [zh-Hans Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) 与 [en Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)：清除主题预览中「港湾灯火 / 剧集 · 2 季 / 抵达港湾 / 海边灯塔」（`Harbor Lights`）等假媒体文案，替换为显式标注「示例 / Sample」的中性预览文案。
13. [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)：更新相关断言与主题预览/关注过滤/权益测试，并扩展 `testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights` 覆盖三主题首页同构、四 Tab 与「外观/启动台主题」连续渐变顶栏，以及「启动台 / 服务详情 / 设备 / 事项 / 我的 / 外观菜单 / 播放器音频菜单」在默认与 `AccessibilityXL` 字号下的 `<= 1.0 pt` 行高一致性断言。

## 三、模拟器验证与截图证据

1. **`iPhone 13` 模拟器（390 pt，iOS 26.5）**
   - 完整 `NastartTests`（保留模拟器钥匙串签名）：**968 executed, 3 pre-existing skipped（`NonPlaybackPolicyTests/testDeviceEnvironmentPublicEndpoints`、`PlaybackNextCoreTests/testPiPRestoreAndCloseHaveDifferentSessionLifetimes`、`PlaybackNextCoreTests/testPiPRetiredControllerCannotStopCurrentPendingRestore`）, 0 failed**。
   - 定向 `OfflineMediaUITests` 13 项（`testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights`、`testThemeTaskPreviewUsesSameSeriesAndKeepsSelectedSeason`、`testStackedLaunchpadResourcesAndAttentionFilter`、`testStackedLaunchpadDarkAccessibilityResources`、`testCleanGridCompactLaunchpadOpensAttentionOnDemand`、`testCleanGridTaskHistoryMovesDiagnosticsToDetail`、`testCleanGridAudioSettingsHelpIsOnDemand`、`testStackedThemePreview`、`testFreeUserCanUseStackedThemeWhileGlassDeckAndSyncStayGated`、`testUnifiedTypographyAndCardAlignmentAudit`、`testSixScreensPolishConsistencyEdgeStates`、`testIPadSidebarMigrationAndStatePreservation`、`testBatch2DevicesAndMineRoundTrip`）：**13 passed, 0 failed, 0 skipped**。
   - 已目视核对最新 `iPhone 13` 截图：清流 / 栈列 / 流光首页同构、流光四 Tab/外观/启动台主题连续渐变顶栏（`iso-03a-glass-appearance` / `iso-03b-glass-theme-gallery` / `iso-04a-appearance-menu-rows`）、中性主题预览与 `DSM` 服务详情（`60 pt` 等高＋内缩分割线）。
2. **`iPad (A16)` 模拟器（横屏 1180×820＋窄窗分屏夹具＋AX10，iOS 26.5）**
   - 定向 `OfflineMediaUITests` 6 项（`testIPadSidebarMigrationAndStatePreservation`、`testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights`、`testUnifiedTypographyAndCardAlignmentAudit`、`testFreeUserCanUseStackedThemeWhileGlassDeckAndSyncStayGated`、`testThemeTaskPreviewUsesSameSeriesAndKeepsSelectedSeason`、`testSixScreensPolishConsistencyEdgeStates`）：**6 passed, 0 failed, 0 skipped**。
   - 已目视核对 iPad 横屏三主题启动台、流光「我的 / 外观 / 启动台主题」连续画布＋左侧栏以及清流「外观」菜单行截图。
3. **`Apple TV 4K (3rd gen)` 模拟器（tvOS 27.2）**
   - `NastartTVTests`：**144/144 passed, 0 failed**；
   - `TVLaunchTests`（`testOfflineLightVideoServicesReturnToOriginalCards`、`testStackedSettingsRemoteMovesBetweenColumnsAndReturns`、`testOfflineMediaFirstLaunchpadResumeAndSourceFocus`）：**3/3 passed, 0 failed**。
4. **双平台通用 `Release` 无签名编译**
   - `generic/platform=iOS`（`Release`，`CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`；
   - `generic/platform=tvOS`（`Release`，`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`。
5. **文档与格式检查**
   - 执行 `python3 scripts/check_documentation.py && git diff --check` 确认无死链与格式/空白符错误。

## 四、待 Muse 真机核验项

- 仍保留由 Muse 按真机签装流程保数据覆装各目标终端后复验（针对 `MUSE-2026-12-16` 未关闭项与本批最新修改）：
  1. 三端（**iPhone 13** / **iPhone 18 Pro Max**（补现场 UI 采图与 TabBar）/ **iPad A16**）切换清流、栈列、流光三主题启动台首页：确认结构、NAS 名称常规字重、右对齐状态与 `! N` 关注弹窗一致；
  2. 流光与三主题下的 **我的 → 外观（语言/显示模式 `60 pt` 菜单行）→ 启动台主题（连续顶栏 `shot13_17`）→ 主题预览（中性示例无「港湾灯火」）→ 播放器（「视频播放」节头 `NastartSectionHeader40` `shot13_23`）→ DSM 服务详情（`60 pt` 行高）**：核对无纯白顶栏断层、行高统一及节头顶距；
  3. 切换系统动态字号至 `AccessibilityXL`/`AX5`：确认末行可达、无截字叠压；
  4. 并入前序待现场项：iPad 真机系统双 App 分屏拖动、原生 VoiceOver 焦点与实听、Apple TV 实体 Siri Remote 与真实 NAS 告警回程。
