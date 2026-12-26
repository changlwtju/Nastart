# iPhone、iPad 与 Apple TV 字号和功能卡片统一

## 源码与视觉依据

2026-12-18 在 `840cbbfa85097fcba68008309717a32892939b79` 及当前完整未提交工作树上实施。参考 iPadOS 的原生 Dynamic Type 与 Nastart 现有布局；当轮无可核验的 Claude 设置页截图或可用 iPad 独占窗口，Claude 的字号、行高与圆角未测量。

| iOS 角色 | 原通用字值（pt） | 紧凑宽度（pt） | iPad 常规宽度（pt） |
| --- | ---: | ---: | ---: |
| 自定义导航标题 | 17 | 17 | 19 |
| 分区标题 | 16 | 16 | 17 |
| 行标题 | 16 | 17 | 18 |
| 正文 | 各页面设置 | 17 | 18 |
| 次级文字／状态 | 14 | 15 | 16 |
| 元数据 | 各页面设置 | 13 | 14 |

- `MediaTypography.swift` 增加语义字号和系统缩放曲线，iPad 常规宽度适当放大。应用及 NetworkMedia 通过同一角色定义取字号。
- `AppTheme.swift` 将徽标、状态、动作胶囊的最低视觉高度设为 24、30、44 pt。紧凑动作保有 36 pt 的视觉下限和 44 pt 的触控区，动作和状态随大字号扩展高度。功能卡继续使用 16 pt 圆角、16/12 pt 内边距和 56/68 pt 行高下限。
- `MineView.swift` 的 Plus 状态胶囊从固定 26 pt 改为 30 pt 下限，设置行空间不足时改为上下排布。
- `LaunchpadSharedViews.swift` 的 NAS 资源详情入口从最低 24 pt 提升至 44 pt。`LaunchpadLayoutViews.swift` 的服务组动作使用公共胶囊。`LaunchpadServiceDetailViews.swift` 的端点辅助文字和搜索结果、`MetricPill.swift` 的指标标签与数值使用共享字号。
- NetworkMedia 的 `LibraryViews.swift`、`MediaPosterCard.swift`、`MediaDetailPresentation.swift` 将来源、动作、海报标题和年份、详情事实与分类标签接入相同角色。原生导航栏、播放器及队列、字幕、URL 等宽文字保持各自的布局。
- `NonPlaybackPolicyTests.swift` 检查新增胶囊在浅暗主题下的对比度；`OfflineMediaUITests.swift` 在默认字号与 AXL 记录设置行可触达及高度。

## Apple TV

- iPhone 和 iPad 的语义层级对应电视端导航 38、分区 30、行标题 26、辅助文字 22 和短徽标 18 pt。电视的功能卡和栈列分组使用 16 pt 圆角和 24 pt 卡片内边距，栈列行使用 12 pt 圆角、22 pt 水平内边距与 76 pt 高度下限。
- `TVViews.swift` 集中 72 pt 顶层导航、56 pt 顶栏动作、38 pt 状态和 32 pt 短徽标的视觉下限。功能卡、栈列设置及顶栏动作共用 3 pt 高亮边框。功能卡与栈列焦点使用浅暗各自的背景，正常状态保留原主题表面。保留每个标签的堆栈、默认焦点及退回逻辑。
- `TVNASViews.swift` 将电视的「我的」、外观选项与主题卡、启动台 NAS 连接状态、自动嗅探徽标和服务运行状态接入公共样式。原生弹窗、播放器覆盖层、影院按钮和海报浏览保留专用样式及焦点顺序。
- 电视新状态胶囊及功能卡焦点副标题的前景／背景组合，浅暗最低计算对比度为 6.20:1。

## 自动化证据

原始日志、结果包、同条件前后截图和验签记录 均在工作树外 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-18-typography/`。使用离线合成数据，测试结果归属模拟器。

- iPad 标准字号横竖屏设置的「外观」和「Plus」行均为 60.0 pt。AXL 时分别为 71.5 和 75.5 pt，均可触达。iPhone 13 窄屏标准字号两行均为 60 pt，AXL 时分别为 68.33 和 123 pt，均可触达。
- 三主题布局及横屏滚动复核通过，服务详情、设备、我的等顶距为 16.0 pt，行高继续符合 56/68 pt 下限。标准字号与 AXL 启动台截图可在 `comparison/` 成对对照，左侧是修改前。
- 三种胶囊前景/背景组合的最低计算对比度为 6.56:1。测试亦覆盖普通小字和玻璃浅暗背景，阈值 4.5:1。
- iPhone 13 的默认字号与 AXL 设置、队列编辑、流光媒体概览、Jellyfin 搜索 Back 和详情均通过。最终源码的队列单测 22 项及首节头几何守卫共 23 项通过。
- iPad A16 最终源码布局用例 3/3，媒体及队列用例 5/5。横竖队列均通过三态时长列 Δ≤1 pt、控件分离与暂停队列检查。其余用例覆盖 AXL 跨区返回主题画廊、流光 Audio Station 和 Navidrome、第三方许可 Back 和 GPL 段落。FFmpegKit 首段 XCTest 查询 1.40 秒。
- Apple TV 4K tvOS 27.2 模拟器 7/7。通过顶层标签在两次 Back 后复位、外观设置往返、栈列设置跨列后的焦点回落、启动台来源焦点、视频服务返回原卡片、Audio Station 横向焦点和离线重试。栈列主题设置前后对照见 `comparison/pair-tv-settings.png`。

## 签名包

保留现有配置和描述文件，独立 DerivedData 进行通用 iOS Debug 构建，2026-12-18 07:58:26 至 08:06:32 CST。深度严格验签通过，`com.changliwen.nastart` 包与上一份已知签名包使用相同描述文件。构建前后工作树内容清单 SHA-256 相同，包含新增源码内容。

- 包路径 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-18-typography/signed/DD/Build/Products/Debug-iphoneos/Nastart.app`
- 主程序 SHA-256 `734e7dfe0ee7d1165a78a182345d672e073851e9975a33e172b107bb804ffc69`
- 构建输入清单 SHA-256 `1fca1292c6585c5abef74c445abfb6ef27eace2154ea7f46b1e31587fa06f2fd`
- 验签和构建记录 `signed/verify.txt`、`signed/build.log`。清单对应构建输入。对比电视与 iOS 清单，两个 TV Swift 文件是两次构建之间唯一变化的文件。

tvOS 使用现有描述文件和签名配置，独立 DerivedData 构建通用 tvOS Debug，2026-12-18 08:15:26 至 08:16:39 CST。深度严格验签通过，包标识 `com.changliwen.nastart.tv`。两端包版本均为 `0.1.0 (1)`。

- 包路径 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-18-typography/signed-tv/DD/Build/Products/Debug-appletvos/NastartTV.app`
- 主程序 SHA-256 `e830af60fe6e26b81e3ab41e067b6e1f0fd0ae4d6751010a0e9ca7e3cdfec59c`
- 构建输入清单 SHA-256 `406d240803854acff9701aa2ae8e8a8fd80c8fc797a1e2a2940654bc698ba845`，构建前后相同。
- 验签和构建记录 `signed-tv/verify.txt`、`signed-tv/build.log`。此次描述文件到期于 2026-12-20 10:03:04 CST，安装窗口仍需现场核对目标覆盖。

本批未覆装或操作真机，实屏字号、VoiceOver 和实体电视遥控仍待对应设备窗口。需要按 Claude 的具体比例进一步校准时，可用一张隐去账号信息的 iPad Claude 设置页截图及其字号档。
