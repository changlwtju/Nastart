# 2026-12-15｜按「设备」页收简六图复查补漏与离线回归收口

在已有 [CODEX-2026-12-15-DEVICE-STYLE-UI-SIMPLIFICATION.md](CODEX-2026-12-15-DEVICE-STYLE-UI-SIMPLIFICATION.md) 的基础上，逐项对照用户 6 张实机截图与全站约束，修复了清流离线/缓存回退与 16 pt 对齐、0 告警标题保持、「事项」只读监测详情、历史状态灯配色规则以及播放器音频设置 `AccessibilityXL` 截断问题，并完成改前／改后双端模拟器与 Release 构建验证。不改 `DevicesView`（图六）、Apple TV、`commandCenter`/`glassDeck` 主题、NAS、凭据、证书、配对、Plus 门控或播放状态机，未自行签装真机。

## 本批修正项（基于当前工作树补齐缺口）

1. **清流启动台 NAS 摘要与「存储与媒体」（[LaunchpadSharedViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadSharedViews.swift)、[LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)）**
   - 修复断连／缓存回退态时 `DeviceSummaryPanel` 落回旧版大块 `stackedSummary`、以及 `ProductLaunchpad` 传出 `compactEntrance: connection.isConnected` 导致出现旧版 `"浏览文件 · 整理媒体库"` 厚卡的问题：清流主题统一渲染紧凑单行，且 `LaunchpadNASStatus.init` 显式拦截 `data == .unavailable` 避免异常时误显「在线」。
   - 将清流 `DeviceSummaryPanel`（`cleanGridHorizontalInset`）与 `LaunchpadMediaShortcuts`（`compactEntrance`）统一至 `16 pt`（`MediaInformationPageLayout.rowInset`）水平内距与 `minHeight: 48`，对齐 `ServiceListRow` 与 `DevicesView` 外沿及文字起点。
   - `ServiceGroupSection` 分组头部补充 `.frame(minHeight: 44)` 与 `.contentShape(Rectangle())`，修复平铺样式下点击空白折叠热区无效的问题。

2. **清流「需关注」位置（[LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)）**
   - `CleanLaunchpadAttentionHeader` 改为在 `!services.isEmpty` 时保留「服务分组」标题，仅当 `issues.isEmpty` 时隐藏 `!` 告警按钮（而非隐藏整个分区标题）；有告警时 VoiceOver 维持「需关注 N 项，按钮」，进出单条服务详情并关闭列表后保持启动台原组展开状态。

3. **「事项」只读监测详情、说明入口与历史状态点（[TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)）**
   - 将「监测项」中证书、域名、Agent 配对与存储空间行点击后的默认目标，由可编辑保存的 `ReminderCreateView` 表单替换为只读 `TaskWatchDetailView`（展示当前状态、剩余天数／域名／配对与心跳说明／存储占用及监测阈值），并在底部提供按需跳转「前往配对 Agent」（未配对时）与「创建自定义提醒」的次级入口，避免误触打开可写表单。
   - 在「监测项」操作区末尾新增默认收起的 `DisclosureGroup`「自动监测说明」（`tasks.watch.auto_help`），供按需展开阅读。
   - 新增可测 `TaskStatusDotTone.resolve(isUrgent:lifecycle:)`，移除 `TaskRow.dotColor` 中按 `subject?.event == .service / .domain` 硬编码染红的逻辑，历史与待处理均严格依据严重度／生命周期语义（`isUrgent` / `.expired` 红、`.muted` / `.authorizationDenied` 灰、其余预警琥珀）着色；`historyAccessibilityValue` 在缺少匹配对象时回落具体 `subtitle` 而非只读「历史」；`TaskDetailView` 直接按真实 `completedAt` 显示归档时间（`completedAt == nil` 时不伪造或回退 `createdAt`）。

4. **「我的 → 播放器」音频区对齐与大字号（[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)、[Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) / [en](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)）**
   - 收紧蜂窝开关文案为 `蜂窝转码（MP3）`（偏好键与 `.directPassthrough` 显隐条件不变）。
   - 用 `AudioOptionMenuRow` 替代默认 `.pickerStyle(.menu)` 在长文案和 `AccessibilityXL` 下的省略号截断：标准字号保持图标与标题左对齐（`.multilineTextAlignment(.leading)`）、当前值与上下箭头右对齐；`isAccessibilitySize` 时将完整当前值移至第二行并按标题起点对齐，不缩字、不截断。
   - 将默认收起的就地说明（`mine.players.audio.help`）扩展为「音频规则说明」，覆盖文本显示、上下曲切换范围、Audio Station 默认策略及蜂窝 MP3 适用条件，并保留原有 `仅改变曲目和歌词的显示...` 首段语义。

5. **离线夹具与回归补充（[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)、[AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)、[TaskNotificationTests.swift](../../../../ios/Nastart/NastartTests/TaskNotificationTests.swift)、[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)）**
   - 仅在 `OfflineRootStoresHost` 离线 UI 测试夹具新增 `--offline-ui-healthy-services` 参数用于验证 0 告警启动台，不影响生产路径。

## 离线与编译验证

- **iPhone 13 模拟器**（`FB419079-E9C7-40A0-97D9-7F884CED5777`，终版编辑后重跑）：
  - `NastartTests/TaskNotificationTests`：`13/13` 通过（含新增 `testTaskStatusDotToneUsesSeverityAndLifecycleNotServiceKind` 与 `testLaunchpadNASStatusNeverShowsOnlineWhenDisconnectedOrUnavailable`）。
  - `NastartUITests/OfflineMediaUITests`：`6/6` 通过（`testCleanGridCompactLaunchpadOpensAttentionOnDemand`、`testCleanGridTaskHistoryMovesDiagnosticsToDetail`、`testCleanGridAudioSettingsHelpIsOnDemand`、`testSixScreensPolishBaselineCapture`、`testSixScreensPolishConsistencyEdgeStates`、`testBatch2DevicesAndMineRoundTrip`），对比检查浅暗、标准／`AccessibilityXL`、0 告警无叹号、有告警返回保留组折叠、离线回退不显「在线」、只读监测详情无「保存提醒」、历史列表无归档时间／详情带真实时间及音频默认收起与 `AX10` 完整值截图。
- **iPad A16 模拟器**（`C4B7761A-2367-4507-A858-FC2B081F6918`，同轮 `test-without-building`）：
  - `OfflineMediaUITests`：`5/5` 通过（覆盖宽屏横屏与竖屏 0 告警／离线态／只读监测详情／音频 `AX10` 截图）。
- **构建与文档检查**：`git diff --check` 无异常；通用 iOS `Release` 无签名构建及 `check_documentation.py` 见本批最终结果。

## 交 Muse 真机验收清单（本次未自行覆装真机）

1. 先按规范构建/核对最新包 SHA-256 并保数据覆装 iPhone 13 / iPad（以及需复验时的 iPhone 18），无测试环境变量正常启动，记录设备身份与偏好一致。
2. **清流启动台**：核对「NAS 名称 · 状态 · 连接详情」与「存储与媒体」左沿对齐；在 0 告警场景确认「服务分组」保留且无 `!`；在断连/刷新失败态确认 NAS 不显示「在线」；在有告警场景点击 `! N`，进入服务详情后关闭，确认保留原分组展开/折叠状态；打开原生 VoiceOver 确认 `!` 朗读「需关注 N 项，按钮」。
3. **事项**：点击「证书 / 域名 / Agent 配对 / 存储空间」确认进入只读详情页而非「新建提醒」表单，核对剩余天数/域名/配对/占用数值及下方默认收起的「自动监测说明」；进入历史详情再返回，确认列表不含时间、详情显示真实归档时间（无真实时间不伪造），VoiceOver 在历史行朗读具体异常。
4. **我的 → 播放器（音频）**：切换系统大字号（含辅助字号 10）核对标题左对齐、当前值第二行完整不截断、「蜂窝转码（MP3）」在直通下显隐一致、「音频规则说明」默认收起且展开可读，切换一轮选项确认原偏好保存与播放策略未受影响。
5. **独立延后项不变**：Apple TV 实体 Siri Remote、iPad 原生 Split View 双 App 分屏及各端未闭环的真实音频/影音库复验仍按原单列清单执行。
