# `(e)` 第四轮真机闭环登记与连接／许可／文件连续画布收口（2026-12-16）

- 日期：2026-12-16
- 工作区：`/Users/lagransun/workspace/Nastart`（保留全部未提交改动，未执行 `git reset` / `clean` / `revert`，未覆装真机，未修改 NAS、账号、凭据、DSM 域名＋端口、证书策略、Agent 配对、Plus 门控/商品、CarPlay 或播放状态机）
- 关联文档：
  - [MUSE-2026-12-16-TOP-SPACING-RECHECK-3.md](MUSE-2026-12-16-TOP-SPACING-RECHECK-3.md)（第四轮真机实测回执，包 `30498f7b…`）
  - [GEMINI-2026-12-16-HEADER-GLYPH-TOP-TRIM.md](GEMINI-2026-12-16-HEADER-GLYPH-TOP-TRIM.md)（削顶偏实现与 V3 截图核对）

## 一、`(e)` 真机全项收敛（同步 Muse 第四轮回执 `30498f7b…`）

- Muse 基于签名 Debug `30498f7b…`（iOS 描述文件 `b3ec9d48…`，13 USB `ios-deploy` / iPad USB `devicectl` 保数据覆装、偏好非诊断键 0 改动）完成第四轮像素量测与 `AXL` 抽检：
  - 五页（`设备`、`我的`、`我的 → 播放器设置`、`设备 → 网络`、`开发诊断`）`Section 0`：帧高均 **30 pt**（`26–34 pt` ✓）、`frame gap 16.0 pt`（✓）、行盒顶偏 **13 为 `0.33–0.67 pt` / iPad 为 `1.50–2.00 pt`**（`≤ 2 pt` ✓）、字形净空 **13 为 `16.33–16.67 pt` / iPad 为 `17.50–18.00 pt`**（`14–18 pt` ✓）、跨机差 **`0.83–1.33 pt`**（`≤ 3 pt` ✓），默认字号完整无裁切、次级节头视觉间隔 `28.7–47.5 pt` 无粘连。
  - `AXL` 大字号（系统更大字体开关 `1`、滑杆 `100%`，行高探针 `13 131 pt` / `iPad 130 pt`）：`设备`与`播放器`首节头帧高 `30 → 59 pt`，字形帧内完整无裁切、零叠压、截断标签 `0`，测试后恢复默认字号。
  - 至此，**`(e)` 子页顶距双残差全部真机收敛**。`30498f7b…` 构建后仅 `LaunchpadConnectionViews.swift`、`ThirdPartyAcknowledgementsView.swift`、`DevicesView.swift` 及 `OfflineMediaUITests.swift` 有后续收尾改动，未修改 `AppTheme.swift` 与五量测页的节头实现。

## 二、剩余非连续子页清零与 iPad 横屏大字号连接表单修复

在确认全工程仅存少量旧样式调用后，完成以下收口，使 `ios/Nastart/Nastart/` 下 `nastartStackedPageList` 只保留在 [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) 定义处：

1. **[LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)**
   - 将 `ManualServiceEditorView`、`DSMConnectionFlowView`、`LANDiscoveryView`、`AgentSetupGuideView` 与 `MobileSSHAgentInstallerView` 切换为 `.nastartInlineStackedPageList()`，将 `AgentInstallWizard` 切换为 `.nastartPageTheme(continuousCanvas: true)`；将 `connect.section.quick_import`、`connect.scan.results`、`agent.ssh.connection.section` 等首节头升级为 `NastartSectionHeader40(isFirstSection: true)`（次节头同步接入 `NastartSectionHeader40`），并将提示文案纳入 `.nastartTextRole(.helperStatus)`。
   - **修复 iPad 横屏大字号连接失败底部横幅过高**：`DSMConnectionFlowView` 新增 `@Environment(\.horizontalSizeClass)`，拆出共享 `inlineErrorMessageBody`、`inlineErrorScrollableBody(maxHeight:)`（使用 `ViewThatFits(in: .vertical)` 使短错误贴合实际内容高度、仅超限时启用内部滚动，避免原 `ScrollView.frame(maxHeight: 132)` 贪婪占高）与 `inlineRetryButton(fullWidth:)`（常规宽屏/iPad 在大字号下改用横向并行布局，节省单独一行 `44 pt` 高度；紧凑屏仍保持纵排全宽 `44 pt` 热区）。
2. **[ThirdPartyAcknowledgementsView.swift](../../../../ios/Nastart/Nastart/Features/Mine/ThirdPartyAcknowledgementsView.swift)**
   - 切入 `.nastartInlineStackedPageList()` 与详页 `.nastartPageTheme(continuousCanvas: true)`，列表组头改用 `NastartSectionHeader40`，本地说明及元数据弱化文升级为 `DeviceInformationStyle.note`，并拆出 `groupSection(for:in:)` 与 `dependencyRow(for:group:in:)`。
3. **[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)**
   - `FileBrowserView` 切换至 `.nastartPageTheme(continuousCanvas: true)`；`FileDetailView` 切入 `.nastartInlineStackedPageList()` 且 `devices.files.actions` 分组头升级为 `NastartSectionHeader40`。
4. **[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)**
   - 新增 `testAcknowledgementListNoticeAndDetailAtAccessibilitySize`（覆盖 `我的 → 第三方许可 → 详情 → 返回` 在 `AccessibilityXL` 下的连续布局、说明可读与回程）。
   - 在 `testP0NASConnectionAndRecoveryFlow` 中，返回 `"连接 NAS"` 后等待 `connect.lan.discovery` 就绪并抽出 `swipeFormSafely(up:)`（通过 `resolveFormContainer()` 兼容 `CollectionView`/`Table`/`ScrollView`，向上拖拽避开底部 `.safeAreaInset(edge: .bottom)` 错误与主 CTA 栏，向下拖拽避开顶部 Sheet 下拉关闭热区），修复原测试误触底部栏/下拉关闭导致的两端间歇失败。

## 三、终版全端回归结果（全部在最后一次编辑 `OfflineMediaUITests.swift` 后实跑）

1. **`iPhone 13` 模拟器（390 pt，保留模拟器钥匙串签名）**
   - `NastartTests`：**970 executed, 3 pre-existing skipped**（`testDeviceEnvironmentPublicEndpoints`、`testPiPRestoreAndCloseHaveDifferentSessionLifetimes`、`testPiPRetiredControllerCannotStopCurrentPendingRestore`）, **0 failed**。
   - 定向 `OfflineMediaUITests` 8 项（`testAcknowledgementListNoticeAndDetailAtAccessibilitySize`、`testBatch2DevicesAndMineRoundTrip`、`testFreeUserCanUseStackedThemeWhileGlassDeckAndSyncStayGated`、`testP0DeviceFilesDetailAndReturnPath`、`testP0NASConnectionAndRecoveryFlow`、`testSixScreensPolishConsistencyEdgeStates`、`testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights`、`testUnifiedTypographyAndCardAlignmentAudit`）：**8 passed, 0 failed, 0 skipped**（`TOP_GAP iPhone13 serviceDetail=16.0, devicesHeader=16.0 h=28.0, mineHeader=16.0 h=28.0, appearance=16.0, playerHeader=16.0 h=28.0`）。
2. **`iPad (A16)` 模拟器（横屏 1180×820＋窄窗／AX10）**
   - 定向 `OfflineMediaUITests` 7 项（`testAcknowledgementListNoticeAndDetailAtAccessibilitySize`、`testBatch2DevicesAndMineRoundTrip`、`testIPadSidebarMigrationAndStatePreservation`、`testP0NASConnectionAndRecoveryFlow`、`testSixScreensPolishConsistencyEdgeStates`、`testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights`、`testUnifiedTypographyAndCardAlignmentAudit`）：**7 passed, 0 failed, 0 skipped**（`TOP_GAP iPad serviceDetail=16.0, devicesHeader=16.0 h=28.0, mineHeader=16.0 h=28.0, appearance=16.0, playerHeader=16.0 h=28.0`）。
3. **`Apple TV 4K (3rd gen)` 模拟器（`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）**
   - `NastartTVTests`：**144 executed, 0 failed**。
   - `TVLaunchTests`：本次复核关注 3 项（`testOfflineLightVideoServicesReturnToOriginalCards`、`testOfflineMediaFirstLaunchpadResumeAndSourceFocus`、`testStackedSettingsRemoteMovesBetweenColumnsAndReturns`）**3/3 passed**（注：同一未过滤全跑还执行了 `TVLaunchTests` 共 104 项，其中 44 项既有多版兼容/探针旧用例如 `testSubpageWidthProbe` 失败）。
4. **双平台通用无签名 `Release` 构建**
   - `generic/platform=iOS` `Release`（`CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`；
   - `generic/platform=tvOS` `Release`（`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`。

## 四、剩余待真机验证项

- `(e)` 子页顶距、`16 pt` 外沿与行高令牌在 `13`/`iPad` 均已真机收敛，无需重跑。
- Muse 后续可按需在用户窗口跟进：
  1. 用最新完整工作树（含 `LaunchpadConnectionViews` / `ThirdPartyAcknowledgementsView` / `DevicesView`）重建签名 Debug 包后，真机抽查 iPad 横屏大字号「连接 NAS」失败横幅占比与表单可滚动性、`第三方许可 → 详情` 与「文件详情」连续画布；
  2. 空闲窗口同步 `iPhone 18`（补装最新 Debug、栈列/流光启动台对照、子页顶距抽检并恢复流光与原 DSM 域名＋端口）；
  3. 既定独立现场项：iPad 双 App Split View 真拖拽、原生 VoiceOver 实听、真实轻滑/边缘返回手感与 Apple TV 实体 Siri Remote 配对后遥控回焦。
