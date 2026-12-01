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

## 三、待真机实屏确认与后续路线 A 接续

- 当前本地模拟器无截屏/人眼美感核验与 tvOS 实体遥控跑测；待打包覆盖真机后重点目视检视：① 启动台收敛度与半高 Sheet 体验；② `#F9F9F7` / `#121214` 深浅色与黑白反色胶囊实机观感；③ Agent 四步引导 + `show-config` + 6 格 OTP 流程；④ Apple TV Jellyfin 首页顶栏胶囊对齐、220pt 大卡与加粗进度条。
- 路线 A 后续在 UI 方向确认无误后，继续按任务书推进 **T07–T12、T14**。
