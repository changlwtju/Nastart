# `(e)` 子页顶距双残差二轮根治与全站次级页首节头统一（承接 `MUSE-2026-12-16-TOP-SPACING-RECHECK.md`）

- 日期：2026-12-16
- 工作区：`/Users/lagransun/workspace/Nastart`（保留全部未提交改动，未执行 `git reset` / `clean` / `revert`，未覆装真机，未修改 NAS、账号、凭据、DSM 域名＋端口、证书策略、Agent 配对、Plus 门控/商品、CarPlay 或播放状态机）
- 承接真机回执：[MUSE-2026-12-16-TOP-SPACING-RECHECK.md](MUSE-2026-12-16-TOP-SPACING-RECHECK.md)（包 `fa4d91a0…` 在 `iPhone 13` iOS 16.3.1 与 `iPad A16` iPadOS 27.2.1 证实：`(a)(b)(c)(d)(g)` 与 `13 AXL` 继续通过，但 `(e)` 两处顶距仍未达标：`13` 外观/服务详情 `35.0 pt`；`13` 与 `iPad` 节头页 `NastartSectionHeader40` 仍占 `68 pt` 帧高，`13` `frame gap = 0.0 / 字形净空 29.0–29.3`，`iPad` `frame gap = 16.0 / 字形净空 46.0–46.5`）

## 一、真机回执二轮根因定位与修复

### 1. 残差 1：iOS 16.3.1 无节头卡片页（`外观与主题` / `DSM 服务详情`）仍停 `35.0 pt`
- **二轮根因**：
  1. 原 `NastartLegacyListTopMarginBridge` 仅在 `didMove(toParent:)` 与 `viewDidLayoutSubviews()` 探测，且仅判断 `layoutAttributesForSupplementaryElement(ofKind: UICollectionView.elementKindSectionHeader, at: (0,0)) != nil`。在 iOS 16 `NavigationLink` 推入或 `UICollectionView` 延迟加载首组数据时，`HelperController` 布局早于 `collectionView` 数据就绪/窗口入树，或 UIKit 为无真实节头的分组返回 `frame.height == 0` 占位属性导致误判；
  2. 原 `findSiblingCollectionView` 仅向 `superview` 回溯 3 层，复杂 SwiftUI 包装树下可能越界。
- **修复**：在 [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) 重写 `NastartLegacyListTopMarginBridge` 与 `NastartLegacyListInsetPolicy`：
  - 将有节头判定改为 `(headerAttr?.frame.height ?? 0) > 1.0`；
  - 统一同时处理「无可见节头卡片页」（`targetSpacing - nativeFirstRowMinY`，如 `16 - 35 = -19 pt`）与「有可见首节头页」（`targetSpacing - nativeFirstHeaderMinY`，如 `16 - 0 = +16 pt`）；
  - `HelperController` 补齐 `viewWillAppear` / `viewDidAppear` 与异步二次重算，`Coordinator` 对宿主 `UICollectionView` 挂载 `contentSize` / `adjustedContentInset` 轻量 KVO（带 `isApplying` 防重入及 `stillAtUnadjustedTop` 判定，用户滚动后不再拉回），并将查找扩展至 10 层 `superview` 与父控制器 `parentVC.view`。

### 2. 残差 2：节头开头页（`设备` / `我的` / `播放器`）`68 pt` 帧高与跨机 `frame gap` 分裂（`0.0` vs `16.0`）
- **二轮根因**：
  1. `DevicesView` / `MineView` / `PlayerSettingsView` 等在 `Section { ... } header: { NastartSectionHeader40(..., isFirstSection: true) }.nastartListSection()` 下，外层 `.nastartListSection()` 向 Section 注入了 `.listRowInsets(EdgeInsets(top: 12, ... bottom: 12))`，且外层 `NastartStackedRootStyle` 将 `defaultMinListRowHeight` 抬至 `56 pt`——致使即便是仅 1 行文字的 `NastartSectionHeader40(isFirstSection: true)` 在模拟器也被撑到 `49.5 pt`、在真机 iOS 16.3.1 / iPadOS 27.2.1 被撑到 **`68 pt`**（文字居中留出 `~29–30 pt` 顶偏）；
  2. 上一轮试图在节头开头页传 `topMargin: 0`，但 `iPadOS 27.2.1` 实机对 `.insetGrouped` Section 0 仍保留 `16.0 pt`（`y102`）起始间隔，而 `13`（iOS 16.3.1）与模拟器为 `0.0 pt`，反而制造了 `16 pt` 跨机差。
- **修复**：
  - 在 [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) 为 `NastartSectionHeader40`（`isFirstSection == true`）显式收拢：`.padding(.top, 0).padding(.bottom, 4)` + `.listRowInsets(EdgeInsets(top: 0, leading: MediaInformationPageLayout.rowInset, bottom: 0, trailing: MediaInformationPageLayout.rowInset))` + `.environment(\.defaultMinListRowHeight, 1)` + `.environment(\.defaultMinListHeaderHeight, 1)`，将首节头高由 `49.5–68 pt` 收敛至 **`28.0 pt`**（次级节头保留原 `40 pt` 与 `>= 29 pt` 视觉间隔）。
  - 在 [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)、[DeviceStatusViews.swift](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift) 与 [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) 统一移除 `topMargin: 0` 特殊值，全部恢复共享 `AppTheme.inlineContentSpacing`（`16 pt`），并由 `NastartLegacyListTopMarginBridge` 在 iOS 16 上将有节头页同步抬升至 `16 pt`（与 iPadOS 27.2.1 `16 pt` 及无节头卡片页完全对齐）。

### 3. 全站次级详情页首节头统一收口（`网络详情` / `证书` / `服务资源` / `开发诊断` 等）
- 清查仍沿用原生 `Text(...)` 分组头的全部关联次级页面，全部切换至 `NastartSectionHeader40`（首节传 `isFirstSection: true`，次级节维持 `40 pt`）：
  - [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)：`NetworkDetailView`（`devices.network.connection` 等 4 节）、`CertificateSecurityView`（`devices.cert.https` / `devices.cert.actions`）与 `AgentStatusView`（`devices.agent.setup_paths`）；
  - [DeviceStatusViews.swift](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift)：`ServiceResourcesView`（`devices.resources.system` / `devices.resources.services`）；
  - [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)：`DiagnosticLogsView`（`diagnostics.actions` 等 4 节）；
  - [LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)：`LaunchpadServiceManagementView`（按实际首个非空分组动态传 `isFirstSection`）与 `LaunchpadSearchView`（`search.services`）；
  - [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)：`TaskDetailView`（`tasks.detail.actions` / `tasks.detail.timeline`）与 `ReminderCreateView`（`reminder.section.basic` / `reminder.section.notify`）。

### 4. 附带口径说明（`MUSE-2026-12-16-TOP-SPACING-RECHECK.md` §6 `(b)`）
- `iPhone 13`（390 pt 中文）`播放器 → 音频播放` 菜单行实测 `75 / 101 pt`，与「单行标准行 56–61 pt 一致」并不冲突：该页面 `上下曲切换范围`、`Audio Station 默认策略` 在 390 pt 宽度下触发 `AudioOptionMenuRow` / `NastartAdaptiveMenuRow` 自动折为 2 行（无截字与叠压），属于多行内容自适应撑高。

## 二、改动文件清单

1. [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)：紧缩 `NastartSectionHeader40(isFirstSection: true)` 的 `listRowInsets` 与列表最小高度环境、升级 `NastartLegacyListInsetPolicy` 支持有/无节头双分支至 `16 pt`，并完善 `NastartLegacyListTopMarginBridge` 生命周期与 KVO。
2. [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)：`DevicesView`、`FileBrowserView` 恢复默认 `.nastartListTopMargin()`（`16 pt`）；`NetworkDetailView`、`CertificateSecurityView`、`AgentStatusView` 接入 `NastartSectionHeader40`。
3. [DeviceStatusViews.swift](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift)：`DeviceStatusView` 恢复默认 `.nastartInlineStackedPageList()`（`16 pt`）；`ServiceResourcesView` 接入 `NastartSectionHeader40`。
4. [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)：`MineView` 根页、`LaunchpadGroupOrderView`、`PlayerSettingsView`、`PrivacySecurityView`、`DataExportView`、`HelpAboutView` 恢复默认 `16 pt` 顶距；`DiagnosticLogsView` 接入 `NastartSectionHeader40`。
5. [LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)：`LaunchpadServiceManagementView`、`LaunchpadSearchView` 接入动态首节 `NastartSectionHeader40`。
6. [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)：`TaskDetailView`、`ReminderCreateView` 次级分组接入 `NastartSectionHeader40`。
7. [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)：扩充 `testLegacyListTopInsetAdjustmentTargets16PointsWithoutOverAdjusting`（覆盖 `-19` / `+16` / 已对齐返回 `nil`），并新增 `testFirstSectionHeaderMatchesCardFirstTopOriginWithoutInflatedHeight`（在 `390` 与 `1180` 宽宿主实测首节头 `minY == 16 pt`、与卡片页偏差 `<= 2 pt` 且 `header.height <= 34 pt`）。
8. [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)：在 `testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights` 与 `testBatch2DevicesAndMineRoundTrip` 收紧 `devicesHeader` / `mineHeader` / `playerHeader` / `网络详情`（「当前连接」）/ `开发诊断`（「快捷操作」）首节头为 `16.0 ± 2.0 pt` 且 `header.height <= 34.0 pt`。

## 三、最终验证与截图证据（均在最后一次改码后执行）

1. **`iPhone 13` 模拟器（390 pt，iOS 26.5）**
   - 完整 `NastartTests`（保留模拟器钥匙串签名）：**970 executed, 3 pre-existing skipped（`NonPlaybackPolicyTests/testDeviceEnvironmentPublicEndpoints`、`PlaybackNextCoreTests/testPiPRestoreAndCloseHaveDifferentSessionLifetimes`、`PlaybackNextCoreTests/testPiPRetiredControllerCannotStopCurrentPendingRestore`）, 0 failed**。
   - 定向 `OfflineMediaUITests` 6 项（`testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights`、`testBatch2DevicesAndMineRoundTrip`、`testUnifiedTypographyAndCardAlignmentAudit`、`testSixScreensPolishConsistencyEdgeStates`、`testFreeUserCanUseStackedThemeWhileGlassDeckAndSyncStayGated`、`testP0DeviceFilesDetailAndReturnPath`）：**6 passed, 0 failed, 0 skipped**。
   - 实测 `TOP_GAP iPhone13`：`serviceDetail=16.0`、`appearance=16.0`、`devicesHeader=16.0 (h=28.0)`、`mineHeader=16.0 (h=28.0)`、`playerHeader=16.0 (h=28.0)`，且 `网络详情`（「当前连接」）与 `开发诊断`（「快捷操作」）均通过 `16.0 ± 2.0 pt` / `h <= 34.0 pt` 断言。
   - 目视复核更新后截图：[topgap-iphone-devices-v2.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-iphone-devices-v2.png)、[topgap-iphone-mine-v2.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-iphone-mine-v2.png)、[topgap-iphone-player-v2.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-iphone-player-v2.png)。
2. **`iPad (A16)` 模拟器（横屏 1180×820＋窄窗，iOS 26.5）**
   - 同批 5 项组合 `OfflineMediaUITests`（`testBatch2DevicesAndMineRoundTrip`、`testIPadSidebarMigrationAndStatePreservation`、`testSixScreensPolishConsistencyEdgeStates`、`testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights`、`testUnifiedTypographyAndCardAlignmentAudit`）：**5 passed, 0 failed, 0 skipped**。
   - 实测 `TOP_GAP iPad`：`serviceDetail=16.0`、`appearance=16.0`、`devicesHeader=16.0 (h=28.0)`、`mineHeader=16.0 (h=28.0)`、`playerHeader=16.0 (h=28.0)`，且 `网络详情`与`开发诊断`首节头均通过 `16.0 ± 2.0 pt` / `h <= 34.0 pt` 断言。
   - 目视复核更新后截图：[topgap-ipad-devices-v2.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-ipad-devices-v2.png)、[topgap-ipad-mine-v2.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-ipad-mine-v2.png)、[topgap-ipad-player-v2.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-ipad-player-v2.png)。
3. **`Apple TV 4K (3rd gen)` 模拟器（tvOS 27.2，`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）**
   - `NastartTVTests`：**144/144 passed, 0 failed**；
   - `TVLaunchTests` 3 项（`testOfflineLightVideoServicesReturnToOriginalCards`、`testStackedSettingsRemoteMovesBetweenColumnsAndReturns`、`testOfflineMediaFirstLaunchpadResumeAndSourceFocus`）：**3/3 passed, 0 failed**。
4. **双平台通用 `Release` 无签名编译**
   - `generic/platform=iOS`（`CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`；
   - `generic/platform=tvOS`（`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`。

## 四、待 Muse 真机定点复验项

1. **`iPhone 13`（iOS 16.3.1）与 `iPad A16`（iPadOS 27.2.1）定点复核 `(e)`**：
   - 无节头卡片页（`外观与主题`、`DSM 服务详情`）：验证 `13` 首卡从 `35.0 pt` 收敛至 `~16 pt`（`y ≈ 107`），与 `iPad`（`16.0 pt`）齐平；轻滑回顶与滚动指示器正常。
   - 节头开头页（`设备`、`我的`、`我的 → 播放器设置` 必查，可顺带抽查 `网络详情`、`开发诊断`）：验证 Section 0 节头帧高从 `68 pt` 降为紧凑高度（`~26–34 pt`）、`frame gap` 在两机均约为 `16 pt`、字形净空收敛至目标带、跨机差 `<= 3 pt`，且次级节头仍保留足够视觉间隔无粘连。
2. **保留前序独立现场项**：`iPhone 18 Pro Max`（空闲窗口）覆装后补采栈列/流光对照并恢复「流光」主题、iPad 真双 App Split View 拖拽、原生 VoiceOver 实听、Apple TV 遥控器+PIN 配对后十尺实拍与回焦。
