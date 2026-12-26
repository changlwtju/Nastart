# 统一进入、返回、关闭与切换

从完整工作树 `840cbbfa85097fcba68008309717a32892939b79` 的分组与间距检查点接续。审阅私有 `navigation-pending.py` 与实际页面后，应用经过调整的入口迁移。 [分组与间距检查点](CODEX-2026-12-18-SETTINGS-SPACING.md)

## 路由矩阵

| 场景 | 进入与返回 |
| --- | --- |
| iPhone 四个主 Tab | 点击标签切区，保留各区既有子页和正常内容滚动。iOS 17 及以上再次点当前 Tab 的原有回根行为保留。iOS 16 沿用原防护，避免重建后导航链接失效。 |
| iPad 宽侧栏、窄窗浮层 | 侧栏点击切区，保留各区的堆栈、滚动锚点。窄窗浮层的关闭按钮、遮罩和辅助功能 escape 共用同一个关闭动作。子页 Back 与侧栏开关各自可用。 |
| 普通 push、帮助、许可/GPL、Jellyfin 搜索 | 使用原生左上 Back，沿用系统边缘返回和辅助功能支持。Jellyfin 库内搜索继续按 push 工作。启动台全局服务搜索是单独弹层，根页显示「取消」，结果详情用 Back 返回搜索。 |
| 主题设置、画廊、预览 | 手机和普通样式沿用原生 push。栈列 iPad 右侧面板逐级返回，Back 与 escape 共用逐级动作。确认应用主题使用原业务动作，返回未应用预览保留原主题与画廊位置。 |
| 启动台媒体库 | 服务详情打开全屏容器，根页显示「关闭」，内部 push 使用原生 Back，关闭后回到原服务详情。 |
| WKWebView 与流地址表单 | 「关闭」作用于整页网页容器。网页自己的前进与后退仍在 WebKit 控件中。网页内打开串流表单显示「取消」，未编辑的表单可用系统拖下，已编辑地址阻止拖动误关闭，显式取消可退出。SFSafariViewController 延续系统按钮。 |
| 播放队列 | 队列面板左侧关闭，轻量 X 按钮读作「关闭」。编辑态的「完成」仅结束编辑。清空操作与编辑分开，原删除、拖动、播放控制及当前曲目语义继续使用原逻辑。 |
| 系统播放器及分享 | 保留系统播放器和系统分享返回/结束方式。 |
| Apple TV | 原生遥控方向键切焦点，Select 进入，Menu/Back 逐级退回。侧栏式内容和双列按既有焦点恢复逻辑，弹层关闭返回原焦点。本批沿用 tvOS 导航实现。 |

公共关闭工具栏使用本地化文字、取消快捷键和 SwiftUI escape。队列与主题使用现有媒体导航按钮和轻量图标，补齐缺少的中英文「关闭」和「返回」。系统拖动只在网页串流表单已有不同于初值的地址时禁用。

源码集中在 `AppTabRootView.swift`、`AppTheme.swift`、`LaunchpadServiceDetailViews.swift`、`LaunchpadDirectMediaSetupView.swift`、`MineView.swift`、`NowPlayingListView.swift` 和中英本地化。用例在 `OfflineMediaUITests.swift`。导航补丁以开工时的完整工作树为基线，SHA-256 为 `40ecfee5312d5b1ba5bde269197e7e696e77086d18c658729f973bc9eb69adee`。

## 验证与交接

Xcode 27.2 的 iOS 与 tvOS 模拟器 Debug 构建通过。首轮 iOS 编译指出草案中的 SwiftUI escape 参数标签多余，改为尾随闭包后复跑。

- iPhone 13 / iOS 26.5，基础批 8/8，网页独立用例 1/1。覆盖主 Tab、服务搜索详情 Back 和根页取消、媒体库关闭返回原服务、帮助两级 Back、主题逐级退出、GPL 到文末并返回、分组确认取消，以及队列时长、移除和关闭。网页用例使用回环地址，编辑串流 URL 后以取消回到浏览器，再关闭浏览器回原服务详情。
- iPad A16 / iPadOS 27.0，8/8。覆盖侧栏折叠、窄幅浮层和跨区状态保留，流光主题切换与回原画廊，栈列主题逐级返回，横屏许可与 GPL，媒体库关闭、分组断开确认取消和横竖屏队列编辑。
- Apple TV 4K / tvOS 27.2，6/6。覆盖顶层隐藏与两级恢复、原生弹层关闭与 Menu 回焦、栈列设备文件行焦点返回、设置跨列返回、全屏退回选中文件以及播放器进度条聚焦时的 Menu 返回。

原始构建日志、XCResult 和本批补丁在 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-18-navigation/`。模拟器均为本批新建，场景使用合成数据。真机需复验触屏边缘手势、iPad 窄窗与旋转、VoiceOver escape、网页实际历史、串流草稿拖动保护及 Apple TV 实体遥控焦点。
