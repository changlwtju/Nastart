# 2026-12-13 容器脱敏指纹收紧、战列视觉与事项字重修复及剧集详情第三批交接

日期：2026-12-13  
工作树：`/Users/lagransun/workspace/Nastart`（保留当前完整未提交修改，未执行 `reset`/`clean`，未改动签名、配对、账号、端点、证书、CarPlay 禁用与 TV Release CloudKit 门槛，未自行覆装真机）

## 1. 本批已完成内容

### 1.1 容器详情「脱敏适配指纹」收紧（P1）
- **[ServiceWebUIProber.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/ServiceWebUIProber.swift)**：
  - 将原先宽松前缀匹配 `allowedDockerLabelPrefixes` 改为精确允许清单 `allowedDockerLabelKeys`（仅 21 个内部提示键，维持 `parseDockerLabels` 内部服务识别不变）与 `allowedFingerprintLabelKeys`（15 个排障结构键，`TVServiceDetailView` 展示与 `ServiceDetailView` 复制共用同一清单）。
  - 新增 `sanitizeFingerprintLabels(_:)`、`sanitizedDockerLabelValue(_:forNormalizedKey:)`、`containsExplicitHostFilesystemPrefix(_:)`、`containsHostFilesystemPath(_:)`、`containsDigestOrCredentialArtifact(_:)` 与 `sanitizeFingerprintScalar(_:)`，排除宿主机路径（`com.docker.compose.project.working_dir`、`config_files`、`/volume...`、`C:\...`）、配置／镜像摘要（`config-hash`、`revision`、`sha256:...`、16+ 位十六进制串）、未验证自定义标签键值及纯文本凭据；并修正 `sanitizeWebHintURL` 对已脱敏 `<host>` 的二次幂等性，`redactedImageOrPackage` 同步防护摘要与宿主机路径。
  - 保留 `source`、`name`、脱敏 `target`、`category`、`visibilityReason`、安全 `webTitle`、`ports`、脱敏 `endpointShape` 及允许清单内安全标签，未改变内部服务识别与任何 NAS 请求。
- **[ServiceWebUIProberTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/ServiceWebUIProberTests.swift)**：
  - 新增 `testFingerprintAndSanitizeLabelsExcludeComposePathsDigestsAndUnverifiedCustomLabels`，使用合成宿主机路径、Compose/OCI 摘要与敏感标签验证 `sanitizeDockerLabels`、`parseDockerLabels` 识别保持与 `redactedFingerprint` 原生/二次过滤输出完全一致且无泄漏。

### 1.2 iPhone 18 真机状态核实与战列／事项／启动台胶囊修复
- **iPhone 18 现装事实核对**：依据 [MUSE-2026-12-13-STACKED-RESOURCE-PALETTE-DEVICE.md](MUSE-2026-12-13-STACKED-RESOURCE-PALETTE-DEVICE.md)、[MUSE-2026-12-13-STACKED-APP-LAYOUT-BATCH-1-DEVICE.md](MUSE-2026-12-13-STACKED-APP-LAYOUT-BATCH-1-DEVICE.md) 与 [MUSE-2026-12-13-STACKED-CONTAINERS-AND-TV-CATEGORY-DEVICE.md](MUSE-2026-12-13-STACKED-CONTAINERS-AND-TV-CATEGORY-DEVICE.md)，`iPhone 18 Pro Max`（`00008160-001468D401A0000A`，`iOS 27.0`）仍停留在 `08:53:27` 装机的 Debug **`1f1f59a4…`**；首批（`2a2036d9…` 去竖线）与第二批（`997b21f4…`）均跳过 18，因此 18 上仍见旧包遗留的左侧竖线。当前工作树 `ios/Nastart/Nastart` 已无通用行装饰竖线。
- **事项字重修复（[TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)、[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)）**：
  - 将触发 UIKit `UISegmentedControl` 自动加粗「监测项／待处理／历史」的 `.pickerStyle(.segmented)` 替换为常规划分段栏按钮（`.font(.subheadline.weight(.regular))`，保留选中态与 `tasks.segment.*` 标识），并将 `NastartEmptyStateCard`（「暂无待处理／暂无历史」）、`ReminderWatchRow`、`TaskRow` 与通知横幅由 `.semibold`/`.medium` 改为 `.regular`。
- **启动台收窄胶囊与战列差异化（[MetricPill.swift](../../../../ios/Nastart/Nastart/Shared/MetricPill.swift)、[LaunchpadSharedViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadSharedViews.swift)、[LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)、[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)、[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)）**：
  - 移除 `MetricProgressBar` 中压扁胶囊的 `ProgressView(...).scaleEffect(x: 1, y: 0.72)`，改用原生等高 `6 pt` 全宽圆角胶囊条。
  - 调整 `DeviceSummaryPanel` 在 `.commandCenter` 下的资源栏：`commandMeterWidth` 提至 `148`，iPhone 等紧凑宽度自动切换为 3 条横向遥测行（`名称 | 全宽进度条 | 等宽百分比`），解决 3 列并排挤压成过窄微条的问题。
  - 增强战列辨识度（不恢复左竖线）：`NastartThemeBackground` 为 `.commandCenter` 增加顶部冷色层次过渡，`nastartStackedGroup()` 与 `.commandCenter` 概览卡统一使用 `12 pt` 圆角 + `accent` 细边框、`CommandCenterLaunchpad` 增加分组汇总徽标与架构化组头浅色带、行状态采用等宽轻量标签，并同步更新主题预览图 `commandPreview`。

### 1.3 栈列第三批：完整影视剧集详情跨页路径（媒体库 → 剧集详情 → 选季 → 返回原海报）
- **保留不动范围**：`cleanGrid`（清流）、`glassDeck`（流光）、海报网格密度/列宽与播放器主控均保持原样。
- **迁移实现（[SeriesViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SeriesViews.swift)、[LibraryPosterWall.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift)）**：
  - 仅在 `appearance.commandStyle == true` 时启用栈列布局：
    - **iPhone 窄窗 / iPad 竖窗及分屏窄窗（`< 900 pt` 或辅助大字号）**：单栏叠放剧集摘要卡 +「选择季」入口列表（`network.season.open`），点击进 `NetworkSeasonPage` 栈列剧集卡片（`network.episode.open`）再进文件详情；两级返回可回原剧集海报。并在 `LibraryPosterWall` 与 `NetworkSeriesPage` 的 `.navigationDestination` 透传 `dynamicTypeSize` 环境。
    - **iPad 宽窗（`≥ 900 pt` 且常规字号）**：左栏 `network.series.stacked.leading` 放置剧集摘要与交互选季按钮（`network.season.open`），右栏 `network.series.stacked.trailing` 随选中季即时切换剧集列表与演职员。
    - **Apple TV（`1920×1080`）**：顶部摘要卡 + 下方同顶沿对齐的双栏焦点区（左栏「选择季」`460 pt` + 右栏选中季剧集）。上下移动季按钮即时预览剧集，右键顺畅横移入单集列表，确认进单集/季页，`Menu` 返回分别恢复 `tvFocus` 到原单集／原季，再次 `Menu` 回海报墙由 `LibraryPosterWall.restorePosterFocusIfNeeded`（`lastOpenedPosterID`）精确恢复焦点到原剧集海报。
- **离线隔离回归夹具与 UI 测试（[OfflineUIScenario.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/OfflineUIScenario.swift)、[OfflineMediaScene.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/OfflineMediaScene.swift)、[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)、[TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift)）**：
  - 新增无网络/无真实 NAS 数据的合成场景 `stacked-series-path`（含两部剧集、第 1／第 2 季与简介），补齐 iPhone 窄屏、iPad 横屏宽窗／竖屏窄窗／辅助大字号单列收拢与 Apple TV 双栏切季及返回第二张原海报焦点测试。

## 2. 本轮最后改动后实测与构建结果

- `swift test --package-path ios/Nastart/Packages/NetworkMedia --filter ServiceWebUIProberTests`：**`7/7`** 通过（`0` 失败）。
- iPhone 13 模拟器（`FB419079-E9C7-40A0-97D9-7F884CED5777`）`NastartUITests` 定向 7 项（含新增剧集路径与大字号、Launchpad、容器返回、主题预览及既有 WebDAV 海报对照）：**`7/7`** 通过（`0` 失败）。
- iPad A16 模拟器（`E34E8DD8-0C53-4D24-BB2A-E896E7366544`）`NastartUITests` 定向 6 项（含横屏宽窗双栏、竖屏窄窗单列收拢、辅助大字号单列收拢、Launchpad、容器返回与 WebDAV 剧集对照）：**`6/6`** 通过（`0` 失败）。
- iPhone 13 模拟器 `NastartTests` 定向 3 套件（`ServiceVisibilityIdentityTests`、`TaskNotificationTests`、`NonPlaybackPolicyTests`）：执行 **`214`** 项（`1` 跳过，`0` 失败）。
- Apple TV 模拟器（`8AC459A5-42DE-48F5-8003-C26B19B4E969`）`NastartTVTests`：**`138/138`** 通过（`0` 失败）；`NastartTVUITests` 定向 3 项（含 `testOfflineStackedSeriesPathSwitchesSeasonAndRestoresOriginalPosterFocus`）：**`3/3`** 通过（`0` 失败）。
- 通用无签名构建（`CODE_SIGNING_ALLOWED=NO`）：`generic/platform=iOS Debug`、`generic/platform=iOS Release`、`generic/platform=tvOS Debug`、`generic/platform=tvOS Release` 全部 **`BUILD SUCCEEDED`**。

## 3. 转交 Muse 真机验收要点

1. **先逐台重签并保数据覆装本轮完整工作树**（含 **iPhone 18 Pro Max** 结束 `1f1f59a4…` 滞后状态；保留各机现有配对、原 DSM 域名＋端口与 CarPlay/TV Release 门槛；核对每台主程序 SHA-256 与安装前后偏好一致）。
2. **容器指纹真机复验（tvOS 27.2 实容器 Navidrome）**：查看容器详情末尾「脱敏适配指纹」与 iOS 复制指纹内容，确认仅保留允许清单项，不再显示 `working_dir`、`config_files`、`config-hash` 或 OCI `revision` 摘要，且容器发现、分类与打开行为不变。
3. **战列视觉、事项字重与胶囊真机验收（iPhone 13／iPhone 18／iPad A16）**：
   - 核实「设备／事项／我的」均无左侧装饰竖线（重点确认 iPhone 18 已消线）；
   - 核实「事项」页「监测项／待处理／历史」分段文字与空态/列表文字已呈常规字重；
   - 核实「战列」主题下启动台资源条为正常等高全宽横向条、无过窄挤压胶囊，且与「清流／流光」在画布层、外框与组头上差异清晰。
4. **第三批剧集详情真机实屏与遥控**：
   - iPhone 窄屏：媒体库 → 剧集详情 → 选季 → 选集页面 → 两级返回原剧集海报；
   - iPad：横屏双栏同读（左季切右集）、真实 Split View 窄窗与辅助大字号自动单列，补充原生 VoiceOver 聚焦；
   - Apple TV 实体遥控：海报墙移至非首部多季剧集 → 右侧剧集与下方多季移动聚焦 → 进单集详情 → 连按 Menu 逐级返回并实证焦点回到原剧集海报。
