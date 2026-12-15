# 界面规范统一（P0 共享规则与两条端到端路径 + P1 交互与代表性二级页收口）

- 日期：2026-12-15
- 分支工作区：`/Users/lagransun/workspace/Nastart`（保留全部未提交改动，未做 reset/clean/revert，未覆盖签名/安装真机或修改 NAS、账号、端点、凭据、证书、配对、Plus 门控、CarPlay 或播放状态机）
- 对照参考：
  - [CLAUDE-IPHONE18-INTERACTION-AND-DETAIL-AUDIT.md](../../../design/CLAUDE-IPHONE18-INTERACTION-AND-DETAIL-AUDIT.md)
  - [CODEX-2026-12-15-DEVICE-STYLE-UI-SIMPLIFICATION.md](CODEX-2026-12-15-DEVICE-STYLE-UI-SIMPLIFICATION.md)
  - 内部视觉与对齐样板：`DevicesView`（「设备」页）

## 一、本批完成内容与复用的共享组件

### 1. P0 共享界面规则（`AppTheme.swift` + 本地化文案）
- **对比度与四级排版语义**：
  - 将 `AppTheme.secondaryInk` 从浅色约 `3.86:1` 提升为浅色 `(0.340, 0.330, 0.310)` / 深色 `(0.745, 0.737, 0.718)`，确保功能说明文案在浅/暗实际背景达到 `>= 4.5:1`（由 `NonPlaybackPolicyTests` 单测守门，不靠全局加粗）。
  - 将 `heroSerifFont`、`rowTitleFont`、`captionDetailFont`、`capsuleFont` 改为随 Dynamic Type 缩放的语义字体（并新增 `AppTheme.pageTitleFont`），保持行标题常规字重、不截断或强行缩字。
- **复用并扩展共享交互行与空态壳**：
  - 提炼共享 `NastartAdaptiveMenuRow`（`AppTheme.swift` `#if !os(tvOS)`）：统一「设备」页式 `20 pt` 线性 SF Symbol 图标列、标题与右侧 `Menu` 值对齐；辅助大字号（`isAccessibilitySize`）下右侧值自动换至第二行缩进对齐。
  - 扩展 `NastartIconValueRow` 于 `AccessibilityXL` 等大字号下将右侧值换行缩进至 `AppTheme.informationTitleOffset`，避免当前值与进入箭头互相挤叠。
  - 扩展 `NastartEmptyStateCard` 支持单个主 CTA（`actionTitle` / `actionIdentifier` / `action` + `AppTheme.accentDeep`）。
  - 为 `NastartHalfSheetShell` 关闭按钮补齐最小 `44×44 pt` 点击热区。
- **不重造主题、不动图六样板**：保留现有清流、栈列、流光主题性格及 `DevicesView`（图六）根页结构，复核清流启动台（`LaunchpadNASStatus` 紧凑摘要、`需关注` 叹号弹层）、`TasksView`（监测只读跳转与历史指示点/时间下沉详情）及 `PlayerSettingsView`（音频项图标与扩展说明），仅补交互与规范缺口。

### 2. P0-1：`设备 → 文件 → 搜索／筛选 → 打开条目 → 返回`（`DevicesView.swift`）
- 搜索和媒体类型筛选均为 `FileBrowserView` 当前视图内的过滤状态（`itemsBeforeMediaFilter` + `FileBrowserMediaFilter` 统一作用于列表与网格），不再分裂成独立页或额外点击层级。
- 在工具栏选项菜单将媒体筛选收整为稳定可定位的 `Menu`（`devices.files.options.filter` + `devices.files.filter.<rawValue>`）；网格筛选标签保持 `>= 44 pt` 热区。
- 清空搜索词（`onChange(of: query)`）或点击搜索空态单一 CTA「清除搜索」均保留已有排序、媒体筛选与视图模式，并恢复至对应滚动锚点；原条目因刷新消失时按 `FileBrowserReturnResolver` 退回同组相邻项并提示（扩大 `returnFallbackBanner` 关闭键至 `44×44 pt`）。
- 区分空目录、无搜索结果、无筛选结果三类双行空态 + 单一清晰操作（`NastartEmptyStateCard`）；顶部局部失败与回退横幅改用 `AppTheme.groupedBackground` + `Divider()` 保持画布连续，保留「首个缓存文件」直接可点。

### 3. P0-2：`连接 NAS／恢复连接 → 键盘 → 失败 → 就地重试／取消`（`LaunchpadConnectionViews.swift`）
- 增加 `@FocusState` 键盘回车顺次推进与 Host/Port 就近字段校验（`connect.validation.host`、`connect.validation.port`）。
- 底部安全区统一承载单个不截断错误条 `inlineBottomErrorBanner`（`connect.inline.error`）+ 保留填写与保存配置说明（`connect.inline.preserved_hint`）+ 就地重试（`connect.inline.retry`）+ 主连接按钮（`connect.form.submit`）；`passwordToggleButton` 热区扩至 `44×44 pt`。
- 修复并实图复核 **AX10 辅助大字号下的底部横幅挤压缺陷**：在 `dynamicTypeSize.isAccessibilitySize` 下改用全宽可滚动错误正文（`ScrollView` 最大高 `132 pt`，全文不截断）+ 独立重试行，避免长错误信息挤压上方表单导致无法滚回修改输入。
- `allowsSelfSignedCertificates` 等安全提醒在收起高级选项时仍保持就地提示（`connect.security.collapsed_notice`）；取消不保存、已有端点与凭据不动，Agent 独立配对明确留在高级选项中不冒充 DSM 登录。

### 4. P1：按交互类型推广与代表性二级／三级页收口（`MineView.swift`、`LaunchpadView.swift`）
- `PlayerSettingsView` 接入共享 `NastartAdaptiveMenuRow`。
- `AppearanceSettingsView` 与 `LaunchpadThemeGalleryView`（`LaunchpadThemeCardLabel`）统一使用 `DeviceInformationStyle.note` 与非纯色选中标记（`checkmark.circle.fill` + `AppTheme.accentDeep`），保留各自主题风格。
- `LaunchpadView.swift` 的播放附属选择面板关闭按钮补齐语义标签 `action.close`；延续既有的「关闭选择面板不重建播放器、不切曲、不跳时、不改变播放／暂停意图」。
- Apple TV 端本轮未直接修改 UI（不搬运手机胶囊、搜索框或触屏手势），后续沿「十尺可读、信息主次下沉与实体 Siri Remote 回焦」路线单独迁移。

## 二、改动文件清单
- [ios/Nastart/Nastart/Core/Design/AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)
- [ios/Nastart/Nastart/Features/Devices/DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)
- [ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)
- [ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)
- [ios/Nastart/Nastart/Features/Mine/MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)
- [ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)
- [ios/Nastart/Nastart/en.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)
- [ios/Nastart/NastartUITests/OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)

## 三、构建与三设备模拟器回归结果（终版编辑后复跑）
1. **iPhone 18 Pro Max（iOS 27.0 模拟器，`F4428824-7995-4681-AC94-7728A99C65AA`，440 pt 宽屏 + AX10 + 深色英文）**：
   - `xcodebuild test`: `NastartTests/NonPlaybackPolicyTests` + `TaskNotificationTests` + `OfflineMediaUITests` 5 项（`testP0DeviceFilesDetailAndReturnPath`、`testP0NASConnectionAndRecoveryFlow`、`testP2PartialFileFailureKeepsFirstCachedFileVisibleAtAccessibilityXL`、`testAudioAccessoryOptionsKeepLyricsAndSleepSelectionAtLargeText`、`testClaudeDesignSpecBeforeCapture`）：**221 passed, 1 pre-existing skipped (`testDeviceEnvironmentPublicEndpoints`), 0 failed**。
2. **iPhone 13（iOS 26.5 模拟器，`FB419079-E9C7-40A0-97D9-7F884CED5777`，390 pt 窄屏 + AX10 + 深色英文）**：
   - `xcodebuild test`: `OfflineMediaUITests` 4 项（`testP0DeviceFilesDetailAndReturnPath`、`testP0NASConnectionAndRecoveryFlow`、`testClaudeDesignSpecBeforeCapture`、`testSixScreensPolishConsistencyEdgeStates`）：**4 passed, 0 failed, 0 skipped**。
3. **iPad (A16)（iOS 26.5 模拟器，`C4B7761A-2367-4507-A858-FC2B081F6918`，横屏宽窗 + 竖屏 820 pt 窄窗 + AX10）**：
   - `xcodebuild test`: `OfflineMediaUITests` 5 项（含上述 4 项 + `testVideoMoreSettingsAt820PointsAndAccessibilitySize10`）：`xcresult` 动作指标 **testsCount: 5, testsFailedCount: 0, testsSkippedCount: 0**，并导出核验 iPad 横屏/竖屏实屏 PNG。
4. **通用 iOS `Release` 无签名编译**：
   - `xcodebuild -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build`：**退出码 0（通过）**。

## 四、改前／改后对比与 Muse 真机验收清单
- 改前／改后实屏截图已留存于本次任务产物目录，覆盖 `iPhone 18 Pro Max`（BEFORE 与 AFTER）、`iPhone 13`（390 pt AFTER）及 `iPad`（820 pt AX10 / 横屏宽窗 AFTER），重点核对搜索空态清空保留筛选、主机 `nas.local` 就近校验、失败留表与 AX10 底部可滚动错误区、外观画廊深色英文对比度及文件详情回原锚点。
- **仍待 Muse 在真机独立验收（模拟器不可替代项）**：
  1. **系统双 App 分屏（iPad Split View）**：在真机分屏从宽窗滑窄再拖宽时，验证文件/设置/剧集详情仍保留原选中项、筛选条件与滚动锚点。
  2. **原生 VoiceOver 实测**：真机开启 VoiceOver 走完「启动台/设备 → 文件 → 筛选与搜索 → 详情 → 返回」「连接 NAS / 修复连接（校验、报错、重试与取消）」「外观 → 主题画廊」「播放附属选择面板关闭不扰动播放意图」，确认读屏焦点顺序、选中态及错误播报无误，且隐藏父页不穿透响应。
  3. **真实 NAS／局域网／证书与已授权媒体库**：在非离线夹具环境下验证连接失败（保持已存配置不写坏）、自签名风险提示、真实 SMB 文件往返与已保存音频/视频设置闭环。
  4. **Apple TV 实体 Siri Remote & 十尺可读性**：后续另开 TV 窗口对照同一信息主次标准迁移并实机验收。
