# 12 月 17 日 iPad 离线全集与音频队列时长修正

工作区 `/Users/lagransun/workspace/Nastart`，HEAD `840cbbfa` 加当前完整未提交工作树。

## 真机基线

Muse 已将签名包 `9f9f526b…` 保数据安装至 iPad A16 和 iPhone 13。A1–A7 的可执行路径全部通过，A1/A2 62 处文字对比度全部达标。iPad 默认字号与 AXL 画廊跨区都能再次点击、滚动和返回，Back 与侧栏热区分离，GPL 首段查询 0.66 秒、全文复制及文末回程通过。A6 回退片架为空，iPhone 13 的 Navidrome 登录条件与原生 VoiceOver 实听仍待现场。 [Muse 真机回执](MUSE-2026-12-17-A1-A7-REVERIFICATION.md)

## 离线红项处理

- 音频离线启动栈接入正式侧栏的导航桥接。测试使用当前的展开和收起按钮，并以实际正文宽度判断大字号搜索占行和栈列分栏。Audio Station 歌手详情先明确制造宽窗，再展开侧栏核单栏，收起侧栏核恢复分栏。Navidrome 与 Audio Station 分别核对原入口回程。
- 容器详情在同一导航栈以 Debug 控件切全宽和 820 pt。检查原条目、被选中状态和滚动锚点，第一次向右并排展示、缩窄、恢复、关闭后的锚点保持在同一位置。剧集独立夹具直接约束正文宽度，进入第二季再回原海报。真实系统旋转和 Split View 保留现场验收。
- 发现页位于列表尾部。拖拽测试从可见封面向列表顶部方向拖动，先确认该方向有位移空间，再验证正文实际滚动，保留横向短拖与快甩不误开条目的断言。

## 队列时长是真实渲染问题

iPad 横屏右栏队列在失败截图中整列时长缺失，AX 仍返回当前条目 `01:30`。`List` 行由独立宿主承载，行坐标与外层可见列表宽度参与了不同基准的减法。iOS 队列现在用同一窗口坐标计算两侧边缘，在编辑前后保持时长列位置。定点测试直接检查渲染像素，编辑与结束编辑的右沿误差均在 1 pt 内，同时验证当前曲目和进度保持。

此次改动文件为 `NowPlayingListView.swift`、`AppTheme.swift` 的 Debug 夹具、NetworkMedia 的 `OfflineMediaScene.swift` Debug 夹具，以及 `OfflineMediaUITests.swift`。时长列是唯一发布版布局改动，播放控制与状态的验收沿用已有记录。

证据目录为 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-17-codex-ipad-suite/`。队列的旧版缺字、新版编辑中与新版常态的合图为 `queue-duration-comparison.png`。前两轮 9 项定点日志为 `ipad-1.log` 与 `ipad-2.log`，修正时长后的定点日志为 `queue-3.log`。

## iPad A16 全集和重试

同一份 arm64 测试构建，在两个 iOS 26.5 的 iPad A16 模拟器上各跑 40 项。两份 Xcode 测试日志覆盖 80 个互不重复的用例，首轮为 75 通过、1 跳过、4 失败。此前的全部 9 项均在这 80 项中通过，逐项结果保存在 `original-nine-final-coverage.json`。

| 首轮失败 | 独立复跑 |
| --- | --- |
| `testUnifiedTypographyAndCardAlignmentAudit` 的 AXL 概览卡 AX 高度报告 33 pt | 原断言通过 |
| `testVideoAccessoryPanelsKeepLargeTextControlsReachable` 查询活跃 App 时返回 AX -25218 | 全路径通过 |
| `testVideoMoreSettingsAt820PointsAndAccessibilitySize10` 查询活跃 App 时返回 AX -25218 | 恢复查询后，实际窗口宽为 1180 pt，按既有 820 pt 前提跳过 |
| `testWideSeriesThemeComparisonUsesTheSameLibraryAndPoster` 尚未找到命令台剧集右栏 | 三主题与原断言通过 |

两项原生宽度用例在独立复跑中均读到 1180×820 pt 窗口，保留 820 pt 的前提和测试本身。累计覆盖为 78 通过、2 个窗口条件跳过，无持续失败。真实双 App Split View 仍待现场。

磁盘空间不足导致第一组的附加系统诊断归档失败（`xcodebuild` 退出 73）。39 通过、1 跳过的测试日志和 `xcresulttool` 结果摘要均可读，已校验并压缩保留前台 App 与 Runner 的标准日志。第二组退出 65，XCTest 逐项输出与首轮 4 项失败均在原日志中，`xcresulttool` 的摘要未识别到计数。两组另附从逐项日志提取的完整测试列表 `ipad-full-1.log-summary.json`、`ipad-full-2.log-summary.json`，独立复跑结果见 `ipad-four-repeat.xcresult`、`ipad-820-repeat.xcresult`。为给最后一轮证据留出空间，清除了两轮前置试跑的临时结果包，保留它们的日志和已提取截图。 同时释放了已关停的 iPad 离线模拟器在本轮覆盖测试 App 时留下的旧 App 死缓存。

## 最后一次源码修改后的单测和移动端定向回归

| 验证 | 结果 | 原始证据 |
| --- | --- | --- |
| NetworkMedia XCTest | 471 项，465 通过、6 项受 SMB 测试端点条件跳过、0 失败 | `network.log` |
| PlaybackChapterAndEpisodePolicyTests | 4/4 通过 | `network.log` |
| iPhone 13 NastartTests | 970 项，967 通过、3 跳过、0 失败 | `iphone-targeted.log` |
| iPhone 13 OfflineMediaUITests 定向 | 上轮验收 16/16。本轮合跑 23 项，首轮 22 通过、发现页 1 项像素断言失败，原源码独立连跑两次均通过 | `iphone-targeted.log`、`iphone-discovery-repeat.log` |
| Apple TV 4K | 144 项单测与 3 项 TVLaunchTests 通过 | `tv-tests.log`、`tv-tests.xcresult` |
| iOS 通用无签名 Release | arm64、`ONLY_ACTIVE_ARCH=YES`、`CODE_SIGNING_ALLOWED=NO`，编译通过 | `ios-release.log`、`ios-release-binary.txt` |
| tvOS 通用无签名 Release | arm64、`ONLY_ACTIVE_ARCH=YES`、`CODE_SIGNING_ALLOWED=NO`，编译通过 | `tv-release.log`、`tv-release-binary.txt` |

iPhone 13 发现页首轮在短视口内取样。红封面可见部分 RGB 为 214／41／59，固定采样点在裁切线以下，RGB 为 255／255／255。保留首轮截图及像素记录 `iphone-discovery-pixel-summary.txt`。FFmpegKit 可见 AX 首段查询为 iPad 1.45 秒、iPhone 13 1.39 秒，两端均滑到末段并返回。 源码清单、可执行文件指纹、终版测试原始输出和文档检查统一列在本机证据索引 `verification-summary.md`。

## 下一次设备窗口

由 Muse 在获准窗口使用上述完整工作树打包。逐台确认设备、现装身份、构建输入和签名包主程序 SHA-256，按需保数据覆盖安装并普通启动。保持账号、偏好、实际 DSM 端点及配对配置。iPad A16 横屏打开多曲目音频队列，核对右栏进入编辑和完成编辑前后均显示时长，时长列稳定，当前曲目及暂停进度保持。竖屏与 iPhone 13 各抽查一次。异常回传设备系统、窗口大小、字号、包哈希、进入与退出编辑截图及相应 AX 节点。

A1–A7 验收沿用 Muse 已记录的签名包和路径。A6 回退片架条目出现后再补 `media.item.info` 和 `media.item.actions`，原生 VoiceOver 实听、iPhone 13 Navidrome 登录条件及 iPhone 18 字形裁定与 USB 补采等对应设备窗口。
