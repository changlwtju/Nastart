# iPad 可展开收起左侧栏全局导航迁移（2026-12-15）

## 1. 本批目标与边界

将 iPad 端全局导航由顶部/浮层四 Tab（`启动台 / 设备 / 事项 / 我的`）单一迁移为可展开、可收起的左侧栏，不修改 iPhone 底部 `TabView` 与 Apple TV `TVRootNavigationShell`，不重写四个业务页面或改动 NAS、账号、端点、证书、配对、Plus 门控与播放状态机，不自行签装物理设备。

## 2. 改动文件与实现

1. [AppTabRootView.swift](../../../../ios/Nastart/Nastart/App/AppTabRootView.swift)
   - 新增 iPad 专属 `iPadSidebarShell` 与 `iPadSidebarPanel`（仅当 `UIDevice.current.userInterfaceIdiom == .pad` 使用；iPhone 保留原有 `phoneTabs`）。
   - **宽窗规则**：`horizontalSizeClass == .regular && viewport.size.width >= 900` 默认展开固定左侧栏（宽度 `min(288, max(240, viewport.size.width * 0.245))`），顶部提供独立收起按钮（`ipad.sidebar.collapse` / `sidebar.left`）；收起后右侧内容区占满全宽，并在导航栏保留可发现的展开侧栏按钮（`ipad.sidebar.toggle`）。
   - **窄窗/分屏规则**：默认收起，点击顶部侧栏按钮从左侧弹出浮层抽屉（`ipad.sidebar.overlay` + 半透明遮罩 `ipad.sidebar.backdrop` + 右上角 44×44 关闭键 `ipad.sidebar.close`），不压缩下方正文；选中任一入口后自动收回浮层，宽窄变化时不重装或清空既有导航状态。
   - **样式与状态保持**：侧栏使用同系连续画布（`NastartThemeBackground(continuousCanvas: true)`）、线性 `NastartRowIcon`、轻量选中态与 `checkmark` 标记，不再给四个入口套大胶囊或显示顶部重复 Tab；通过持久 `ZStack` 保持 `LaunchpadView` / `DevicesView` / `TasksView` / `MineView` 的 `NavigationStack`、目录、筛选和滚动位置。同时将内嵌双栏页面依据扣除侧栏后的实际正文宽度（如横屏 `1180 - 288 = 892 pt < 900`）自然收为单列，避免三栏挤压。
2. [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)
   - 在 `nastartRootNavigationTitle` 上仅为 iPad 挂载 `IPadNavigationBarSidebarBridge`（配合环境变量 `iPadSidebarShowsNavButton`、`iPadSidebarButtonTitle`、`iPadSidebarToggleAction` 与 `iPadSectionAccessibilityHidden`）。
   - 向当前 `UINavigationController` 顶部注入独立 `sidebar.left` `UIBarButtonItem`（`ipad.sidebar.toggle`），并设置 `leftItemsSupplementBackButton = true`，确保展开侧栏与二级页系统返回按钮（`< Back`）始终是两个独立控件。
   - 同步设置非活动（或浮层遮罩下）`UINavigationController.view.accessibilityElementsHidden` 与 `isUserInteractionEnabled = false`，防止隐藏 Tab 的原生导航栏与列表响应点击或 VoiceOver/辅助功能树透传。
   - 在 `NastartOfflineRootScene` 支持 `--offline-ui-tabs` 供离线多 Tab + 侧栏回归测试启动。
3. [zh-Hans Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) & [en Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)
   - 新增 `sidebar.toggle.show`、`sidebar.toggle.hide` 与 `sidebar.title`。
4. [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)
   - 新增 `testIPadSidebarMigrationAndStatePreservation`：覆盖 iPad 横屏默认展开、无 `TabBar`、收起扩宽、「设备 → 文件 → Backup 中段滚动 → 切『我的 → 外观』→ 切回『设备』保留 Anchor → 收起并横竖旋转 → 逐级 Back 返回目录和设备根页」，以及窄窗默认收起、浮层不压缩正文、选中后自动收起与子页分离 `< Back` / 侧栏开关；iPhone 分支确认底部 `TabBar` 保留且无 `ipad.sidebar.panel`。

## 3. 截图对照（iPad A16 模拟器 · 同一离线合成数据）

- 启动台宽窗展开 / 收起：`ipad-sidebar-01a-launchpad-wide-expanded.png` / `ipad-sidebar-01b-launchpad-wide-collapsed.png`（已目视核验：无顶部重复 Tab，展开占左列、收起后顶栏保留独立侧栏图标且内容区占满居中可读栏）
- 设备 → 文件 → `Backup` 宽窗展开 / 收起：`ipad-sidebar-02a-files-wide-expanded.png` / `ipad-sidebar-02b-files-wide-collapsed.png`（已目视核验：收起后顶部 `<` 返回与 `sidebar.left` 分离并列无重叠）
- 我的 → 外观宽窗展开 / 收起：`ipad-sidebar-03a-appearance-wide-expanded.png` / `ipad-sidebar-03b-appearance-wide-collapsed.png`（已目视核验：侧栏展开下按实际可用宽自然单列，无三栏挤压）
- 真实窄窗 / 模拟分屏（440 pt compact）：
  - 启动台默认收起：`ipad-sidebar-04a-narrow-launchpad.png`
  - 浮层展开（不压缩正文）：`ipad-sidebar-04b-narrow-overlay-open.png`
  - 文件 `Backup` 子页：`ipad-sidebar-05-narrow-files.png`
  - 我的 → 外观子页：`ipad-sidebar-06-narrow-appearance.png`

## 4. 构建与回归验证

- `iPad (A16)` 模拟器 UI 回归（`C4B7761A-2367-4507-A858-FC2B081F6918`，4/4 通过，0 失败）：
  - `OfflineMediaUITests/testIPadSidebarMigrationAndStatePreservation`（Passed，86.93s）
  - `OfflineMediaUITests/testUnifiedTypographyAndCardAlignmentAudit`、`testP0DeviceFilesDetailAndReturnPath`、`testStackedMineSplitKeepsAppearancePaneWhenDebugPlusTogglesOffOnPad`（3/3 Passed，146.58s）
- `iPhone 13` 模拟器抽检（`FB419079-E9C7-40A0-97D9-7F884CED5777`）：
  - UI `OfflineMediaUITests/testIPadSidebarMigrationAndStatePreservation` + `testUnifiedTypographyAndCardAlignmentAudit`（2/2 Passed，confirming bottom `TabBar` untouched）
  - `NastartTests`（保留模拟器钥匙串签名：`NonPlaybackPolicyTests`、`TaskNotificationTests`、`AppearanceStoreInjectionTests`、`CertificatePinStoreTests`）：`227` executed，`1` pre-existing skipped (`testDeviceEnvironmentPublicEndpoints`)，`0` failures
- `Apple TV` 模拟器抽检（`52498E46-CF40-46DA-BDE2-1BF10826D7ED`，`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）：
  - `NastartTVTests`（保留模拟器钥匙串签名）：`144/144` Passed，`0` failures
  - `TVLaunchTests`（`testStackedSettingsRemoteMovesBetweenColumnsAndReturns` + `testOfflineMediaFirstLaunchpadResumeAndSourceFocus`）：`2/2` Passed，`0` failures
- 通用无签名 Release 构建：`generic/platform=iOS`（`Release`）与 `generic/platform=tvOS`（`Release`）均 `** BUILD SUCCEEDED **`。
- 注：中途对 `NastartTests` / `NastartTVTests` 使用 `CODE_SIGNING_ALLOWED=NO` 曾触发钥匙串访问报错（剥离模拟器 keychain entitlement）；保留默认模拟器签名后全部通过。

## 5. 待 Muse 真机验收清单

1. **真实系统双 App Split View / 拖动分屏宽度**：在物理 iPad 上将 Nastart 从全屏拖入 Split View 窄窗并拖回宽窗，确认自动切换固定侧栏 / 浮层模式且不丢失「设备 → 文件」滚动位置与选中态，双栏详情不强塞三栏。
2. **原生 VoiceOver 实机朗读与焦点控制**：依次聚焦顶部 `展开侧栏`（`ipad.sidebar.toggle`）、侧栏各入口选中状态（`已选中`）、浮层打开时背景页不再被滑扫读出、以及二级页 `< Back` 与 `展开侧栏` 双键独立可达。
3. **真机 Back 回程与跨端抽查**：保数据更新四端签名包后，复核 iPad 真实 NAS 目录切页、旋转并逐级 Back 回原目录，并抽查 iPhone 底部 TabBar 与 Apple TV 导航/遥控行为未受影响。
