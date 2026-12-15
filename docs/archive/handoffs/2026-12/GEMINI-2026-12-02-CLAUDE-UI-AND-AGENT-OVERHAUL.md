# 2026-12-02 Claude 规范 UI 重塑与 Agent 四步引导落地交接

- **执行方**：Gemini（路线 A 第一轮全端实装落地）
- **无损回退基线**：本地 Git 提交 `c71da95` / 标签 `checkpoint/pre-claude-ui-2026-12-02`（未推送远端；含 T01–T06、P0–P3、P2 #6 返工与 Audio Station 复播修复；若不满意随时 `git reset --hard checkpoint/pre-claude-ui-2026-12-02` 一秒还原）。
- **设计参考**：[Claude iOS App UI 只读对标报告](MUSE-2026-12-01-CLAUDE-IOS-UI-REFERENCE.md)（§9 v0.1 规范草案）、[竞品对标与 UI 基线](MUSE-2026-12-01-COMPETITOR-AND-UI-BASELINE.md)（My Servers 引导）及 [NastartTV 视觉审计](MUSE-2026-12-01-TVOS-UI-VISUAL-AUDIT.md)。

## 一、已完成的代码改造清单

1. **设计系统底座与通用组件**（[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)）
   - 落地 Claude 暖灰单色色板与深浅反色：浅色 `#F9F9F7` 暖米白底 / `#FFFFFF` 卡片 / `#1F1F1F` 主字 / `#7E7D7B` 次字 / `#CC7D5F` 品牌橘 / `#F0EFEF` 控件填充；深色 `#121214` 底 / `#1C1C1E` 卡片 / `#414141` 选中行 / `#343434` 输入栏 / `#D97953` 提亮橘 / 黑白反色主按钮；`NastartPageTheme` 默认（含 `.cleanGrid`）全量生效。
   - 统一尺寸常量与组件：`smallCapsuleHeight = 35.7`、`mediumCapsuleHeight = 44`、满 pill `NastartPillButtonStyle`、卡片圆角 `cardCornerRadius = 24`、`sheetCornerRadius = 28`、`sectionHeaderHeight = 40`、`settingsRowMinHeight = 51.5`、`floatingMenuRowHeight = 42`（右缘 `14pt`）。
   - 新增共享组件：`NastartSectionHeader40`、`NastartSkeletonRows`（固定 3 行圆头像+长短条）、`NastartEmptyStateCard`（居中图标+两行文案）、`NastartChoiceCard`（三选一 `102pt` 高卡片）、`NastartSixDigitOTPEntry`（6 格 OTP 输入）、`NastartFloatingMenuOverlay`（`···` 浮动菜单卡）、`NastartHalfSheetShell`（`98×24` 居中抓手 + 左上 `36×36` 关闭钮 + `#available(iOS 16.4, *)` 圆角兼容）。

2. **Agent 极简四步引导 + 6 格 OTP**（[LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)、[AgentInstallWizard.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AgentInstallWizard.swift)）
   - `AgentSetupGuideView` 重构为「① 装服务 → ② 看码/扫码 → ③ 选方式配对 → ④ 本机加密存」四步引导 + 三张 `NastartChoiceCard`（「局域网发现 / 扫描二维码 / 地址直连」）。
   - 新增「配对码与二维码从哪看？」直觉卡片与一键复制 `nastart-agent show-config` 命令，配合 `AgentInstallWizard` 新增第 4 步配对码/二维码说明；内置 `NastartSixDigitOTPEntry` 6 格 OTP、局域网扫描骨架屏/空态及断开 Agent `confirmationDialog` 二次确认。

3. **启动台「一屏一主角」、我的三级导航、设备/事项 & iPad 侧栏**
   - [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift) / [LaunchpadSharedViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadSharedViews.swift) / [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)：`ProductLaunchpad` 首页主屏收敛为「NAS 概览卡 + 存储与媒体卡 + 核心媒体/收藏分组」，次要分组（下载/网络/工具）与「其他已发现服务与容器」收拢进 1 键打开的 `NastartHalfSheetShell` 底部半高 Sheet；顶栏升级为搜索 + `···` `NastartFloatingMenuOverlay`；`ServiceListRow` 与抽屉改用 `AppTheme.secondarySurface` 与 `24pt` 圆角联动深浅色。
   - [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) / [ThirdPartyAcknowledgementsView.swift](../../../../ios/Nastart/Nastart/Features/Mine/ThirdPartyAcknowledgementsView.swift)：「我的」拆分为「账户与同步 / 外观与播放 / 安全与关于」三组 `40pt` 标题白卡（`51.5pt` 行高、去除 `-12` 顶负边距）；「第三方许可与致谢」改为「◂ 我的」返回胶囊 + 底部应用内查验地址栏。
   - [AppTabRootView.swift](../../../../ios/Nastart/Nastart/App/AppTabRootView.swift)：iPadOS `< 18` `NavigationSplitView` 移除切 Tab `.id(...)` 销毁以保持导航栈，侧边栏对齐 `48pt` 行高与 `NastartThemeBackground`。
   - [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift) / [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)：统一 `NastartEmptyStateCard`、`.refreshable` 下拉刷新与 `NastartSectionHeader40`，移除 `-12` 负边距。

4. **媒体库三态与播放器控制条右端收拢**
   - [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift) / [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)：加载态替换 `NastartSkeletonRows`、空态替换 `NastartEmptyStateCard`，Audio Station 顶栏接入 `NastartFloatingMenuOverlay`，Navidrome 详情页按钮改用 `NastartPillButtonStyle`，完整保留音频复播修复。
   - [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) / [NowPlayingListView.swift](../../../../ios/Nastart/Nastart/Playback/NowPlayingListView.swift)：`SharedBuiltInPlayerView.playbackControls` 改为进度条独立占一行、底部「左功能 · 右侧 `8.5pt` 紧凑收拢播放控制」布局。

5. **Apple TV (`NastartTV`) 顶栏胶囊与卡片重塑**（[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)、[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)、[MediaPosterCard.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaPosterCard.swift)）
   - 统一 tvOS 顶栏「搜索媒体」「更多（`MediaLibraryMenu`）」「仅看收藏」及返回按钮为同高 `58pt` 满 pill `TVCapsuleButtonStyle`（修复先前一个填充、一个裸文字参差）；
   - `TVRootTabStyle` 适配黑白反色选中态；`TVLibraryView` 分类大卡压缩至 `220pt` 释放首屏「继续观看」空间并加深底部暗角渐变遮罩；`TVMediaShelf` 进度条加粗至 `6pt` 胶囊轨并提高副标题对比度；pushed `TVJellyfinEntry` 顶栏新增可聚焦「返回」胶囊。

## 二、离线编译与模拟器自验（末次改动后执行）

1. **`iPhone 17e` 模拟器**（`AA9731E7-B98F-4721-914C-7BFD0337FD33`，`ENABLE_DEBUG_DYLIB=NO`）：
   - `xcodebuild test` 执行 **53 项，0 失败**：`MiniPlayerTests` 13/13、`LaunchpadAgentHealthTests` 8/8、`AgentContractAndLifecycleTests` 4/4、`TaskNotificationTests` 11/11、`ServiceVisibilityIdentityTests` 2/2、`CloudSyncRecordSplitTests` 7/7、`VideoPlayerGestureAndPictureTests` 6/6、`NonPlaybackPolicyTests/testReadableWidthAdaptsToWidePadViewports` 1/1。
2. **`iPad (A16)` 模拟器**（`0956FBC7-5407-4FF5-B6F7-9F92D3EB8454`，`ENABLE_DEBUG_DYLIB=NO`）：
   - `xcodebuild test` 执行 **25 项，0 失败**：`MiniPlayerTests` 13/13、`TaskNotificationTests` 11/11、`NonPlaybackPolicyTests/testReadableWidthAdaptsToWidePadViewports` 1/1。
3. **`NetworkMedia` Swift Package**：
   - `swift test --filter "AudioStationClientTests|LocalMetadataTests|TaskAutomationTests|PlaybackSleepTimerTests|TVPlaybackPreferencesTests|ServiceWebUIProberTests|SubsonicClientTests|PlexClientTests|EmbyClientTests|SFTPClientTests"` 执行 **63 项，0 失败**。
4. **`NastartTV`（tvOS 编译）**：
   - `xcodebuild -project tvos/NastartTV/NastartTV.xcodeproj -scheme NastartTV -destination "generic/platform=tvOS" CODE_SIGNING_ALLOWED=NO build`：**`** BUILD SUCCEEDED **`**。
5. **文档完整性**：`python3 scripts/check_documentation.py` 通过（0 缺失链接）。

## 三、四台真机实签构建、保留数据覆盖部署与实屏核对（2026-12-02）

基于 Clean `HEAD 6e2e50f1`（Xcode 27.2 `27B52`，`ENABLE_DEBUG_DYLIB=NO`）完成 iOS 与 tvOS 真机签名构建并全部完成真机保留数据覆盖安装与正常拉起：

1. **包与签名校验**：
   - **iOS (`Nastart.app`)**：`codesign --verify --deep --strict` 通过；`Nastart.app/Nastart` SHA-256 = `a08b47c869bbda8fbab5b05f12b430af373d796dd21113457b1554cf4db7ac5c`；签名描述文件包含全部三台 iOS 设备（有效期至 `2026-12-08`）。
   - **tvOS (`NastartTV.app`)**：`codesign --verify --deep --strict` 通过；`NastartTV.app/NastartTV` SHA-256 = `e51febf5d93adf8b7d06d3d9be49478e2834d12c77ff636ed74fb5c87687cfa7`；签名描述文件包含目标 Apple TV 设备（有效期至 `2026-12-08`）。
2. **四台设备保留数据部署、偏好核对与正常启动结果**（原始设备偏好/截屏/过程证据存于仓库外本机私有证据目录 `~/Library/Application Support/Nastart/DebugEvidence/20261202-ui-overhaul/`）：
   - **iPad (`iPad15,7` / iPadOS `26.6`，USB)**：停止旧 PID `6941` → `devicectl` 保留覆盖成功 → 无参数正常启动 PID `7261`（存活确认）→ HouseArrest 偏好对比 `28/28` Nastart 键全等（仅启动后系统写入 2 个 `SK*LastChecked` 键），实屏截屏已核（`1640×2360`，顶部悬浮 Tab pill + `DS918+` 在线 + `存储与媒体` + `收藏 2` + `媒体 3`（含 `Jellyfin`）+ `全部工具与已发现容器 (38)`）。
   - **iPhone 13 (`iPhone14,5` / iOS `16.3.1`，USB)**：DVT 停止旧 PID `30267` → `ios-deploy --no-wifi --nostart` 保留覆盖完成 → DVT 空环境正常启动 PID `30288`（存活确认）→ 安装后及启动后 HouseArrest `35/35` 非诊断偏好零变化（`allNonDiagnosticPreferencesEqual: true`），实屏截屏已核（暖米白画布、卡片层级及 `媒体 3` 首项 `Jellyfin` 正常渲染）。
   - **iPhone 18 Pro Max (`iPhone19,7` / iOS `27.0`，Wi-Fi CoreDevice)**：先通过 `devicectl` 容器导出核实原 `connect.remembered.host` 为用户域名+端口（未改内网 IP），停止旧 PID `46999` → `devicectl` 保留覆盖成功 → 安装后 `37/37` 非诊断偏好全等 → 正常启动 PID `47199`（存活确认），启动后 `connect.remembered.host` 保持不变（仅系统 `SKSubscriptionStatusUpdatesLastChecked` 更新），实屏截屏已核（`1320×2868`）。
   - **Apple TV 4K (`AppleTV14,1` / tvOS `27.2`，Wi-Fi CoreDevice)**：导出容器偏好后停止旧 PID `5929` → `devicectl` 保留覆盖成功 → `18/18` 偏好全等 → 正常启动 PID `6369`（存活确认），4K 实屏截屏已核（`3840×2160`，Claude 橘色全胶囊顶栏高亮、`Synology DSM` 概览与三指标卡、存储入口及 `Docker 服务 10/18` 正常呈现）。

## 四、待用户目视定版与后续路线 A 接续

- 四台真机均已落地运行新版 UI，当前最直观待用户手动点按定版：① 启动台半高 Sheet / 三主题（清流/流光/栈列）切换观感；② Agent 四步引导 + `show-config` + 6 格 OTP 流程；③ Apple TV 遥控进入 Jellyfin 详情/分类与音频播放界面交互；若不符合预期可通过 `git reset --hard checkpoint/pre-claude-ui-2026-12-02` 一秒回退。
- 路线 A 后续在 UI 方向确认定版后，继续按任务书推进 **T07–T12、T14**。

## 五、Phase 0（Batch U0）：Debug Plus 调试解锁与「流光 / 栈列」三主题全端验真（2026-12-02）

1. **Debug Plus 调试解锁（仅 `#if DEBUG`，Release 零残留）**：
   - [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)：`EntitlementStore` 新增可持久化 `@Published var isDebugPlusOverrideEnabled`（`debug.nastart.plusOverride`），`isDebugPlusActive` 同时响应 `-NastartDebugPlusActive` 与页面内开关；离线测试注入隔离 `UserDefaults` 不触碰 `.standard`。
   - [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)：修复 `PlusView` 直接看 `plusStatus` 忽略 `hasPlus` 的错位（`A-P1-01`），并在「Nastart Plus」「启动台主题」「主题预览详情」顶部嵌入 `PlusDebugSimulationCard`（一键即时开启/关闭 Debug Plus）。
   - [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) & [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)：Apple TV `TVPlusView` 同步加入 `#if DEBUG` 可聚焦「模拟 Plus 会员」切换卡片并与 `NastartPlusOverview` 状态联动。
2. **「栈列 / 流光」三主题对比度修复与预览重绘**：
   - [LaunchpadSharedViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadSharedViews.swift)：修复 `DeviceSummaryPanel` 在 `.commandCenter` 深色模式下指标轨白字白底不可读的问题，改为 `AppTheme.invertedBackground` + `AppTheme.invertedForeground`。
   - [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift) & [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)：统一 `.commandCenter` / `.glassDeck` 卡片 `24pt` 圆角与边线、补齐左侧 `2.5pt` 橘调导轨细节，并全面重绘 `LaunchpadThemePreviewArtwork` 三主题预览卡。
   - [zh-Hans Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) & [en Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) 同步补齐 3 条 Debug 模拟文案。
3. **编译与回归验证**：
   - **iOS 模拟器 (`iPhone 17e`)**：定向 **30/30 通过（0 失败）**——`MiniPlayerTests` 13/13、`CloudSyncRecordSplitTests` 7/7、`ServiceVisibilityIdentityTests` 2/2、`testReadableWidthAdaptsToWidePadViewports` 1/1、`AppearanceStoreInjectionTests` 6/6（含新增 `testDebugPlusOverrideTogglesHasPlusInIsolatedDefaultsOnly`）、`OfflineRootFixtureTests` 1/1。
   - **Release 编译校验（`CODE_SIGNING_ALLOWED=NO`）**：iOS Release 与 tvOS Release 双端 **`** BUILD SUCCEEDED **`**，确认无 `#if DEBUG` 泄漏。
4. **在家三机签名构建、保留覆装与三主题实屏核对**（`~/Library/Application Support/Nastart/DebugEvidence/20261202-u0-debug-plus/`；`iPhone 18` 已由用户随身带出）：
   - **签名产物（Xcode 27.2 Debug，`ENABLE_DEBUG_DYLIB=NO`）**：`Nastart.app` SHA-256 `76d7dd9dc5a85cb78cd2fa6162cd1555b2bc983ef5815d1afc419762ec485d9c`；`NastartTV.app` SHA-256 `8935bfdcf09d5ac5151a4511257a03a206630fb2797723d5a02b7922b9f0ea12`，`codesign --verify --deep --strict` 均通过。
   - **iPad (`iPad15,7` / `26.6`，USB)**：停旧 PID `7261` → 保留覆盖 → 正常拉起 PID `7283` → `28/28` 偏好零改动 → `1640×2360` 实屏截屏确认。
   - **Apple TV 4K (`AppleTV14,1` / `27.2`，Wi-Fi)**：停旧 PID `6369` → 保留覆盖 → 正常拉起 PID `6383` → `18/18` 偏好零改动 → `3840×2160` 实屏截屏确认。
   - **iPhone 13 (`iPhone14,5` / `16.3.1`，USB)**：保留覆盖 → 正常拉起 PID `30334` → `35/35` 偏好零改动；并经 WDA（`8168`）实点验证：开启 `plus.debug.override.toggle` 后状态实时切为 `Plus 已开通` 并解锁「栈列」「流光」，实拍核验 **栈列（浅色/深色、`invertedBackground` 指标轨清晰反色）** 与 **流光（浅色/深色、毛玻璃透层一致）**，验收完毕已自动恢复原偏好（`跟随系统` + `glassDeck` 原配置 + Debug Plus 关）。
5. **下一步（Phase 1）**：继续在在位三机（`iPhone 13 + iPad A16 + Apple TV 4K`）推进 `MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md` Phase 1（吸收用户 UI 微调、补完 `T06`/`Audio Station` 到点定时与双栏实播等遗留闭环）。
