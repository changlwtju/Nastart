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

## 页面清单及本次范围

| 路径（入口 → 次级 → 状态或返回） | 当前关注点 | 本批处理 |
|---|---|---|
| 我的 → 外观 → 主题选择 → 流光预览 → Back → 外观；栈列宽屏/窄屏 | 混合的设置分组、主题当前值、小字、预览标题顺序、内嵌父页重建导致位置丢失，免费主题与 Plus 提示不可混淆。 | **规范收口**：接入 `DeviceInformationStyle.note` 与非纯色 `checkmark.circle.fill` 选中标记，暗色英文 AX10 过验；真机分屏与读屏待验。 [规范交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-CLAUDE-MOBILE-SPEC-P0-P1.md) |
| 我的 → 第三方许可 → 依赖详情 → 返回列表 | 底注固定 38 pt、版本/许可强排同一行；容易漏测的大字号底页和截断。 | 本地说明并入可滚动列表，辅助字号下元数据纵排；新增测试。 |
| 启动台未连接／异常 → 连接入口 → 发现/手填 → 键盘、行内失败、取消 | 欢迎内容不宜铺满 iPad，主次动作差别清楚，Agent 配对不冒充 DSM 登录；键盘不挡主按钮，失败留表、留保存配置并支持就地重试。 | **P0-a 规范收口**：补 `@FocusState`、Host/Port 就近校验、自签名折叠提醒、AX10 全宽可滚动 `inlineBottomErrorBanner` 与 `44 pt` 热区；`18 Pro Max`/`13`/`iPad` 离线过验，真实 LAN/证书/分屏/读屏待现场。 [规范交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-CLAUDE-MOBILE-SPEC-P0-P1.md) · [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-15-P0-CONNECT-AND-FILES-DEVICE.md) |
| 启动台已连接 → 连接详情／更多与工具面板 → 返回 | 连续主题画布、同组内容面、NAS 状态与常用入口；保留真实告警入口；清流六图对齐、0 告警无叹号、断连不显「在线」、告警弹层后保持折叠。 | P1 样板＋六图收简补漏：`iPhone 13`／`iPad A16` 模拟器已过，真机待验。[收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-SIX-SCREENS-POLISH-CLOSEOUT.md) · [同数据对照](results/2026-12/2026-12-15-P1-IPAD-SAMPLES.md) |
| 设备 → 文件夹 → 文件详情 / 预览 → 返回原路径 | 顶栏、长文件名与 `.monospacedDigit()` 大小在字号 10 纵排；搜索/媒体空筛选/部分失败分流；返回原条目及消失时同组相邻回退。 | **P0-b 规范收口**：列表/网格共享 `FileBrowserMediaFilter` 与工具栏筛选 `Menu`，搜索清空保留筛选及滚动锚点，`NastartEmptyStateCard` 单 CTA；`18 Pro Max`/`13`/`iPad` 离线与同包 `121fa2d5…` 实测通过，真实分屏与原生 VoiceOver 待现场。 [规范交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-CLAUDE-MOBILE-SPEC-P0-P1.md) · [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-15-P0-CONNECT-AND-FILES-DEVICE.md) |
| 设备 → 容器／网络／套件／资源／证书／Agent → 详情或编辑 → 返回 | 同列外沿、标签起点、`16 pt` 内联顶距、连续画布、高对比 `DeviceInformationStyle.note`；容器原项、滚动偏移及焦点回程。 | **Batch 2 离线过验**：上述设备子页全部迁入连续画布＋`16 pt`＋高对比说明，iPhone/iPad 返回保留原项 `y`；真实 NAS、Split View 与 VoiceOver 待 Muse。 [Batch 2 交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-UI-CONSISTENCY-BATCH2-THREE-PLATFORMS.md) |
| 事项 → 监测项／待处理／历史 → 详情 → 返回／空态 | 同一分段起点，监测项只读详情与「自动监测说明」折叠入口；历史仅行内严重度指示点＋名称，原因与真实 `completedAt` 在详情，不误开编辑表单。 | P1＋Batch 2＋六图收简补漏：`TaskStatusDotTone` 单测与双端模拟器 UI 已过；真机隔离事项与 VoiceOver 待现场。[收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-SIX-SCREENS-POLISH-CLOSEOUT.md) |
| 我的 → iCloud → 同步范围 → 返回 | 首次关闭、待同步、历史时间、开启、同步中、失败；开关附近保留凭据说明。 | P1 样板过验。同步范围和原权利数据来自既有实现。[同数据对照](results/2026-12/2026-12-15-P1-IPAD-SAMPLES.md) |
| 我的 → 播放器／隐私（钥匙串＋导出）／帮助（文章＋开发诊断） → 子页 → 返回 | 连续画布、`16 pt` 顶距、`DeviceInformationStyle.note` 对比度、播放器音频 SF Symbol + `AccessibilityXL` 二行不截断＋「音频规则说明」折叠；导出与诊断零崩。 | **Batch 2＋六图补漏＋规范收口**：`PlayerSettingsView` 接入共享 `NastartAdaptiveMenuRow`，`NastartHalfSheetShell` 关闭键补 `44×44 pt`，三端模拟器标准/AX10 通过；VoiceOver/Split View 待现场。 [规范交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-CLAUDE-MOBILE-SPEC-P0-P1.md) |
| 影音库 → 海报 → 多季剧集 / 单集 / 播放器 → 字幕、章节等 → 关闭 | 保留海报主次、原集标记、原播放意图；长标题、底部行、外置选择器和关闭入口。 | **Batch 3 真机抽验＋P2 收口**：移动端 `170a9f66…` 启动台服务搜索/管理详情往返实屏已过；P2 提炼共享模板并补 WCAG AA/源码契约/几何防叠守门；`Emby`/`Plex` 真实可读样本、外置播放器末行、VoiceOver 与 Split View 待现场。 [Batch 3 真机](../archive/handoffs/2026-12/MUSE-2026-12-15-UI-CONSISTENCY-BATCH3-DEVICE.md) · [P2 交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-UI-CONSISTENCY-P2-SHARED-TEMPLATES-AND-GUARDRAILS.md) |
| 音乐 → 专辑 / 歌单 / 文件夹 → 队列、歌词、定时 → 返回 | 专辑与当前输出显示依序出现，不以等宽替代媒体层级；大字号与返回锚点不锁死。 | **Batch 3 真机抽验＋P2 修复**：iPad 实机 `Audio Station` 浅色歌手/专辑返回同框、深色 AX10 首页/专辑行高可读；P2 修复 `NavidromeCategoryBrowserView` 缺 `.inline` 导致的 AX10 `"艺术家"` 叠压 `"歌曲"` 并加几何断言与回程守门；真实 `Navidrome` 授权曲库与真机 Audio/VoiceOver 待现场。 [Batch 3 真机](../archive/handoffs/2026-12/MUSE-2026-12-15-UI-CONSISTENCY-BATCH3-DEVICE.md) · [P2 交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-UI-CONSISTENCY-P2-SHARED-TEMPLATES-AND-GUARDRAILS.md) |
| Apple TV → 启动台／设备（网络·容器·套件·证书·Agent）／事项／我的／影音与音乐 → 子页 → Back | 电视连续画布、`TVTheme.note` 十尺对比、不照搬触屏样式，覆盖从顶栏/子页/影音卡进入与 Back 返回原焦。 | **P1＋Batch 2＋Batch 3＋P2 离线过验**：`TVLaunchTests` `3/3`＋`NastartTVTests` `144/144` 验证共享 `tvContinuousInformationPage()`、`TVTheme.note` AA 对比与焦点防叠及 Emby/Navidrome Back 回焦；`7f0065be…` 已装机待实体 Siri Remote 与十尺现场可读性核验。 [P2 交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-UI-CONSISTENCY-P2-SHARED-TEMPLATES-AND-GUARDRAILS.md) |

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
