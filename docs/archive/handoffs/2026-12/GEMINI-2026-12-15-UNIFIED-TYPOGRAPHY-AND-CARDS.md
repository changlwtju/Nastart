# 全 App 文字角色、卡片容器与三端界面同源对齐收口

- 日期：2026-12-15
- 工作区：`/Users/lagransun/workspace/Nastart`（保留全部未提交改动，未 reset/clean/revert，未覆装真机或修改 NAS、账号、端点、凭据、证书、配对、Plus 门控或播放状态机）

## 一、核心落地内容

### 1. 共享四级文字角色（`AppTheme.swift` + `TVViews.swift`）
- 在 [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) 定义跨端共享 `NastartTextRole` 与 `nastartTextRole(_:weight:)` ViewModifier：
  - **导航标题**（`.navigationTitle`）：移动端标准字号 `17 pt .semibold`（随 `.headline` Dynamic Type 缩放）；tvOS 按十尺观看映射 `38 pt .semibold`；
  - **分组标题**（`.sectionTitle`）：移动端标准字号 `16 pt .medium`（随 `.callout` Dynamic Type 缩放）；tvOS `30 pt .medium`；
  - **功能行标题**（`.rowTitle`）：移动端标准字号 `16 pt .regular`（随 `.callout` Dynamic Type 缩放）；tvOS `26 pt .regular`；
  - **辅助文字／状态**（`.helperStatus`）：移动端标准字号 `14 pt .regular`（随 `.subheadline` Dynamic Type 缩放）；tvOS `22 pt .regular`。
- 共用根/子页导航、组头与信息行（`nastartRootNavigationTitle`、`NastartSectionHeader40`、`NastartIconRowLabel`、`NastartSettingsItemLabel`、`NastartIconValueRow`、`NastartAdaptiveMenuRow`、`NastartEmptyStateCard`、`NastartHalfSheetShell`）全部切换至上述四级文字角色；`nastartStackedPageList` 默认 `topMargin = AppTheme.inlineContentSpacing`（`16 pt`），消除子页顶部间距不一致。

### 2. 统一同类卡片基础组件与清流画布分组（`AppTheme` / `LaunchpadSharedViews` / `LaunchpadLayoutViews`）
- 提取共享 `NastartNavigationRowCard`（圆角 `AppTheme.cardRowCornerRadius = 16`、最小高度 `AppTheme.cardRowMinHeight = 48`、水平内边距 `16 pt`、垂直内边距 `12 pt`、`0.75 pt` 细边线、按内容自然增高不截字）与 `NastartRowChevron`。
- **「连接摘要」与「存储与媒体」同套基础组件**：
  - [LaunchpadSharedViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadSharedViews.swift) 清流 `DeviceSummaryPanel` 接入 `NastartNavigationRowCard`；NAS 名称降为 `.rowTitle`（`16 pt .regular`），状态为色点＋`.helperStatus`（`14 pt .regular`，`AppTheme.secondaryInk`），「连接详情」降为 `.helperStatus`＋`NastartRowChevron` 次级入口。
  - [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift) `LaunchpadMediaShortcuts` 接入同一 `NastartNavigationRowCard` 与 `NastartRowChevron`；`ServiceGroupSection` 在单列视口将同组服务合并入连续画布圆角容器（`16 pt`）并以对齐文字基线的 `Divider()` 分隔（去除每卡厚底色与阴影），iPad 宽窗两列保持同样 `16 pt` 细边线与外沿。
- `DevicesView` 网格短筛选胶囊（`gridBody`）统一 `AppTheme.smallCapsuleHeight`（`36 pt`）与 `8 pt` 间距、内容定宽且外层保留 `44 pt` 热区。

### 3. 全站子页与三端推进（对比「设备」基准页）
- **事项**（[TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)）：分段切换、`ReminderWatchRow`、`TaskRow`、`立即运行自动检测` 与只读 `TaskWatchDetailView` 全部接入 `NastartTextRole`。
- **我的与子页**（[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)）：`compactHeader` 改用 `NastartSectionHeader40`；`AppearanceSettingsView`、`LaunchpadThemeGalleryView`（`16 pt` 圆角）与 `PlayerSettingsView` 接入 `16 pt` 顶距、`NastartSectionHeader40` 与 `NastartTextRole`。
- **服务详情与设备状态**（[LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)、[DeviceStatusViews.swift](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift)、[LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)）：收回 `ServiceDetailView` 顶部 `.title2.weight(.bold)` 重复大标题，动作行改用统一 `NastartIconRowLabel`，各子页分组头改用 `NastartSectionHeader40`。
- **Apple TV**（[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)）：`TVType` 增加十尺 `navigationTitle`/`sectionTitle`/`rowTitle`/`helperStatus` 映射，并让 `TVFeatureTile` 复用 `.nastartTextRole(.rowTitle/.helperStatus)` 与 `TVTheme.note`。

## 二、真机对等尺寸、几何断言与全端验证结果

1. **`iPhone 13` 模拟器（390 pt，iOS 26.5）**：
   - `NonPlaybackPolicyTests` + `TaskNotificationTests` + `OfflineMediaUITests`（`testUnifiedTypographyAndCardAlignmentAudit`、`testSixScreensPolishConsistencyEdgeStates`、`testClaudeDesignSpecBeforeCapture`）：**219 passed, 1 pre-existing skipped (`testDeviceEnvironmentPublicEndpoints`), 0 failed**。
   - 自动几何断言验证：清流 `Nastart Lab` 连接摘要、`存储与媒体` 与 `Devices` 基准行左右外沿 `abs(minX1 - minX2) <= 1.0 pt`、`abs(maxX1 - maxX2) <= 1.0 pt`；目视检查 `Devices` 基准、清流浅/暗启动台、服务详情、工具弹层、栈列及 AX10 首页/事项/播放器共 9 张截图。
2. **`iPhone 18 Pro Max` 模拟器（440 pt，iOS 27.0）**：
   - `OfflineMediaUITests` 5 项（`testUnifiedTypographyAndCardAlignmentAudit`、`testP0DeviceFilesDetailAndReturnPath`、`testP0NASConnectionAndRecoveryFlow`、`testSixScreensPolishConsistencyEdgeStates`、`testClaudeDesignSpecBeforeCapture`）：**5 passed, 0 failed, 0 skipped**（`<= 1.0 pt` 几何断言与 AX10 全通过）。
3. **`iPad (A16)` 模拟器（横屏宽窗 + 820 pt 竖屏 + AX10，iOS 26.5）**：
   - `OfflineMediaUITests` 4 项（`testUnifiedTypographyAndCardAlignmentAudit`、`testP0DeviceFilesDetailAndReturnPath`、`testSixScreensPolishConsistencyEdgeStates`、`testVideoMoreSettingsAt820PointsAndAccessibilitySize10`）：**testsCount: 4, testsFailedCount: 0, testsSkippedCount: 0**，宽窗两列与 AX10 截图均目视核验。
4. **`Apple TV 4K (3rd gen)` 模拟器（tvOS 27.2）**：
   - `NastartTVTests` + 3 项 `TVLaunchTests`（`testOfflineLightVideoServicesReturnToOriginalCards`、`testStackedSettingsRemoteMovesBetweenColumnsAndReturns`、`testOfflineMediaFirstLaunchpadResumeAndSourceFocus`）：**147 passed, 0 failed, 0 skipped**。
5. **双平台通用 `Release` 无签名编译**：
   - `generic/platform=iOS` 与 `generic/platform=tvOS`（`CODE_SIGNING_ALLOWED=NO`）：**均以退出码 0 通过**。

## 三、待 Muse 真机核验项
- 依据本轮改动可由 Muse/Dot 重建签名 Debug 保数据覆装至 `iPhone 13`、`iPhone 18 Pro Max`（若链路/描述文件就绪）、`iPad (A16)` 与 `Apple TV 4K`，现场验收：
  1. 清流浅/暗色与栈列真机同窗外沿与字重层级（对比「设备」基准页）；
  2. iPad 系统双 App Split View 滑动分屏保留原项与滚动锚点；
  3. iOS 原生 VoiceOver 聚焦顺序及隐藏层不穿透；
  4. Apple TV 实体 Siri Remote 十尺可读性与回焦。
