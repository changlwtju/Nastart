# UI 一致性：按路径验收，不只验首页

## 范围与通过口径

设计与开发优先级见 [Nastart 全站体验优化总任务单](../design/CLAUDE-INSPIRED-NASTART-UX-BACKLOG.md)；本页用于记录验收覆盖，不复制任务状态。

从 [Claude 双端真机对标](../archive/handoffs/2026-12/MUSE-2026-12-14-CLAUDE-UI-DESIGN-REVIEW.md) 提取可复用的界面原则，不复制第三方品牌、衬线字或无文字主导航。Claude 新旧版本和不同账号只按实测记录，不由两个截图推断唯一断点。Nastart 的清流、栈列、流光仍有自己的结构，不为统一改成同一皮肤。

**按一整条路径、用同一数据交前后实屏。** 至少一次经过根页、子页及第三层或弹层，关闭后检查原选中、原滚动锚点与入口。普通、空、加载、错误和禁用态分别有清楚的解释或下一步；不是每个页面都必须放主按钮。按产品原有常用路径使用，不为了截图开启 NAS 权限、修改书签或出现真实错误态。模拟器是尺寸和交互回归，不替代系统读屏、真机分屏或实体遥控。

### 检查项

- **画布与内容面**：同主题/亮暗下，标题周边、正文留白和滚动后的空白使用连续画布；同组组头与行不靠色块切割。先用 [启动台样板](../design/TASK-STATUS-DOTS-AND-SYNC-COPY.md) 验首屏、滚动、空态和子页，再逐页迁移。

- **标题到首段**：导航栏/栏头实际底边到第一块有效正文上沿，同容器统一，首批按[标题与状态标记规范](../design/TASK-STATUS-DOTS-AND-SYNC-COPY.md#追加要求页面标题与首段正文的上沿)的口径逐页标线。

- **文字与配色**：标题、正文、辅助文字各有职责；普通行不全加粗，只有真实按钮、警告、选中项用强调。功能说明在浅暗下都读得清，不能把淡色占位符拿来做正文；状态与选中不只靠颜色。
- **宽度和基线**：对比同一窗口、同类整行、直边，两侧对齐；图标、标签与右侧值/箭头职责清楚。保持一个阅读宽度上限，不把媒体图集缩成设置表单；同页面未给所有控件强制同宽。
- **动态字号和键盘**：大字号优先换行、堆叠、滚动；不要缩字或固定行高。键盘露出后仍能完成主要操作。尾部、取消、保存、错误提示与系统安全区均检查。
- **层级与返回**：单次选择、设置表单和附属弹层分别按用途；不让标签/警告看起来像按钮。隐藏父页不响应触控或读屏，同时保留确实需要的导航状态。开发前后不改数据、端点、证书、门控、播放意图及设备配对。
- **验证维度**：iPhone 窄屏、iPad 同机横竖屏及系统窄窗；至少浅/暗各次和辅助字号；tvOS 独立和实体 Siri Remote 记录。原生 VoiceOver 作为独立证据，不以 AX 树冒充。

## 12 月 19 日 Apple TV 界面路径

页头精修沿启动台 → 存储与媒体 → 连接管理、启动台 → 连接详情 → 诊断两条路径核按钮外形、标签、焦点和返回。另抽查设备、事项、我的、影片和音频库的同类操作。 [页头精修交接](../archive/handoffs/2026-12/CODEX-2026-12-19-TV-TOOLBAR-POLISH.md)

启动台 → 连接详情 → 展开、收起诊断 → Menu 回原卡。清流浅色与栈列暗色沿用同一套离线示例，检查状态可读、刷新与诊断按钮对齐、禁用和焦点的区分。设备 → 网络信息验证在两项可用时可左右切换焦点。电视坐距、流光及实体遥控待真机。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-19-TV-UI-CONSISTENCY.md)

## 12 月 18 日导航路径

12 月 19 日复核已存 iPhone 13 默认字号流光 AX。启动台和我的页首段距原生栏下缘均为 16 pt，启动台首两张卡相距 16 pt。两页网页夹具已完成本机烟测，真机用同一手势比较空表单和有草稿表单。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-19-ACCEPTANCE-PREPARATION.md)

从原生 Back、全屏关闭和临时任务取消分别进入并返回。复核 iPhone Tab、iPad 侧栏和外观面板、服务搜索、媒体弹层、帮助与许可、网页串流取消、队列关闭以及 Apple TV 遥控回焦。具体控件、例外及真机待验见[导航路由矩阵](../archive/handoffs/2026-12/CODEX-2026-12-18-NAVIGATION-CONSISTENCY.md)。

同日补测使用实际两页 WKWebView 历史与同一向下手势，复现并修复填写串流地址后仍能下拉关闭。在 iPhone 13 与 iPad A16 模拟器确认前进、后退、关闭与草稿状态。真机验收请以修复后的 iOS 构建为准。 [补测交接](../archive/handoffs/2026-12/CODEX-2026-12-18-JELLYFIN-RANGE-AND-NAVIGATION-FOLLOWUP.md)

## 12 月 17 日复验路径

| 路径 | 复验条件 |
| --- | --- |
| iPad 我的 → 外观 → 流光 → 设备、事项 → 我的 → 画廊 | 横屏默认和 AXL 各过一轮。卡片、滚动和原生 Back 各自有实际反馈，侧栏切换后保持画廊。 |
| iPad 我的 → 第三方许可 → FFmpegKit → 返回 | 横屏默认字号检查 Back 与 `sidebar.left` 独立。AXL 检查原文分段、全文复制、文末及返回；记录 AX 快照耗时，原生 VoiceOver 实听单独记。 |
| 启动台 → 存储与媒体 → Audio Station / 本地库 / 共享来源 | iPhone 13 和 iPad 流光浅暗，测目录统计、直通／转码副标题及媒体库节头。普通小字至少 4.5:1。 |
| Jellyfin 网格／搜索／收藏，Audio Station／Navidrome 专辑 | 采年份、计数、歌手、曲目组头及播放全部／格式徽章。确认 iPad 搜索 Back，空收藏采用次级文字色。回退片架无真机条目时记离线覆盖。 |

A1–A7 第一版模拟器通过定点路径。该版 iPad 全集 80 项中 70 通过、1 跳过、9 失败。后续修正后，原 9 项在 A16 全集中全部通过。全集另有 4 项出现失败，独立复跑 3 项通过，另一项与原有跳过项均需要实际 820 pt 窗口。80 项中累计 78 项通过、2 项受窗口条件跳过，首轮失败及结果包局限见本轮交接。 [iPad 离线收口](../archive/handoffs/2026-12/CODEX-2026-12-17-IPAD-OFFLINE-SUITE-FOLLOWUP.md)

现场在 iPhone 13 和 iPad A16 的 `9f9f526b…` 上完成复验。iPad 两种字号切区回画廊均可操作。许可 Back 与侧栏各自可触达，GPL 首段查询 0.66 秒、全文复制和文末返回通过。流光浅暗 62 个点位全达标。A6 回退片架暂为空，13 的 Navidrome 待登录条件，原生 VoiceOver 实听待现场。 [真机复验](../archive/handoffs/2026-12/MUSE-2026-12-17-A1-A7-REVERIFICATION.md) · [前一版离线记录](../archive/handoffs/2026-12/CODEX-2026-12-17-A1-A7-MEDIA-UI-CLOSEOUT.md)

队列编辑与 Navidrome 入口批在 iPad 重跑 7 项、iPhone 13 重跑 6 项 A1–A7 界面守卫。画廊默认及 AXL、长许可查询和回程、Jellyfin 搜索和回退条目、浅／深小字及三主题行高路径通过。4.5:1 色令牌断言通过，真机 62 点位及 16.0 pt 顶距沿用原回执。 [本轮证据](../archive/handoffs/2026-12/CODEX-2026-12-17-NAVIDROME-ENDPOINT-AND-QUEUE-DELETE.md)

## 页面清单及本次范围

| 路径（入口 → 次级 → 状态或返回） | 当前关注点 | 本批处理 |
|---|---|---|
| iPad 全局左侧栏导航（启动台 / 设备→文件 / 我的→外观；宽窗展开/收起 & 窄窗浮层） | 无重复顶部四 Tab；展开/收起按钮与二级页 `< Back` 严格分离；切换入口/横竖旋转/窄窗后保持原目录与滚动位置；隐藏页不响应点击与读屏；扣侧栏后内嵌分栏不硬塞三栏。 | **真机主力项已过**：`MUSE-2026-12`（`59ac87a4…`）实机通过窄窗浮层、容器滚动/位置保持、Back/侧栏分离与主题列表返回；Split View 真拖拽与 VoiceOver 实听待现场。[真机回执](../archive/handoffs/2026-12/MUSE-2026-12-16-LAUNCHPAD-ISOMORPHISM-VERIFICATION.md) |
| 我的 → 外观 → 主题选择 → 流光预览 → Back → 外观；栈列宽屏/窄屏 | 混合的设置分组、主题当前值、小字、预览标题顺序、内嵌父页重建导致位置丢失，免费主题与 Plus 提示不可混淆；主题预览不含假媒体行（「港湾灯火」）；iOS 16 首卡 16 pt 与主题列表顶栏无缝。 | **残差 1 真机已收敛**：`d3cdeff3…` 在 `13`（iOS 16.3.1）与 `iPad`（iPadOS 27.2.1）均实测首卡 `16.0 pt`（跨机差 `0.0`）且轻滑回顶与滚动指示器通过；`18` 栈列/流光对照待用户窗口。[第二轮回执](../archive/handoffs/2026-12/MUSE-2026-12-16-TOP-SPACING-RECHECK-2.md) · [二轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-TOP-SPACING-CONVERGENCE-FIX.md) |
| 我的 → 第三方许可 → 依赖详情 → 返回列表 | 底注固定 38 pt、版本/许可强排同一行；容易漏测的大字号底页和截断。 | **连续画布与 AX10 UI 回归已过**：切入 `.nastartInlineStackedPageList()` / `continuousCanvas: true`、`NastartSectionHeader40` 与 `DeviceInformationStyle.note`，新增 `testAcknowledgementListNoticeAndDetailAtAccessibilitySize` 通过 `iPhone 13` 与 `iPad A16` 验证；真机抽查可随下包顺检。[收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-CONTINUOUS-CANVAS-AND-IPAD-CONNECT-CLOSEOUT.md) |
| 启动台未连接／异常 → 连接入口 → 发现/手填 → 键盘、行内失败、取消 | 欢迎内容不宜铺满 iPad，主次动作差别清楚，Agent 配对不冒充 DSM 登录；键盘不挡主按钮，失败留表、留保存配置并支持就地重试。 | **连续画布＋iPad 横屏 AXL 横幅收紧**：连接/发现/Agent 全部切入 `.nastartInlineStackedPageList()` 与首节头 `NastartSectionHeader40`，并改 `inlineBottomErrorBanner` 为 `ViewThatFits` 自适应＋宽屏横向重试按钮避免遮挡大半表单，`testP0NASConnectionAndRecoveryFlow` 在 `iPhone 13` / `iPad A16` 通过；真机 LAN/证书/分屏/读屏待现场。[收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-CONTINUOUS-CANVAS-AND-IPAD-CONNECT-CLOSEOUT.md) · [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-15-P0-CONNECT-AND-FILES-DEVICE.md) |
| 启动台已连接 → 连接详情／更多与工具面板 → 返回 | 连续主题画布、同组内容面、NAS 状态与常用入口；保留真实告警入口；清流六图对齐、0 告警无叹号、断连不显「在线」、告警弹层后保持折叠；清流/栈列/流光首页同构。 | **三主题同构三机真机全过**：`59ac87a4…`/`30498f7b…` 已在 `13`、`iPad`（含 100% AX）与 **`iPhone 18 Pro Max`（栈列/清流/流光逐帧一致＋恢复流光）** 实机过验，不再重测。[四轮及18回执](../archive/handoffs/2026-12/MUSE-2026-12-16-TOP-SPACING-RECHECK-3.md) · [收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-JELLYFIN-CONTINUOUS-CANVAS-AND-IPHONE18-SYNC.md) |
| 设备 → 文件夹 → 文件详情 / 预览 → 返回原路径 | 顶栏、长文件名与 `.monospacedDigit()` 大小在字号 10 纵排；搜索/媒体空筛选/部分失败分流；返回原条目及消失时同组相邻回退。 | **P0-b 规范收口**：列表/网格共享 `FileBrowserMediaFilter` 与工具栏筛选 `Menu`，搜索清空保留筛选及滚动锚点，`NastartEmptyStateCard` 单 CTA；`18 Pro Max`/`13`/`iPad` 离线与同包 `121fa2d5…` 实测通过，真实分屏与原生 VoiceOver 待现场。 [规范交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-CLAUDE-MOBILE-SPEC-P0-P1.md) · [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-15-P0-CONNECT-AND-FILES-DEVICE.md) |
| 设备 → 容器／网络／套件／资源／证书／Agent → 详情或编辑 → 返回 | 同列外沿、标签起点、`16 pt` 内联顶距、连续画布、高对比 `DeviceInformationStyle.note`；容器原项、滚动偏移及焦点回程。 | **Batch 2 离线过验＋首节头统一**：上述设备子页全部迁入连续画布＋`16 pt`＋高对比说明，并统一 `网络详情`/`证书`/`Agent`/`服务资源` 接入 `NastartSectionHeader40`（`iPhone`/`iPad` 实测网络首节头 `16 pt`、`<= 34 pt`），iPhone/iPad 返回保留原项 `y`；真实 NAS、Split View 与 VoiceOver 待 Muse。 [二轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-TOP-SPACING-CONVERGENCE-FIX.md) · [Batch 2 交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-UI-CONSISTENCY-BATCH2-THREE-PLATFORMS.md) |
| 事项 → 监测项／待处理／历史 → 详情 → 返回／空态 | 同一分段起点，监测项只读详情与「自动监测说明」折叠入口；历史仅行内严重度指示点＋名称，原因与真实 `completedAt` 在详情，不误开编辑表单。 | **行高令牌统一**：监测项／历史接入 `36 pt`＋`56 pt` 标准行（`60 pt`）、待处理双行接入 `68 pt` 及右对齐 `NastartStatusLabel`，`iPhone 13` 与 `iPad A16` 默认/AX10 通过；真机待现场。[同构交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-LAUNCHPAD-ISOMORPHISM-AND-ROW-TOKENS.md) |
| 我的 → iCloud → 同步范围 → 返回 | 首次关闭、待同步、历史时间、开启、同步中、失败；开关附近保留凭据说明。 | P1 样板过验。同步范围和原权利数据来自既有实现。[同数据对照](results/2026-12/2026-12-15-P1-IPAD-SAMPLES.md) |
| 我的 → 播放器／隐私（钥匙串＋导出）／帮助（文章＋开发诊断） → 子页 → 返回 | 连续画布、`16 pt` 顶距与节头齐平、`DeviceInformationStyle.note` 对比度、播放器音频 SF Symbol + `AccessibilityXL` 二行不截断；三主题顶栏无缝；导出与诊断零崩。 | **`(e)` 真机全项已收敛**：`30498f7b…` 在 `13`/`iPad` 实测五页帧高 `30 pt`、`frame gap 16.0 pt`、行盒顶偏 `0.33–2.00 pt`（`≤ 2 pt`）、字形净空 `16.33–18.00 pt`、跨机差 `0.83–1.33 pt` 与 `AXL` `30 → 59 pt` 零裁切；后续补齐连接/许可/文件详情连续画布收口，Split View／VoiceOver／`18` 留待现场。[四轮真机回执](../archive/handoffs/2026-12/MUSE-2026-12-16-TOP-SPACING-RECHECK-3.md) · [收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-CONTINUOUS-CANVAS-AND-IPAD-CONNECT-CLOSEOUT.md) |
| 影音库 → 海报 → 多季剧集 / 单集 / 播放器 → 字幕、章节等 → 关闭 | 保留海报主次、原集标记、原播放意图；长标题、底部行、外置选择器和关闭入口。 | **Batch 3＋Jellyfin 连续画布与 AA 收口**：在已过真机抽验及 P2 共享守门基础上，补齐 `JellyfinLibraryView`/收藏/搜索/片库网格/专辑的 `continuousCanvas: true` 与 `JellyfinShelfHeader` `DeviceInformationStyle.note` 对比度并扩充 15 文件防回归守门；`Emby`/`Plex`/`Jellyfin` 实库真机、外置末行、VoiceOver 与 Split View 待现场。 [收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-JELLYFIN-CONTINUOUS-CANVAS-AND-IPHONE18-SYNC.md) · [Batch 3 真机](../archive/handoffs/2026-12/MUSE-2026-12-15-UI-CONSISTENCY-BATCH3-DEVICE.md) |
| 音乐 → 专辑 / 歌单 / 文件夹 → 队列、歌词、定时 → 返回 | 专辑与当前输出显示依序出现，不以等宽替代媒体层级；大字号与返回锚点不锁死。 | **Batch 3 真机抽验＋P2 修复**：iPad 实机 `Audio Station` 浅色歌手/专辑返回同框、深色 AX10 首页/专辑行高可读；P2 修复 `NavidromeCategoryBrowserView` 缺 `.inline` 导致的 AX10 `"艺术家"` 叠压 `"歌曲"` 并加几何断言与回程守门；真实 `Navidrome` 授权曲库与真机 Audio/VoiceOver 待现场。 [Batch 3 真机](../archive/handoffs/2026-12/MUSE-2026-12-15-UI-CONSISTENCY-BATCH3-DEVICE.md) · [P2 交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-UI-CONSISTENCY-P2-SHARED-TEMPLATES-AND-GUARDRAILS.md) |
| Apple TV → 启动台／设备（网络·容器·套件·证书·Agent）／事项／我的／影音与音乐 → 子页 → Back | 电视连续画布、`TVTheme.note` 十尺对比、不照搬触屏样式，覆盖从顶栏/子页/影音卡进入与 Back 返回原焦。 | **十尺字阶对齐与回归**：`TVType` 新增 `navigationTitle/sectionTitle/rowTitle/helperStatus` 映射且 `TVFeatureTile` 复用共享角色；`NastartTVTests` + `TVLaunchTests` `147/147` 与通用 tvOS `Release` 通过；实体 Siri Remote 与十尺实机可读待现场。[对齐交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-UNIFIED-TYPOGRAPHY-AND-CARDS.md) |

本批具体改动及验证分设备记录，以当轮交接为准；待测不记成已过。

| P2 续验缺陷 | 终版真机基线 | 本次开发处理 |
|---|---|---|
| 共用视频库空态说明 | iPhone 13／iPad A16 浅色约 3.3–3.4:1，Apple TV 暗色局部约 3.6:1。 | 共用 `MediaLibraryEmptyState` 调整说明前景色，三端分别测浅暗实际背景。Emby／Plex 原生授权库和外置播放器末行继续单列。 |
| 文件夹 → 刷新失败且有缓存 → 重试 | iPhone 13 390 pt，进程 AccessibilityXL，浅暗均约 630 pt 横幅并挡住首个缓存文件；同包 iPad 横窗通过。 | 依据可用宽度选择横排或纵排，窄窗让重试独占一行。验首个缓存文件在初始视口可点按，iPad 横窗一并复核。 |
| 移动端外置播放器选择器 → 末行 → 取消 → 返回 | 原机末行待验。离线在 390／820 pt 竖窗用进程 AccessibilityXL 复测。 | 选择器行标签使用系统主前景色。单列验证「其他 App」完整可按、取消提示后原行位置和关闭后播放时间。 [影音交接](../archive/handoffs/2026-12/CODEX-2026-12-15-P2-EXTERNAL-PICKER-AND-TV-LIBRARY-RETURN.md) |
| Apple TV → Emby／Plex → 详情 → 两级 Back | 深色合成目录沿用已有回执。真实授权库、实体 Siri Remote 待现场。 | 补栈列浅色软件遥控，分别核目录原条目及原服务卡。 [影音交接](../archive/handoffs/2026-12/CODEX-2026-12-15-P2-EXTERNAL-PICKER-AND-TV-LIBRARY-RETURN.md) |

Navidrome 防叠及已取得的真实库回程沿用同包记录。系统字号、原生 VoiceOver、双 App 分屏、实体 Siri Remote 和十尺可读性各自待现场。 [P2 终版真机回执](../archive/handoffs/2026-12/MUSE-2026-12-15-UI-CONSISTENCY-P2-FINAL-CONTRAST-DEVICE.md) · [同包补验](../archive/handoffs/2026-12/MUSE-2026-12-15-UI-CONSISTENCY-P2-FOLLOWUP-DEVICE.md) · [修复与验证](../archive/handoffs/2026-12/CODEX-2026-12-15-P2-EMPTY-STATE-AND-FILE-BANNER.md)

## 简化的是用户任务，不是功能数

按「我要做什么」组织，不按实现和服务名组织。常用项有一个明显的正门，低频项从相关上下文进入；同一件事可以有便利入口，但不能通到两套互不一致的流程。界面不必一律短，风险较高的动作仍保留必要确认。衡量的是进入任务前要做的决定、误触后能否恢复，以及子页回来后用户需不需要重新找路。

| 用户想做的事 | 默认应看到 | 收到相关的次级入口 | 不这样做 |
|---|---|---|---|
| 看 NAS 是否正常、继续用常用服务 | 启动台一眼见状态、常用项和异常数量；只在真异常突出说明 | 状态详情、诊断导出、刷新及服务编排 | 把在线、正常、运行时长做成三个同等重要的控件 |
| 连接 NAS 或恢复连接 | 一个清楚的「连接 NAS」或恢复原连接；告诉用户发生了什么 | 发现、二维码、手动填写是同一个任务的入口；证书、协议和端口按场景解释、不能隐去风险 | 让普通用户在开始前先理解 DSM、Agent 与各种协议的实现分类 |
| 找文件、看设备或处理一个事项 | 设备优先文件与常用入口；事项区明确「现在需要我做什么」 | 网络、证书、套件、资源指标按「查看状态／管理连接／排查」归类；只读状态不是按钮 | 把展示信息做成像可执行操作的胶囊；为藏乱把关键入口多加一层 |
| 看一集、听一张专辑 | 影音入口先看继续播放、库与搜索；详情先给标题和播放 | 在播放器内保留与此刻内容有关的字幕、章节、队列，深设置在「我的」 | 选择画质、证书或高级播放模式才能先起播；关闭弹层重新定位到顶部 |
| 调整体验、安全或同步 | 「我的」按「外观与播放／账户与同步／隐私与帮助」等用户语言分区 | 具体配置进入稳定子页；流光预览回原项，联网权限和破坏性操作需明确确认 | 给相同动作不同的名称；混用返回、取消与保存；将免费基本能力藏进 Plus |

**判断是否真的简化**：新方案常用路径不得比旧路径增加步骤；除身份、安全或高后果动作外，不重复确认。次级页顶部是可理解的当前任务，而不是一串实现名词。列表 → 详情 → 返回保留原项；编辑取消不写入；出错说明「发生什么、能否重试、已有值是否保留」。验收记录从首屏完成任务的点击数、返回后是否还要重新找条目、以及页面末行是否可达，不能只给一张首页截图。先做「连接 NAS」与「设备 → 文件 → 详情返回」的路径梳理，再逐页迁移；低频运维不能误删，可先从首屏退到上下文。
