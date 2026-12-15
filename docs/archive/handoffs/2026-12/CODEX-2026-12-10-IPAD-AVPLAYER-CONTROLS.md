# 2026-12-10 iPad 固定档切换后的控制栏修复

## 现场与定位

Muse 使用 iPad A16、iPadOS 26.6、Debug `7ab2f7cf…` 播放 Jellyfin《国王大道》。1.25×＋锁横屏一轮为 `89E41C11 → 0DEB847B`，仅改清晰度一轮为 `7AC2E46B → 9FAD0F43`。均提交 Auto（KSPlayer）→ 12 Mbps（AVPlayer/localHLS），实际出画且播放时钟推进。两轮的脱敏截图中控制栏均未出现。[Muse 回执](./MUSE-2026-12-10-TV-DSM-PX12-DEVICE-FOLLOWUP.md)

| 层面 | 已核证据 |
| --- | --- |
| 触控命中 | 旧包 KSPlayer 画面层已关闭 hit testing，AVPlayerLayer 的 UIKit 视图和 SwiftUI 包装均未设相同边界。第二轮脚本从 AX 读取区域后，向中心发坐标触控。第一轮另调用了 AX 元素 click。旧日志未记录手势回调，元素 click 的响应也不足以确认应用的原生默认 AX 动作实际执行。 |
| 控件状态 | 切换后超过原 4.5 秒自动隐藏窗口，控制栏隐藏符合正常初始状态。现场没有显隐转换的回调日志，无法用 AX 元素存在推断控制栏已被唤醒。 |
| AX 暴露 | 现场可检索到旧版「显示或隐藏播放控制」，实际图片和 AX 中均未见选集。两个引擎分支都调用同一个控制栏，选集仍由当前请求的 `episodeNavigationLoader` 决定。两轮均未进入选集，先复验控件唤显。 |

## 源码变更

- 移动端 AVPlayer 原生视图关闭 UIKit 交互及 AX 子树，并在 SwiftUI 层排除手势命中和 AX。保留现有 AVPlayerLayer 视频输出及 PiP 控制。[GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)
- 控制栏交互层使用显式命中形状。单击和可访问按钮共用显隐操作，控制锁期间按钮退出 AX 树。按钮标识为 `playback.controls.toggle`，值报告当前可见状态。Debug `diagnostics.playback.next.controls_toggle` 记录 trace、引擎、`input=touch/accessibility`、前后可见状态与是否关闭面板。4.5 秒自动隐藏时长及双击、拖动、面板关闭语义沿用原规则。[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)
- 新增 UIKit 命中回归。测试把 AVPlayer 原生画面层放在按钮前，检查其仍以 AVPlayerLayer 渲染，屏幕中央命中交给控制层且视频不暴露 AX 子树。[PlaybackNextCoreTests.swift](../../../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift)

## 本地验证

- Xcode 27.2（27B52），HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加当前完整工作树。新建空白 iPad A16（iOS 26.5，23F77）运行 `PlaybackNextCoreTests`，XCTest 结果为 516 通过、0 失败、0 跳过，含 UIKit 命中回归及快速换集协调测试。全屏生命周期用例记录了一条 KSPlayer 在 SwiftUI 更新期间发布状态的运行时警告。
- 同一模拟器用仅本机回环的 MKV 和 HLS，通过现有 Debug Playback Lab 走实际换流。首轮在候选预热时已经点到旧 KSPlayer，仅作为触控基线。第二轮以新标题及 `replacement_committed` 核换流，`AFD42A91 → F352029D` 落到 AVPlayer/localHLS，`video_layer_ready` 后时钟从 13.985 s 推进至 25.501 s。两次在控制栏自动隐藏后发中央坐标触控，均有 `input=touch`、`wasVisible=false`、`visible=true`，AX 按钮值与时间轴同步出现。截图同帧见视频和控制层，应用截图边缘裁切不用于判断全屏方向和布局。该测试覆盖控制层与引擎交接，真实固定 12 Mbps、原生 AX 激活和选集由 Muse 验证。
- `generic/platform=iOS` 的 Release 完整构建通过，关闭签名用于离线验证。主程序 SHA-256 `1e740ab23a568739532277a8dda5a624680776f04954c0a8cb68342286add024`，产物时间 11:23:42（UTC+8）。本批真机安装与现场验收由 Muse 接续。
- 原始 XCTest、换流日志和截图仅留本机私有证据目录 `~/Library/Logs/nastart-px12-20261210.YoXWQX`。

## 转交 Muse

1. 在 `/Users/lagransun/workspace/Nastart` 当前完整工作树构建并核签 iPad Debug，保数据覆装。记录 HEAD、完整输入、包及二进制 SHA-256、安装身份和普通启动。保持证书策略、CarPlay 禁用、TV Release CloudKit 门槛及 iPhone 18 原端点和既有配对。
2. iPad 先跑仅切 12 Mbps，再跑 1.25×＋锁横屏＋切 12 Mbps。各次确认 `replacement_committed`，待控制栏正常自动隐藏后，分别做人工单击和独立 AX 原生激活。记录前后的按钮值、`controls_toggle` 日志、控制栏实屏和 `playback.episodeMenu` 是否暴露。VoiceOver 激活与 WDA 坐标触控分开记。若动作有日志但无控制栏，保留截图及前后 AX 树。若没有回调日志，保存点击位置、视口几何与焦点。保持控制锁和设置面板关闭行为，复验自动隐藏后仍可重开。
3. 控制栏可用后再验非默认倍速／方向／清晰度保持、同季断点、跨季及快速连点仅提交最后目标。回传每次操作与对应 trace、目标集、落地时钟和实屏。
4. Apple TV 继续使用已部署 Debug `47b00ab1…`，普通启动回执为 `F01-19B7`。亮屏后独立记录「刷新」F、「重试资源/存储」R、「重试服务发现」D，并展开「加载耗时」，采集旧值归属、脱敏错误码及 `system_info`／`directory_shares` 的连接、首字节与总耗时。重试入口按实际失败条件出现，缺少入口或分段数据时保留现场状态。随后另开实体 Siri Remote 与 HDMI 窗口核 Jellyfin／Emby／Plex／SMB 四来源队列。[DSM 采集清单](./CODEX-2026-12-10-PX03-RECEIPT-AND-TV-FOLLOWUP.md)
5. iPhone 13 已通过双脉冲和回 Auto 后 26 次 AX 取样。剩余字幕用已知有台词的 PGS 帧做 Off／恢复，并复验真实外置 SRT。PX-15 继续使用真实 Jellyfin／Emby／Plex／SMB 章节及配对首帧。失败回传设备、包、时间、步骤及脱敏证据，收尾恢复无参数普通启动。
