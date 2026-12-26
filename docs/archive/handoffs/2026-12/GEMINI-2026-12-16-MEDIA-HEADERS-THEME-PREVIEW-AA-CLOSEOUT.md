# 媒体服务详情／连接账号节头与正式主题预览／媒体概览 AA 对比度收口（2026-12-16）

- 日期：2026-12-16
- 工作区：`/Users/lagransun/workspace/Nastart`（保留全部未提交改动，未执行 `git reset` / `clean` / `revert`，未覆装真机，未修改 NAS、账号、凭据、DSM 域名＋端口、证书策略、Agent 配对、Plus 门控/商品、CarPlay 或播放状态机）
- 关联交接：[GEMINI-2026-12-16-JELLYFIN-CONTINUOUS-CANVAS-AND-IPHONE18-SYNC.md](GEMINI-2026-12-16-JELLYFIN-CONTINUOUS-CANVAS-AND-IPHONE18-SYNC.md)

## 一、本批改动内容

1. **剩余列表节头统一至 `NastartSectionHeader40`**
   - [LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift)：将 `fallbackLibrary` 与 `MediaItemDetailView` 中的 `media.service.entry`、`media.library.sections`、`media.item.info`、`media.item.actions` 全部由原 `Text(...)` 升级为 `NastartSectionHeader40(title: ...)`，消除分组头高与内边距不一致。
   - [LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)：将 `DSMConnectionFlowView` 中的 `connect.section.account` 从原 `Text("connect.section.account")` 升级为 `NastartSectionHeader40(title: "connect.section.account")`，使连接表单全部分组头一致。
2. **正式主题预览与媒体概览页 WCAG AA 对比度补全**
   - [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)：将 `LaunchpadThemePreviewScreen`（正式路径 `我的 → 外观 → 主题卡片 → 主题预览` 的 Plus 徽章、描述文案、已启用标签与未解锁提示）及 `commandPreviewMeter` 展开指标标签由 `.foregroundStyle(.secondary)` 升级为 `DeviceInformationStyle.note`。
   - [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)：将 `MediaOverviewTile`（「存储与媒体」目录统计副标题）由 `.foregroundStyle(.secondary)` 升级为 `DeviceInformationStyle.note`。
3. **测试加固与反回归守门**
   - [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)：在 `testP2MigratedViewsKeepContinuousCanvasAndInlineTitleContract` 新增 `ThirdPartyAcknowledgementsView.swift` 对 `.foregroundStyle(.secondary)` 的严格防回退断言。
   - [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)：修复 `testP0NASConnectionAndRecoveryFlow` 在 iPad 横屏大字号下因 `connect.lan.discovery` 提前可见而止步导致 `connect.field.host`（`y=702`）仍落在底部安全区按钮栏背后的概率拦截，在聚焦主机/账号/密码框前均显式避让 `connect.form.submit.frame.minY - 8`。

## 二、全端终版实跑结果（均在最后一次编辑完成后执行）

- **`NetworkMedia` Swift Package**：`swift test --package-path ios/Nastart/Packages/NetworkMedia` —— **470 tests（6 skipped / 0 failed）** ＋ Swift Testing `PlaybackChapterAndEpisodePolicyTests` **4/4 passed**。
- **`iPhone 13` 模拟器（390 pt，保留模拟器钥匙串签名）**
  - 完整 `NastartTests`：**970 executed, 3 pre-existing skipped**（`testDeviceEnvironmentPublicEndpoints`、`testPiPRestoreAndCloseHaveDifferentSessionLifetimes`、`testPiPRetiredControllerCannotStopCurrentPendingRestore`）, **0 failed**；
  - 扩展后 `OfflineMediaUITests` **12/12 passed**（含 `testAcknowledgementListNoticeAndDetailAtAccessibilitySize`、`testBatch2DevicesAndMineRoundTrip`、`testBatch3MediaAndServiceConsistency`、`testFreeUserCanUseStackedThemeWhileGlassDeckAndSyncStayGated`、`testP0DeviceFilesDetailAndReturnPath`、`testP0NASConnectionAndRecoveryFlow`、`testSixScreensPolishConsistencyEdgeStates`、`testStackedLaunchpadResourcesAndAttentionFilter`、`testStackedMineReachesThemePreviewAndReturns`、`testStackedThemePreview`、`testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights`、`testUnifiedTypographyAndCardAlignmentAudit`；`TOP_GAP iPhone13 serviceDetail=16.0, devicesHeader=16.0 h=28.0, mineHeader=16.0 h=28.0, appearance=16.0, playerHeader=16.0 h=28.0`）。
- **`iPad (A16)` 模拟器（横屏 1180×820＋窄窗／AX10）**
  - 定向 `OfflineMediaUITests` **9/9 passed**（`TOP_GAP iPad serviceDetail=16.0, devicesHeader=16.0 h=28.0, mineHeader=16.0 h=28.0, appearance=16.0, playerHeader=16.0 h=28.0`）。
- **`Apple TV 4K (3rd gen)` 模拟器（`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）**
  - `NastartTVTests`：**144/144 passed, 0 failed**；
  - `TVLaunchTests` 核心 3 项（`testOfflineLightVideoServicesReturnToOriginalCards`、`testOfflineMediaFirstLaunchpadResumeAndSourceFocus`、`testStackedSettingsRemoteMovesBetweenColumnsAndReturns`）：**3/3 passed**。
- **双平台通用无签名 `Release` 构建**
  - `generic/platform=iOS`（`CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`；
  - `generic/platform=tvOS`（`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`。

## 三、待真机抽检与独立现场项

- 下次签装并入 Muse 抽检清单（无新阻塞项）：
  1. `Jellyfin` 主页/网格/收藏/搜索/音乐专辑流光顶栏＋片架计数、`我的 → 外观 → 主题预览` 浅暗文字可读性、以及 `LaunchpadMediaLibraryViews` 媒体服务入口节头与 `iPad` 横屏大字号连接/许可/文件细节；
  2. 既有独立现场项：AirPlay MacBook 实声三轮采样、iPad 双 App Split View 拖拽、原生 VoiceOver 实听、手势返回与 Apple TV 实体 Siri Remote 配对回焦。
