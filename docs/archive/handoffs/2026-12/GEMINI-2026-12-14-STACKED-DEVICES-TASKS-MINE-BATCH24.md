# 栈列第 2 / 4 批：设备次级页、事项详情与「我的」设置子页对齐交接

- 日期：2026-12-14
- 依据方案：[STACKED-APP-LAYOUT-REVIEW.md](../../../design/STACKED-APP-LAYOUT-REVIEW.md)
- 代码来源：`/Users/lagransun/workspace/Nastart` 当前完整工作树（未 reset / clean / revert；未改动 Plus 门控、商品、NAS、证书或 tvOS）

## 1. 本批改动范围

1. **提取共享栈列列表修饰助手（[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)）**
   - 新增 `View.nastartStackedPageList()`（串联 `nastartPageList().nastartStackedRoot().nastartPageTheme()`），统一所有次级列表与表单在「栈列」下保持 `>= 44 pt` 行高下限、等宽数字、统一横向边距与列表分割线语义，同时对「清流 / 流光」保持零副作用。

2. **「设备」与「事项」第 2 批剩余次级页收口（[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)、[TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)）**
   - **设备次级页**：将 `DeviceStatusView`（资源概览）、`ServiceResourcesView`（服务资源）、`PackageServicesView`（套件）、`DockerContainerDetailView`、`FilePreviewView`、`NetworkDetailView`（补齐 `.inline` 标题）、`CertificateSecurityView` 与 `AgentStatusView` 全部切为 `.nastartStackedPageList()`；移除 `DeviceStatusView` 与 `CertificateSecurityView` 冲突的旧 `.listStyle(.insetGrouped).padding(.top, -12)`；将 `ServiceResourcesView` 与 `PackageServicesView` 空状态统一升级为 `NastartEmptyStateCard`。
   - **事项次级页**：`TaskDetailView` 详情标题字重从 `.bold` 收敛为 `.regular`（符合栈列页面标题层级），`TaskDetailView` 与 `ReminderCreateView` 统一使用 `.nastartStackedPageList()` 与 `.navigationBarTitleDisplayMode(.inline)`，并为待处理事项跳转行补入可稳定索引的 `tasks.pending.item.<uuid>` 无障碍标识。

3. **「我的」第 4 批设置子页与 iPad 分栏切换修复（[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)、[ThirdPartyAcknowledgementsView.swift](../../../../ios/Nastart/Nastart/Features/Mine/ThirdPartyAcknowledgementsView.swift)）**
   - **Bug 修复（[MineView.swift#L59-L63](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift#L59-L63)）**：`.onChange(of: entitlementStore.hasPlus)` 原先在 `!active` 时强制清零 `appearancePane = nil`；由于「栈列」现已免费开放，改为仅当 `entitlementStore.effectiveLaunchpadTheme(appearanceStore.launchpadTheme) != .commandCenter` 时才收起分栏，防止免费用户或订阅过期在 iPad 宽屏切换 Plus 状态时被踢出右侧「外观」分栏。
   - **设置子页统一**：`AppearanceSettingsView`、`LaunchpadGroupOrderView`、`PlayerSettingsView`、`SyncSettingsView`、`PrivacySecurityView`、`KeychainSettingsView`、`NastartDataExportContent`、`AboutView`、`DiagnosticLogsView` 与 `ThirdPartyAcknowledgementsView` 全部接入 `.nastartStackedPageList()`。

4. **「启动台」服务目录、通用媒体库与「连接 / Agent 配对」列表页收口**
   - [LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)：`LaunchpadServiceManagementView`、`LaunchpadServiceSearchView`（补 `.inline` 标题）、`ServiceDetailView`（补 `.inline` 标题）与 `ServiceEndpointEditor` 统一切入 `.nastartStackedPageList()`。
   - [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)（`LaunchpadMediaLibrariesView` 补 `.inline` 标题）与 [LaunchpadDirectMediaSetupView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadDirectMediaSetupView.swift) 统一接入 `.nastartStackedPageList()`。
   - [LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift)：`MediaLibraryView`（补齐此前缺失的页面主题与 `.inline` 标题）、`MediaShelfView` 与 `MediaItemDetailView`（标题 `.bold` 收敛为 `.regular`）全面切入 `.nastartStackedPageList()`。
   - [LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)：`ManualServiceEditorView`、`NASConnectView`（移除冲突 `.listStyle(.insetGrouped)`）、`LANDiscoveryView`、`AgentSetupGuideView` 与 `AgentMobileSSHSetupView` 接入 `.nastartStackedPageList()`。

## 2. 离线自动化与构建验证

在最后一次源码与测试编辑后完成以下验证：

- **iPhone 13 模拟器（`FB419079-E9C7-40A0-97D9-7F884CED5777`）**：
  - `NastartTests / NonPlaybackPolicyTests`：**201 executed, 1 skipped (pre-existing), 0 failures**。
  - `NastartUITests / OfflineMediaUITests`（3 项：`testStackedLaunchpadServiceSheetsAndSearchSubpages`、`testStackedDevicesAndTasksSubpagesUnderFreeEntitlement`、`testFreeUserCanUseStackedThemeWhileGlassDeckAndSyncStayGated`）：**3/3 passed, 0 failures**。
- **iPad A16 模拟器（`E34E8DD8-0C53-4D24-BB2A-E896E7366544`）**：
  - `NastartUITests / OfflineMediaUITests`（2 项：`testStackedLaunchpadServiceSheetsAndSearchSubpages`、`testStackedMineSplitKeepsAppearancePaneWhenDebugPlusTogglesOffOnPad`）：**2/2 passed, 0 failures**（实测覆盖启动台搜索→服务详情返回、管理服务/手动添加表单及横屏 `0 -> 1 -> 0` 切换 `mine.plus.debug_toggle` 保持右侧 `mine.stacked.appearance.back`）；此前同源已过 `testStackedDevicesAndTasksSubpagesUnderFreeEntitlement`、`testStackedThemePreview`、`testStackedSeriesPathFromLibraryToSeasonAndBack`。
- **通用 iOS 无签名构建（`ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`）**：`Debug` 与 `Release` **均 `BUILD SUCCEEDED`**。

## 3. 交 Muse 最小真机核对要点（可随下一轮 iOS Debug 签装顺带核验）

1. 在免费「栈列」下于 iPhone / iPad 打开 **启动台 → 搜索 / 管理启动页服务 / 手动添加服务 / 服务详情**、**设备 → 资源概览 / 服务资源 / 套件 / 网络 / 证书与安全 / Nastart Agent** 与 **事项 → 事项详情**，核对排版、行高、无多余粗体标题与返回定位；
2. 于 **iPad 横屏宽窗** 在「我的 → 外观」右侧展开状态下切换「调试模式 · 模拟 Plus 会员」开关关闭/开启，核对右侧外观分栏保持不坍塌退出。
3. 既有的 **Plus Sandbox 与跨端同步前置核查**（[GEMINI-2026-12-14-PLUS-BATCH1-CLOSEOUT-AND-SANDBOX-PREFLIGHT.md](GEMINI-2026-12-14-PLUS-BATCH1-CLOSEOUT-AND-SANDBOX-PREFLIGHT.md)）、**Audio AirPlay A/B 实声** 与 **TV 实体遥控** 继续各自独立推进。
