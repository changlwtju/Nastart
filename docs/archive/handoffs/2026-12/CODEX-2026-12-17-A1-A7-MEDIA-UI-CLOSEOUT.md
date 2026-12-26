# 12 月 17 日媒体界面 A1–A7 代码交接

工作区 `/Users/lagransun/workspace/Nastart`，HEAD `840cbbfa` 加当前完整未提交工作树。上一批 iOS `a3d307e0…`、tvOS `e25401c9…` 的真机基线及 A1–A7 原始证据见 [Muse 12 月 17 日回执](MUSE-2026-12-17-MEDIA-HEADERS-THEME-PREVIEW-VERIFICATION.md)。此前的三主题启动台同构、(e) 子页顶距、正式预览页可读性、Jellyfin 片架计数、iPad 横屏 AXL 连接横幅、iPhone 13 交互返回、iPad 侧栏状态保持沿用其真机证据。

## 实现与覆盖

| 项 | 代码侧处理 | 离线路径 |
| --- | --- | --- |
| A3 | 侧栏始终保留各区导航栈，当前区置于最前，SwiftUI 控制点击。UIKit 桥接随实际导航控制器重新绑定，撤掉过期观察与自身按钮，保留隐藏区的辅助功能隔离。应用主题等预览退出后切回启动台。栈列布局切换保留导航源视图身份。 | 应用流光 → 设备 → 事项 → 我的 → 重新点击流光 → Back → 二次跨区后返回画廊 → Back。覆盖默认字号及 iPad 横屏 AXL。 |
| A5 | 许可列表使用可见的原生导航栏及原生返回。侧栏折叠后的 `sidebar.left` 有独立命中区域。 | iPad 横屏默认字号从「我的」进入许可列表，检查原生 Back 与侧栏按钮框无交叠，点击 Back 返回并重新打开。 |
| A4 | 忠实保留许可原文，以空行及有界文本片段拆分为懒加载节点。每节点最多 768 个字符，可局部选取，也可一键复制完整原文。 | GPL 文本逐 UTF-8 字节重组；FFmpegKit 页检查独立 AX 段落、查询耗时、复制按钮、滚至最后链接及回程。 |
| A1 | 移动端 `NetworkActionLabel` 使用不透明次级文字颜色，覆盖带目录统计的本地库、已存来源/共享文件夹及 Audio Station 交付模式文字。媒体库节头与应用使用同一个 40 pt 最小高度。 | 生产媒体概览组件加隔离夹具，浅暗各截取 Audio Station 与目录统计行。单测核对流光各渐变端点与半透明行背景。 |
| A2 | 强调文字使用独立的 `accentText`，直通格式标签用可读绿色。Jellyfin、Emby、Plex 及本地片库共享的 `MediaPosterCard` 使用次级文字颜色。音频分类计数、Navidrome 曲目组头、主题当前状态改用相应文字角色。 | 流光浅暗各过 Audio Station 专辑、Navidrome 首页计数和专辑、Jellyfin 网格年份。 |
| A6 | `JellyfinSearchView` 在 iPad 使用常显搜索栏及可见导航栏。真实回退详情公开信息、操作节头 AX 标识。 | Jellyfin 搜索按 Back，回退片架无真机条目时由离线合成条目进入同一个 `MediaItemDetailView` 验两节头。 |
| A7 | 收藏空态说明使用可读次级色。移除从未实例化的预览插图放大分支及无调用的指标函数，保留画廊与独立预览所用插图。 | Jellyfin 收藏空态浅暗截图、主题画廊应用与返回路径。 |

A3 的两次冻结来自旧签名包上的真机复现。代码侧核对发现主题切换会重建部分导航源，且原桥接可能在布局变化后继续对旧导航控制器写入交互状态。本轮在模拟器验证修复路径；真机冻结原因与终版手感需由同一新包的现场回执闭环。

## 独立现场

iPhone 18 仍以 Muse 03:03–04:41 回执为本批基线，安装已确认，锁屏时 UI 采集未完成。Apple TV 同回执已安装，休眠时尚无实体遥控与回焦证据。AirPlay 三轮近距实声、iPad 真双 App Split View 拖拽和原生 VoiceOver 实听、Plus Batch 2 继续各自排期。播放功能矩阵与音频验收矩阵沿用已有真机状态。

## 本机证据

原始输出、xcresult、截图和计算记录放在 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-17-codex-a1-a7/`。预检记录保留两次原异步夹具清理阻塞，以及改用有界等待后通过的同套 NetworkMedia 测试。生产读写与证书策略未参与此夹具变更。

### 模拟器截图抽样

iPad A16 横屏定点预检采用截图字形的实色像素和同一区域背景主色，按 WCAG 相对亮度计算。截图按系统方向转正，保留原始附件。样本数据源为合成媒体库。

| 页面文字 | 流光浅 | 流光深 |
| --- | ---: | ---: |
| 媒体库节头 | 6.03 | 8.03 |
| 音频直通副标题 | 6.22 | 6.32 |
| 本地索引目录副标题 | 6.22 | 6.37 |
| Audio Station 播放全部 | 8.02 | 6.77 |
| Audio Station FLAC | 6.78 | 6.00 |
| Navidrome 专辑歌手 | 6.22 | 6.37 |
| Navidrome 曲目节头 | 6.00 | 6.86 |
| Jellyfin 年份 | 5.97 | 7.85 |
| Jellyfin 收藏空态说明 | 5.80 | 7.44 |

这些点位的对比度均大于 4.5:1。颜色单测另算整个梯度的端点与卡片叠色。截图附件名 `a1-glass-overview`、`a2-audiostation-album`、`a2-navidrome-album`、`a2-jellyfin-year` 和 `a7-jellyfin-favorites`。导航附件中 `a5-license-list-back` 可见两个分离按钮，`a4-ffmpeg-gpl-start/end` 分别显示许可开端及最后链接，首段 AX 查询耗时 1.11 秒。该计时口径为模拟器 XCTest 查询，真机 WDA 及原生读屏需现场采集。

全量预检还发现 `--debug-airplay-audio-compare` 的隔离启动入口缺少上一批连续画布所需的主题环境。Debug 入口注入临时外观与静态权益状态，使用相同的原有合成样本与播放控制。此修复只涉及启动视图环境。

## 本批文件清单

以下为本次编辑的文件。工作树内其他未提交改动随同源码交付。

| 目录 | 文件 |
| --- | --- |
| `ios/Nastart/Nastart/App/` | `AppTabRootView.swift`、`NastartApp.swift` |
| `ios/Nastart/Nastart/Core/Design/` | `AppTheme.swift` |
| `ios/Nastart/Nastart/Features/Devices/` | `DeviceStatusViews.swift` |
| `ios/Nastart/Nastart/Features/Launchpad/` | `AudioArtworkAppearance.swift`、`AudioStationLibraryView.swift`、`LaunchpadLayoutViews.swift`、`LaunchpadMediaLibraryViews.swift`、`LaunchpadView.swift`、`NavidromeLibraryView.swift` |
| `ios/Nastart/Nastart/Features/Mine/` | `MineView.swift`、`ThirdPartyAcknowledgementsView.swift` |
| `ios/Nastart/Nastart/` | `en.lproj/Localizable.strings`、`zh-Hans.lproj/Localizable.strings` |
| `ios/Nastart/NastartTests/` 与 `NastartUITests/` | `MiniPlayerTests.swift`、`NonPlaybackPolicyTests.swift`、`OfflineMediaUITests.swift` |
| `ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/` | `LibraryViews.swift`、`MediaPosterCard.swift`、`MediaReadableInk.swift`、`SourceContext.swift` |
| `ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/` | `FTPClientIntegrationTests.swift`、`FixtureProcess.swift`、`JellyfinCreditsSourceTests.swift`、`MediaReadableInkTests.swift`、`TransportIntegrationTests.swift`、`WebDAVMediaHTTPTests.swift` |
| 进度与交接 | `PROGRESS.md`、`docs/handoffs/CURRENT-PLAYBACK-HANDOFF.md`、`docs/project/DEVELOPMENT_STATUS.md`、`docs/testing/UI-CONSISTENCY-MATRIX.md`、本文件 |

## 终版实跑

最后一次源码修改后，以 Xcode 27.2 验证。iPhone 13 和两台 iPad A16 均用 iOS 26.5 模拟运行时，Apple TV 4K 第三代用 tvOS 27.2。

| 验证 | 实测结果 | 原始输出 |
| --- | --- | --- |
| `swift test --package-path ios/Nastart/Packages/NetworkMedia` | 471 项，465 通过、6 跳过、0 失败。Swift Testing 的 `PlaybackChapterAndEpisodePolicyTests` 4/4。 | `network-acceptance.log` |
| iPhone 13 `NastartTests` 与定向 `OfflineMediaUITests` | 970 项单测，967 通过、3 跳过、0 失败。定向 UI 16/16。 | `iphone-standalone.log`、`iphone-standalone.xcresult` |
| iPad A16 `OfflineMediaUITests` 全集 | 同型号、同系统分两组运行 80 个不同用例。70 通过、1 跳过、9 失败。A1–A7 定点用例、侧栏状态保持及横屏连接回归均通过。 | `ipad-acceptance-1/2.log`、对应两个 `.xcresult` |
| Apple TV 4K | `NastartTVTests` 144/144、核心 `TVLaunchTests` 3/3。 | `tv-delivery.log`、`tv-delivery.xcresult` |
| iOS 与 tvOS 通用无签名 Release | `ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO`，两端均 `BUILD SUCCEEDED`。 | `ios-release-serial.log`、`tv-release-delivery.log` |
| 文档、差异和本地化 | `python3 scripts/check_documentation.py`、`git diff --check` 及两份 `.strings` 的 `plutil -lint` 全过。 | `documentation-qa.log` |

终版 FFmpegKit 可见 AX 节点查询耗时 iPad 1.40 秒、iPhone 13 1.60 秒，均核对到正文最后链接并返回。iPhone 13 截图中媒体库节头浅/深 6.00/7.94、目录统计 6.16/6.22、直通副标题 6.16/6.32、播放全部 7.94/6.69、FLAC 6.74/6.74。iPad 终版截图复测保留上表各项数值。Navidrome 首页分类计数浅/深 6.22/6.36，AXL 画廊浅色「正在使用」7.82。媒体概览独立夹具仍显示系统顶栏底色，存储媒体截图结论覆盖组头、卡片与文字。连续画布实屏抽查覆盖 Jellyfin、Audio Station、Navidrome。

### iPad 全集的 9 个失败用例

- `testAudioStationTabletOrientationAndSidebar` 查找旧 `ToggleSidebar` 标识。当前 `ipad.sidebar.collapse` / `ipad.sidebar.toggle` 路径由 `testIPadSidebarMigrationAndStatePreservation` 验证通过。
- `testAudioStationLargeTypeKeepsLibraryOrderAndClearEntry` 用整个窗口宽度作基准，搜索框随打开的侧栏测得 860 pt，断言要求 1132 pt。
- `testStackedAlbumKeepsCoverActionsAndReturnsToCatalog`、`testStackedAudioPlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow`、`testStackedNavidromePlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow` 预期 iPad 一律分栏。测试窗口打开侧栏时实际正文宽度低于 900 pt，布局显示单栏。
- `testStackedContainerDetailSurvivesIPadWidthChanges`、`testStackedSeriesPathCollapsesOnNarrowPortraitWindow` 的竖屏步骤仍报 1180×820，未达到窄窗断言。容器用例隔离重跑，仍在同一处失败。
- `testAudioQueueEditKeepsDurationColumnAndCurrentTrack` 的指定像素条带未取到时长字形，`testAudioStationDiscoveryUsesNativeScrollAndShortDragDoesNotOpen` 的纵向位移未超过门槛。两项隔离重跑仍失败。
- `testVideoMoreSettingsAt820PointsAndLargestSystemText` 因测试窗口宽度未达到其 820 pt 前提而跳过。以上保留在日志和结果包，本轮 A1–A7 的通过范围按定点用例记录。

预检期间宿主磁盘空间不足。释放了本项目可再生成的 Xcode 索引缓存，并保留已取消预检的 stdout、摘要及已导出的故障截图。终版完整结果包与日志均保留。未生成本轮签名包，真机仍使用 Muse 回执中的安装基线。
