# 2026-12-14 iPad 820 pt 竖屏大字号（字号 10 / 最大字号）播放器「更多播放控制」与顶部图标排障收口

## 背景与真机问题

依据 [MUSE-2026-12-14-STACKED-CLOSEOUT-DEVICE.md](MUSE-2026-12-14-STACKED-CLOSEOUT-DEVICE.md)：`iPad A16`（`iPadOS 27.2.1`，Debug 主程序 `f3429003…`）在 **820 pt 竖屏、免费「栈列」、系统辅助字号 10** 暂停播放 Jellyfin《指环王1：护戒使者》并展开「更多播放控制」滑到底部时，实屏可见：
1. 睡眠定时选项文字在 820 pt 宽与大字号下发生截断；
2. 顶部投屏（AirPlay）、静音、锁屏、更多图标在辅助字号下相互挤叠、符号越界。

本轮不改动 Plus 主题门控、播控引擎语义、NAS/认证/端点策略及 App Store Connect 商品。

## 代码改动与根因

1. [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)
   - **`VideoSleepTimerPanelSection`**：新增 `@Environment(\.dynamicTypeSize)`；当 `dynamicTypeSize.isAccessibilitySize` 为真（覆盖辅助字号 8–12，含字号 10 `accessibility3` 与最大 `accessibility5`）时，直接切到全宽纵向列布局 `VStack(spacing: 6)`（不再依赖横向 `ViewThatFits` 竞态挤压），并在非辅助字号保留单行胶囊 `ViewThatFits(in: .horizontal)` 分支与 `heading` / `status` 垂直展开，确保「关闭」「播完当前后停止」「15 分钟」「30 分钟」「60 分钟」均完整可读。
   - **顶部控制栏 `topControls` 与 `playerChromeButton` / `PlaybackAirPlayRouteButton`**：为右侧按钮组（含 `VideoSleepTimerBadge`、AirPlay、静音、锁屏、更多）加 `HStack(spacing: 12).fixedSize(horizontal: true, vertical: false)`，为片名 `Text(title)` 赋 `.frame(maxWidth: .infinity, alignment: .leading).layoutPriority(-1)`，并为 `VideoSleepTimerBadge` 约束 `.lineLimit(1).fixedSize(horizontal: true, vertical: false).dynamicTypeSize(...DynamicTypeSize.accessibility1)`；为 `playerChromeButton` 与 `PlaybackAirPlayRouteButton` 固定 `44×44` `.fixedSize()`，避免徽章和片名在辅助字号下挤叠右上图标。
   - **底栏实用与播控图标及「屏幕方向」胶囊**：将底栏左/右与主控 SF Symbol 从随字号放大的 `.title3` / `.title2` 收口为固定图标字号（`20 pt` / 强调 `26 pt`）以匹配 `44×44` 热区，消除底栏左下图标重叠；将 `PlayerOrientationMode` 行改为支持垂直展开与多行居中（移除 `.lineLimit(1)`），保留 `playback.accessory.close` 始终可达与原入口/选中状态。
2. [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)
   - `OfflineVideoAccessoryScene`：`offline.video.movie.canvas` `accessibilityValue` 区分 `"accessibility5"`、`"accessibility3"` 与 `"other"`，便于 820 pt 字号 10 UI 回归校验环境与窗口尺寸。
3. [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)
   - 抽取共享 `verifyVideoMoreSettingsAt820Points(categoryName:expectedValue:screenshotPrefix:)`，保留 `testVideoMoreSettingsAt820PointsAndLargestSystemText`（`accessibility5`）并新增 `testVideoMoreSettingsAt820PointsAndAccessibilitySize10`（`UICTContentSizeCategoryAccessibilityXL`，字号 10 / `accessibility3`）。
   - 覆盖校验：820 pt 竖屏初始与激活定时徽章两种状态下顶栏按钮间距 `>= 8 pt` 且间隙零高光溢出；底栏左下四键水平间距 `>= 4 pt`；五项睡眠定时按钮宽度 `> 200 pt` 且中文文案完整；选中后状态留存及滚动至底部 `playback.settings.chapters`（「章节」）后 `playback.accessory.close` 仍可点击关闭。

## 验证结果（最终编辑后）

使用 `-workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart` 执行：
- **`iPad A16` 模拟器**（`E34E8DD8-0C53-4D24-BB2A-E896E7366544`）`NastartUITests`：**4/4 通过，0 失败**（`testStackedSeriesPathCollapsesOnNarrowPortraitWindow`、`testVideoAccessoryPanelsKeepLargeTextControlsReachable`、`testVideoMoreSettingsAt820PointsAndAccessibilitySize10`、`testVideoMoreSettingsAt820PointsAndLargestSystemText`）。已从结果包导出 `820pt size10` 与 `largest text` 截图并人工目视复核：顶部投屏/静音/锁屏/更多与睡眠徽章分隔清晰、底栏图标无碰撞、定时五项独占整行无截断、关闭键可达。
- **`iPhone 13` 模拟器**（`FB419079-E9C7-40A0-97D9-7F884CED5777`）：
  - `NastartUITests`：**2/2 通过，0 失败**（`testFreeUserCanUseStackedThemeWhileGlassDeckAndSyncStayGated`、`testVideoAccessoryPanelsKeepLargeTextControlsReachable`）。
  - `NastartTests` 定向 3 套件（`NonPlaybackPolicyTests`、`TaskNotificationTests`、`VideoPlayerGestureAndPictureTests`）：**220 项运行，1 项跳过**（`NonPlaybackPolicyTests.testDeviceEnvironmentPublicEndpoints`），**0 失败**。
- **通用无签名构建**（`generic/platform=iOS`, `ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`）：`Debug` 与 `Release` 均 **`BUILD SUCCEEDED`**。

## 真机收口结论（2026-12-14）

已先后完成以下两项真机收口（均基于 `iPad A16` / `iPadOS 27.2.1`，主程序 SHA-256 `150ac86392a837f58cc6fcd4f49aea8fef0585632b06221a94205da35529624b`，ZIP `961f1c578876b6e69d8da5f3921a8f4104ee6eb51dabf5c978cef09521c60c83`，无需改码或重测）：
1. [MUSE-2026-12-14-IPAD-820PT-SIZE10-PLAYER-SETTINGS-DEVICE.md](MUSE-2026-12-14-IPAD-820PT-SIZE10-PLAYER-SETTINGS-DEVICE.md)：820 pt 竖屏、辅助字号 10、免费「栈列」Jellyfin《指环王1：护戒使者》实片下，定时五项整行完整（约 `388×57 pt`）、激活徽章前后顶栏四键（`44×44 pt`、间距 `12 pt`）与底栏图标无挤叠、末行与关闭可达、关闭重开保留选中。
2. [MUSE-2026-12-14-IPAD-SIZE10-EPISODE-MARKERS-DEVICE.md](MUSE-2026-12-14-IPAD-SIZE10-EPISODE-MARKERS-DEVICE.md)：同包、820 pt 竖屏、辅助字号 10、免费「栈列」Jellyfin《国王大道》S01E02 下，片尾/片头编辑面板末行（「使用当前时间」「保存」「删除片尾标记」「删除标记」）完整可见可点、保存值回读（01:01 / 00:00–01:01）通过，测试标记已清除并核对存储原样，系统字号 3、横屏及 Debug Plus 已恢复。
- 保留独立现场待验：Apple TV 实体 Siri Remote 与已授权媒体库详情两级 `Back` 留作独立验收，不计入本轮通过。
