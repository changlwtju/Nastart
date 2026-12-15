# 2026-12-15 三端界面一致性 Batch 2（「设备」子页与「我的」子页）迁移与离线验收交接

- **工作树**：`/Users/lagransun/workspace/Nastart`（保留全部未提交与未跟踪改动，未执行 `reset`/`clean`/`revert`，未改动真机、签名、NAS、账号、端点、凭据、证书策略、配对、Plus 门控、CarPlay 或播放状态机）
- **参考与前序文档**：[A01–A18 逐项总纲](../../../design/CLAUDE-IPAD-COMPARATIVE-AUDIT.md) · [iPad Claude 视觉规范](../../../design/IPAD-CLAUDE-VISUAL-DETAILS-AND-NASTART-SPEC.md) · [三端审计与清单](../../../design/CLAUDE-THREE-PLATFORM-P1-AUDIT.md) · [P1 三端样板回执](../../../testing/results/2026-12/2026-12-15-P1-THREE-PLATFORMS.md) · [UI 一致性页面矩阵](../../../testing/UI-CONSISTENCY-MATRIX.md)

## 一、先核既有样板，不重复实现已落地改动

经核对当前工作树（[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)、[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)、[DeviceStatusViews.swift](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift)、[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)、[TVTaskViews.swift](../../../../tvos/NastartTV/Sources/TVTaskViews.swift)）：

1. **已由前序样板落地并保持**：
   - P0：「连接 NAS / 修复连接」与「设备 → 文件 → 返回」及 `OfflineRootStoresHost` KEYCHAIN 预填隔离保持原实现与真机回执。
   - 样板 1–3：「启动台 → 连接详情／加载诊断」「事项（8 pt 状态点＋短状态字＋详情排查）」「我的 → iCloud 同步 → 同步范围」已在三端落地。
2. **本轮定位并修复的缺失（Batch 2：设备与我的子页＋容器连续画布补齐）**：
   - 离线宿主 `OfflineRootScene` 漏注入 `.environmentObject(DiagnosticLogStore.shared)`，导致从 `帮助与关于 → 开发诊断` 进入时触发 SwiftUI `@EnvironmentObject` 崩溃（`DiagnosticLogsView.diagnosticExportText.getter`），现已补全。
   - iOS / iPadOS 的 `DevicesView`、`DeviceStatusView`（设备入口）、`DockerContainersView` / `DockerContainerDetailView`、`ServiceResourcesView`、`PackageServicesView`、`NetworkDetailView`、`CertificateSecurityView`、`AgentStatusView`、`MineView`、`LaunchpadGroupOrderView`、`PlayerSettingsView`、`PrivacySecurityView`、`KeychainSettingsView`、`NastartDataExportContent`、`HelpAboutView`、`HelpTopicView`、`DiagnosticLogsView` 与 `ReminderCreateView` 此前仍沿用 `continuousCanvas: false`（`commandCenter` 下顶部仍带粉/橙渐变色缝）、缺省顶部间距与低对比 `.secondary` 说明文字。
   - Apple TV 的 `TVViews` 切到 `.devices` 时传入 `continuousCanvas: false`，且 `TVDevicesView`、`TVConnectionInfo`、`TVDeviceOverview`、`TVServiceDirectory`、`TVConnectionsView`、`TVPlayerSettingsView`、`TVPrivacySecurity`、`TVCertificateSecurity`、`TVAgentStatusView`、`TVHelpView`、`TVHelpTopicView` 仍未切入 `continuousCanvas: true` 与 `TVTheme.note`，同时 `TVHelpView` 与 `TVPrivacySecurity` 缺少 Back 回原条目的 `@FocusState` 记忆。

## 二、三端统一改动明细（A01–A18 规则落地）

| 端 | 本批改动与文件 | 后续迁移 | 真机待验 |
|---|---|---|---|
| **iPhone / iPad** | 1. [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)：扩展 `nastartStackedPageList(continuousCanvas: Bool = false, topMargin: CGFloat? = nil)` 并为 `OfflineRootScene` 补注入 `DiagnosticLogStore.shared`（仅补离线宿主 env，不影响真机）。<br>2. [DeviceStatusViews.swift](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift) 与 [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)：`DevicesView` 根页、`DeviceStatusView`、`DockerContainersView`、`DockerContainerDetailView`、`ServiceResourcesView`、`PackageServicesView`、`NetworkDetailView`、`CertificateSecurityView`、`AgentStatusView` 全量切入 `continuousCanvas: true`、`16 pt` 内联顶距与高对比 `DeviceInformationStyle.note`（`#57544F` / `#CCC9C4`），保留 P0 文件回程不动。<br>3. [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) 与 [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)：`MineView` 根页及内嵌外观页、`LaunchpadGroupOrderView`、`PlayerSettingsView`、`PrivacySecurityView`、`KeychainSettingsView`、`NastartDataExportContent`、`HelpAboutView`、`HelpTopicView`（`+16 pt` 顶距）、`DiagnosticLogsView`、`DiagnosticSummaryMetric` 及 `ReminderCreateView` 同步接入连续画布、`16 pt` 顶距、`DeviceInformationStyle.note` 与 `.monospacedDigit()` 数值。 | P1-c：影音库、剧集选季与音乐/播放器附属面板（`Emby` / `Plex` / `Navidrome` / `AudioStation` / 视频音频弹层）。 | 原生 VoiceOver 真实朗读、iPad 系统双 App Split View 窄窗及动态换宽真实偏移、真实 LAN/HTTPS/SMB 页面。 |
| **Apple TV** | 1. [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)：根切换器 `tvPageTheme(continuousCanvas: true)` 消除 `设备` 页顶部暖橙渐变色缝。<br>2. [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)：`TVDevicesView`、`TVDeviceConnectionPrompt`、`TVDeviceOverview`、`TVServiceDirectory`、`TVConnectionInfo`、`TVAgentStatusView`、`TVCertificateSecurity`、`TVConnectionsView`、`TVPlayerSettingsView`、`TVPrivacySecurity`、`TVHelpView`、`TVHelpTopicView` 全部接入 `continuousCanvas: true` 并使用 `TVTheme.note`。<br>3. 焦点记忆（A12）：`TVHelpView` 补 `@FocusState` / `rememberedTopic` 返回原主题卡；`TVPrivacySecurity` 补 `connectionsFocused` / `returnToConnections` 返回「连接管理」。 | TV 端影音详情、剧集选季、音乐/音频附属面板及后续精细排版。 | 实体 Siri Remote 按方向键 / Select / Back 逐步复核与十尺电视观看距离实测。 |

## 三、同数据、同视口前后截图与实测对照（iPad A16 / iPhone 13 / Apple TV 4K）

- **iPad A16 (`1180×820` 浅色标准字号 & `440 pt` 窄窗深色 `AccessibilityXL`)**：
  - 改前（`b2_light_devices_network_before.png`、`b2_light_mine_root_before.png`、`b2_dark_narrow_ax10_mine_diagnostics_before.png`）：`网络`、`我的` 与 `开发诊断` 顶部出现明显的暖粉/棕橙色过渡背景，且 `MineView` 顶部起点为 `y=114.5 pt`（导航底边 `86.0`）；此外未注 `DiagnosticLogStore` 前 `Help → 开发诊断` 直接崩溃。
  - 改后（`b2_light_devices_network_after.png`、`b2_light_mine_root_after.png`、`b2_dark_narrow_ax10_mine_diagnostics_after.png`、`b2_light_mine_help_topic_after.png`）：浅色全页统一连续 `#F9F9F7` 画布，深色全页 `#121214` 画布，`MineView` 起点对齐 `y=130.5 pt`（`+16 pt` 内联安全顶距），`Devices` 返回「网络」与 `Mine` 从 `隐私 → 钥匙串 → 导出数据 → 返回` 保持原行 `y`（`accuracy: 2`）；`HelpTopicView` 顶部统一 `16 pt` 留白；`开发诊断` 在 `440 pt` 窄窗 `AccessibilityXL` 下快捷操作与摘要零崩溃、零截断。
- **iPhone 13 (`390×844` 浅色标准 & 深色 `AccessibilityXL`)**：
  - 同流程 `Devices → 网络 → 返回` 与 `Mine → 播放器／隐私（钥匙串＋导出）／帮助（文章＋开发诊断）→ 返回` 全部保持原条目与连续画布，模板与容器回归一并通过。
- **Apple TV 4K (`1920×1080` `commandCenter` 深色)**：
  - 改前（`b2_tv_devices_root_before.png`、`b2_tv_devices_network_before.png`）：`设备` 与 `网络信息` 顶部存在暖棕渐变色偏。
  - 改后（`b2_tv_devices_root_after.png`、`b2_tv_devices_network_after.png`、`b2_tv_mine_help_return_after.png`）：`设备`、`网络`、`隐私` 与 `帮助` 均为纯 `#121214` 连续画布；软件遥控实证 `设备 → 网络 → Back` 回 `tv.device.network`、`我的 → 隐私 → 连接管理 → Back → Back` 回 `tv.privacy.connections` 再回 `tv.settings.privacy`、`帮助 → 第 2 项(连接与媒体服务) → Back` 精确回焦第 2 项。

## 四、终版编译与全量离线回归结果（最后一次源码修改后实跑）

1. **`iPhone 13` 模拟器 UI 回归**（[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift) 定向 6 项：`testBatch2DevicesAndMineRoundTrip`、`testP1TasksAndSyncDarkNarrowAccessibility`、`testP1LongImageDigestAtAccessibilityXL`、`testStackedContainerDirectoryReturnsToOriginalRow`、`testP0NASConnectionAndRecoveryFlow`、`testP0DeviceFilesDetailAndReturnPath`）：**`Executed 6 tests, with 0 failures (0 unexpected)`**。
2. **`iPhone 13` 模拟器单元测试**（`NastartTests`：`NonPlaybackPolicyTests` + `TaskNotificationTests`）：**`Executed 212 tests, with 1 test skipped (`testDeviceEnvironmentPublicEndpoints`), 0 failures (0 unexpected)`**（其中 `NonPlaybackPolicyTests` `201` 项含 `1` 跳过，`TaskNotificationTests` `11/11`）。
3. **`iPad A16` 模拟器 UI 回归**（[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift) 定向 5 项：`testBatch2DevicesAndMineRoundTrip`、`testP1SampleLight`、`testP1SampleDarkNarrowAccessibility`、`testP1InlineDetailLayout`、`testStackedContainerDirectoryReturnsToOriginalRow`）：**`Executed 5 tests, with 0 failures (0 unexpected)`**，并已导出目视核验前后对照截图。
4. **`Apple TV 4K` 模拟器 UI 回归**（[TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift) 定向 5 项：`testBatch2TVDevicesAndMineRoundTrip`、`testStackedDevicesTabFirstDownLandsOnFilesAndKeepsRowReturnFocus`、`testStreamlinedTVDevicesPrioritizesMediaAndRestoresFocus`、`testStreamlinedTVPlayerSettingsOmitsExternalPlaceholder`、`testFreeTVUserCanUseStackedThemeWhileGlassDeckNeedsPlus`）：**`Executed 5 tests, with 0 failures (0 unexpected)`**。
5. **`Apple TV 4K` 模拟器单元测试**（`NastartTVTests`，默认模拟器签名权限）：**`Executed 142 tests, with 0 failures (0 unexpected)`**（注：此前带 `CODE_SIGNING_ALLOWED=NO` 跑测时 `testTVNavidromeFavoritesCreatePlaylistAndRecentsRespectScopeAndRetry` 因无模拟 Keychain 权限失败 `5` 处并跳过 `2` 项；恢复默认模拟器签名重跑后 `142/142` 全过）。
6. **双平台通用 `arm64` 无签名构建**：
   - `generic/platform=iOS`：`Debug` 与 `Release` 均 **`** BUILD SUCCEEDED **`**。
   - `generic/platform=tvOS`：`Debug` 与 `Release` 均 **`** BUILD SUCCEEDED **`**。

## 五、未验项与转交 Muse 真机最小复验清单

- **未在本次闭环的项**（不记为已通过）：iOS / iPadOS 真机上的真实 Keychain 凭据、真实 HTTPS 证书与 NAS 资源监控页、iPad 真实系统双 App Split View 分屏与换宽偏移、原生 VoiceOver 真机朗读顺序与焦点返回；Apple TV 实体 Siri Remote 按键逐级回焦与十尺电视观看距离对比度；Batch 3（影音与音乐播放器附属面板）。

> **可直接转发给 Muse 的三端真机复验指令**：
> 在 `/Users/lagransun/workspace/Nastart` 当前完整工作树使用既有签名保数据覆装 `iOS`、`iPadOS` 与 `tvOS` Debug（勿 reset/clean，勿改 NAS、账号、端点、凭据、证书策略、配对、Plus 门控或播放状态机）：
> 1. **iPhone / iPad（栈列浅/暗＋标准/辅助字号 10＋iPad 真实双 App 分屏）**：依次走「设备 → 资源概览 / 套件 / 网络 / 证书与安全 / Nastart Agent → Back」与「我的 → 播放器 / 隐私与安全（钥匙串＋导出数据） / 帮助与关于（主题文章＋开发诊断） → Back」。核实无顶部橙/粉渐变色缝、底部/正文说明对比度可读、`开发诊断` 正常进入不崩且返回列表原项；并单独补测原生 VoiceOver 朗读顺序与 iPad Split View 换宽后选中保留。
> 2. **Apple TV 4K（实体 Siri Remote，`commandCenter` 深色＋`cleanGrid` 浅色）**：依次验「设备 → 网络信息 / Docker 容器 → Back」回原卡，「我的 → 隐私与安全 → 连接管理 → Back → Back」依次回「连接管理」与「隐私与安全」，以及「帮助与关于 → 任意第二项文章 → Back」回原帮助主题行。十尺距离核文字可读性与焦点框，回传各端包哈希与真机截图。
