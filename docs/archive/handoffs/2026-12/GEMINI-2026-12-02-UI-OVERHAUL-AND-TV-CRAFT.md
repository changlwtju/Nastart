# 2026-12-02 UI 规范统一、Apple TV 精修与三端 Debug Plus 一键预览交付

**交接日期**：2026-12-02（基线提交 `61171af` 之上的 UI 与体验精修批）  
**涉及范围**：iOS / iPadOS Claude 风格设计规范收敛、事项页/我的页/Agent 指引页重排、tvOS 遥控器 `.focusSection()` 与排版统一、Jellyfin 影片详情页遮罩/按钮对齐、`TVAgentStatusView` 局域网发现与状态扩展、三端 `#if DEBUG` Plus 主题一键切换，以及 `iPhone 18 Pro Max` / `iPad (A16)` / `Apple TV 4K` 保数据安装验证。

---

## 1. 问题响应与代码改动清单

### 1.1 iOS / iPadOS：统一 Claude 设计基准与关键页面重构

1. **统一全局设计令牌与组件**（[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)、[ServiceCardView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/ServiceCardView.swift)、[LaunchpadSharedViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadSharedViews.swift)、[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)）
   - 收敛 `AppTheme` 令牌：`cardCornerRadius = 20`、`innerCardCornerRadius = 14`、`iconBadgeCornerRadius = 10`、`iconBadgeSize = 34`、`smallCapsuleHeight = 36`、`controlSpacing = 10`、`sectionSpacing = 12`、`sectionHeaderHeight = 28`、`settingsRowMinHeight = 44`。
   - 新增语义色 `statusHealthy` / `statusWarning` / `statusDanger` 与统一图标容器 `NastartIconBadge`，并新增 `View.nastartCompactListSpacing()` 统一列表紧凑间距。
   - `ServiceCardView`、`ServiceIconView`、`DeviceSummaryPanel` 与 `ContainerServiceIcon` 统一改用 `AppTheme.cardCornerRadius`（`20`）与 `NastartIconBadge` / `iconBadgeCornerRadius`（`10`）。
2. **图 1：事项页重构**（[TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)）
   - 顶部 `Picker` 使用 `.listRowBackground(Color.clear)` 去除了外层多余白框。
   - 将触发动作（`立即运行自动检测`、`#if DEBUG Debug · 测试本地通知`）拆入独立分组，配 `NastartIconBadge` 与 `AppTheme.primaryInk`。
   - 统一 `ReminderWatchRow` 与 `TaskRow`（待处理 / 历史）使用 `NastartIconBadge` 及语义胶囊标签（`statusDanger` / `statusWarning`），整体应用 `.nastartCompactListSpacing()`。
3. **图 2：我的页紧凑化与 Debug Plus 开关**（[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)、[en.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)、[zh-Hans.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)）
   - 应用 `.nastartCompactListSpacing()` 压缩留白，并在行内直接呈现当前 Plus/免费状态胶囊及当前启用主题名称。
   - 在 `#if DEBUG` 下直接于 `MineView`（`mine.plus.debug_toggle`）和 `AppearanceSettingsView`（`appearance.plus.debug_toggle`）提供一键开启/关闭调试 Plus 开关；锁定主题预览页（`LaunchpadThemePreviewDetailView`）的 CTA 在 `#if DEBUG` 下改为一键 `"plus.debug.apply_theme"`（`开启调试 Plus 并立即应用主题` / `Enable Debug Plus & Apply Theme`），点击即可切换预览 **清流 / 流光 / 栈列**；`#if !DEBUG` Release 门禁逻辑不变。
4. **图 3：Agent 连接指引页修正**（[LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)）
   - 移除卡片顶部冗余的 `24pt` `heroSerifFont` 标题 `"connect.agent.guide"`，并将导航标题统一为 `.inline` 配合 `.nastartCompactListSpacing()`。
   - 4 步流程条改为横向滚动布局避免挤压换行；`"agent.install.title"` 与 `"手机 SSH 部署"` 改为全宽胶囊按钮（`expandsHorizontally: true`，`.lineLimit(1).minimumScaleFactor(0.85)`），解决文字被压成两行的问题。

### 1.2 Apple TV (`tvOS`)：遥控焦点逻辑、排版、详情页精修与 Agent 增强

1. **图 4：Jellyfin / 网络媒体影片详情页精修**（[MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift)、[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)）
   - 在 tvOS 海报背景上方以「垂直暗化渐变（`0.50 -> 0.76 -> 0.96`）叠加左侧阅读遮罩（`0.86 -> 0.56 -> 0.16`）」替代过弱的底栏渐隐，并加 `.white.opacity(0.12)` 卡片细边框，确保白色高光海报下白色文字可读。
   - 约束 tvOS `MediaDetailSummary` 为 `maxWidth: 840`、`Color(white: 0.92)`、`lineSpacing(6)`。
   - `MediaDetailActionFrame` 与新增 `TVHeroSecondaryButtonStyle` 统一为 `Capsule()`（`minHeight: 56`），主按钮与 `从头播放` / `收藏` / `标为已看` / `展开简介` 采用同一 Claude 深色玻璃胶囊规范与焦点高亮语言。
2. **遥控器 `.focusSection()` 统一与字号收敛**（[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)、[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)、[TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift)、[TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)）
   - 扩展 `TVType` 规范（`hero=46` / `title=38` / `section=30` / `body=26` / `caption=22` / `micro=18`），清理 `TVFeatureTile`、`TVIconBadge`、`TVLibraryView`、`TVMediaGrid`、`TVPlayerControlsView` 及深层设置子页中的零散字号。
   - 为 `TVSettingsView`、`TVAppearanceSettings`、`TVNASOverview.shortcuts`、`TVServiceDirectory`、`TVNavidromeView` 与 `TVAgentStatusView` 的横向选项条补充 `.focusSection()`，保证 Siri Remote 上下移动在横向功能条与纵向列表之间顺畅跳转。
3. **`TVAgentStatusView` 扩展与 tvOS 一键 Debug Plus**（[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)）
   - 导入 `Network` 并新增 `TVAgentLANDiscovery`（`NWBrowser` 浏览 `_nastart-agent._tcp`），在 `TVAgentStatusView` 展示实时 DSM 主机遥测（`CPU / 内存 / 硬盘 / 温度 / 在线时长`）、局域网发现的 Docker/mDNS Agent 卡片、手机扫码配对引导（`TVServiceQRView`）、Agent 能力表与带 `.focusSection()` 的刷新按钮。
   - 在 `TVSettingsView`（`tv.settings.debugPlusToggle`）和 `TVAppearanceSettings`（`tv.appearance.debugPlusToggle`）提供 `#if DEBUG` 1 键开启调试 Plus 按钮，并在锁定主题提示弹窗中提供 `"开启调试 Plus 并切换为「...」"` 快捷操作。

---

## 2. 本批编译与自动化测试验证（全部在最终改动后执行）

- **NetworkMedia 包单测**：`swift test --package-path ios/Nastart/Packages/NetworkMedia` -> `407` 执行 / `6` 既有跳过 / `0` 失败。
- **tvOS 单测（临时 `tvOS 27.2` 模拟器，测后已销毁）**：`NastartTVTests` -> `83` 执行 / `0` 失败；`NastartTVUITests`（`testOfflineSettingsNASNativeConfirmCancelAndFocus` & `testOfflinePlayerServicesRemainReadableAndMenuReturns`）-> `2` 执行 / `0` 失败。
- **iOS 单测（`iPhone 17e`，跳过实机播放队列测试）**：`NastartTests`（`-skip-testing:NastartTests/PlaybackNextCoreTests`）-> `366` 执行 / `1` 既有跳过 / `0` 失败。
- **本地化格式**：`Localizable.strings` 通过 `plutil -lint` 与 `testWave3BIntegrationsAndLocalizationParity`。

---

## 3. 真机安装包核对与保数据部署（2026-12-02）

私有证据目录：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/20261202-ui-polish/`

| 设备 / 标识 | 形态 / 状态 | 目标与构建配置 | 安装包 SHA-256（构建时间） | 核对与保数据结果 |
| :--- | :--- | :--- | :--- | :--- |
| `iPhone 18 Pro Max` (`00008160-001468D401A0000A`, `iPhone19,7`) | 在线 | `com.changliwen.nastart` (Debug) | `713f04f23fe29cab7a07fd64fa7d3445930b9547a1102b89575f113366d1c3b4` (`2026-12-02 19:56:27`) | 停止旧 PID `49632`；保数据覆盖安装；偏好键 `PRE_KEYS: 38` -> `POST_KEYS: 38`（`diff_keys: []`）；`REMEMBERED_HOST_PRESERVED: True`；启动截图 `1320x2868` 验证 `DS918+` 在线。 |
| `常立文的iPad` (`00008120-000865400C920032`, `iPad (A16)`) | 在线 | `com.changliwen.nastart` (Debug) | `713f04f23fe29cab7a07fd64fa7d3445930b9547a1102b89575f113366d1c3b4` (`2026-12-02 19:56:27`) | 停止旧 PID `7512`；保数据覆盖安装；偏好键 `PRE_KEYS: 29` -> `POST_KEYS: 29`（`diff_keys: []`）；`REMEMBERED_HOST_PRESERVED: True`；启动截图 `1640x2360` 验证 `DS918+` 在线。 |
| `Appletv` (`00008110-000235903E99801E`, `Apple TV 4K`) | 在线 | `com.changliwen.nastart.tv` (Debug) | `d5bb7c191be908de67409771af318bdd8e13bbac1b29ebc6e8c9a50edc4e366b` (`2026-12-02 19:56:48`) | 停止旧 PID `6564`；保数据覆盖安装；偏好键 `PRE_KEYS: 19` -> `POST_KEYS: 19`（`diff_keys: []`）；启动截图 `3840x2160` 验证 `Synology DSM DS918+` 在线及服务展示正常。 |
| `iPhone 13` (`8536819316572190` ECID) | 未配对 / 未解锁 | 未更新 | 仍为 Wave 2B (`00b44ffe…`) | 保持未触碰，待设备配对后补装。 |
