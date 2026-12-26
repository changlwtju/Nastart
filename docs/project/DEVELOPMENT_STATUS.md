# 当前开发进度、问题与后续计划

2026-12-26 **§26 自适应播放接续。** 起播供给恢复取消后开放一次稳态预准备，正式接管复用清单准备结果。探针固定播放认证端点并区分拒绝。电视增加真实退场边界，F-06 长 GOP 与 iPad LAN 仍待真机时延。双端无签名 Release、移动端定向单测/UI 和电视回环通过。慢清单首次 32.7 秒分摊、两次降档低于 24 秒及原画恢复待 Muse。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-26-ADAPTIVE-SECTION26.md)

2026-12-26 **自适应播放第二轮复测接续。** F-06 精确前滚和过早升稳态回填造成不同阶段的等待，私网实际回源挡住旧版提前准备与测速。iPad AX 宽度由现有轮询窗口解释，待新包确认两列。电视零供给窗口增加有界自愈及代际事件，旧故障具体来源待同窗证据。双端 Release 和定向离线验证完成，真机复测待 Muse。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-26-ADAPTIVE-PLAYBACK-FOLLOWUP.md)

2026-12-26 **蜂窝自动路线与转码供给修正。** 移动端增加有界探索、同源影子测速、转码预留档位与提交计时，电视增加转码无轨反馈。13 两次退出无匹配系统记录，启动锚点独立保留。新包验证弱链路储备与续播门槛，18 真蜂窝待诊断。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-26-ADAPTIVE-PLAYBACK-HANDOFF.md)

2026-12-26 **续播与并发弱链路接续。** 13 修正命名 Wi-Fi 路线的早期供给确认、启动及稳态预读和替换竞争，iPad 降低 MKV 原画私有 IP 路线的初始解码门槛。TV 按持续缺水及累计缓冲先协商转码，KS/AV 共享会话证据。DSM 过期态离线 UI 已验。双端 Release 过，移动端目标秒数、电视 B 实测和 C/D 完整对拍待 Muse。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-26-RESUME-WEAK-LINK-EVIDENCE.md)

2026-12-25 **多终端和电视专项进源码。** 电视弱链路原画储备、预读、单次自动转码和脱敏沙盒证据，13 公网原画停滞恢复和正式 trace 留存，电视退出与焦点、字幕迁移、登录和 DSM 卡片已更新。iPad M-01 t3 前定位和首包仍需同断点配对证据。当前包无真机结果，P2 阻塞开放。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-25-MULTI-TERMINAL-AND-TV.md)

2026-12-25 **续播分段与证书诊断跟进。** 13 F-06 最慢窗首视频包→接受帧 10.842 秒，另一慢窗主要在首包前；iPad M-01 前滚 0.485 秒且续播超 3.5 秒，13 M-01 单次 t3 后短回填 1.639 秒。新源码保留 t4 前后关联的 Range 和证书首条/总次/同类数。依赖 Muse 串行新包实验定位 Range、源供给与索引差异，再决定优化策略。iPhone 18 与其他 BLOCKED/U 继续登记，DSM 搜索待产品定夺。 [本轮交接](../../docs/archive/handoffs/2026-12/CODEX-2026-12-25-RESUME-RANGE-CERTIFICATE-FOLLOWUP.md)

2026-12-25 **鉴权／定位跟进已对拍。** iPad F-10 SMB 为隐藏控件时旧轨触点落至播放画面。代码保护隐藏轨道并保持可见时间轴全宽。13 F-06 慢样本分别落于关键帧前滚和首帧后再缓冲，限定公网域名 Wi-Fi 原画的短回填已接入，旧/新断点各三次仍待新包。Reader 零窗口保留失败或取消终态。CTRL/F-07 目录原因已关闭，搜索策略待决策。其他 BLOCKED/U 保留。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-25-AUTH-SEEK-REVERIFICATION-FOLLOWUP.md)

2026-12-25 **12-25 真机回执后源码接续。** 目录摘要与搜索计数可按操作 ID 同窗导出。SMB 等字节寻址 TS 接入稳定时长及共用 seek 边界。旧 DSM F-10 的 85% 坐标下取整复现 −8.87 秒的提交偏差，Muse 待以实际触点验收。M-01 慢轮差异主要出现在首个接受帧以前，F-06 续播等单机同窗。播放诊断按启动及 trace 补 Reader 和 ISO 字段。CTRL/F-07 服务端回执、4G 原画、竞品、iPhone 18 及未覆盖现场项目仍待相应窗口。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-25-AUTH-SEEK-FOLLOWUP.md)

2026-12-25 **12-25 播放汇总已接续。** P0 夹具复现跨扫描/播放穿透，已接共享持久退避。离线复现 F-10 时间轴 85% 坐标偏差并修正；iPad CTRL/F-07 服务端条数、F-10 实际落点、M-01 同路线深定位和 13 F-06/F-01 的同窗归因待 Muse。诊断改为可导出文本文件，旧包缺字段、4G、竞品及 18 未转验收。 NetworkMedia 480 项含 6 跳过，iOS 817 项含 3 跳过，均零失败。13 模拟器 UI 4/4，iPad 字幕复跑 2/2，iOS/tvOS 无签名 Release 过。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-25-PLAYBACK-AUTH-SEEK-EVIDENCE.md)

2026-12-25 **DSM 文本编辑域名／IP 对照。** 离线复现域名经过移除 Cookie 的代理时写权限检查失败。源码改为域名文本编辑在同一来源通过表单复用 File Station 会话，补阶段诊断、原地重试与冲突草稿。iPhone 13 模拟器 21 项单测、3 项 UI，iPad 编辑回归和 iOS Release 编译通过。实际 NAS 域名／IP 的配对结果待 Muse。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-25-DSM-FILE-EDIT-ORIGIN.md)

2026-12-24 **大体积聚焦轮修正。** 旧包 F-06 保留 F，崩溃类型待系统报告。iPad F-10 已从旧包实屏确认错误总时长。源码修正 File Station 混合目录/短页/异常空态、DSM TS 时长、存储入口布局、紧凑横屏字幕、音量边界及健康检查告警频率。Jellyfin 同窗路线与供给仍待采。 两台模拟器最终定向回归及 iOS/tvOS Release 编译通过。 [聚焦轮接续](../archive/handoffs/2026-12/CODEX-2026-12-24-LARGE-FILE-FOLLOWUP.md)

2026-12-24 **iOS 播放全维度校验后修复。** 客户端 WebDAV 401 与 DSM 407 已用离线故障夹具复核，Jellyfin 恢复策略、窗口诊断和共用控件已更新。iPhone 13 模拟器 778 项单测通过、3 项跳过，UI 3/3，iPad 9/9，双端无签名 Release 编译通过。真实 Wi-Fi 恢复受来源封锁状态制约，竞品速度与 60 秒稳态需按新包复测。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-24-VIDEO-PLAYBACK-FIXES.md)

2026-12-20 **第三批尾部告警清零并双端覆装 iPad A16 与 Apple TV 4K**。修复 `LaunchpadLayoutViews.swift`、`AudioPlayerView.swift` 告警（iOS 增量编译 0 告警）。最新签名包已保数据覆装 **iPad A16**（`399367c3…`，seq `2104`，PID `8578`，仅运行时键变化）与 **Apple TV 4K**（`1438f69e…`，seq `3056`，PID `3556`，22 键逐字节一致）。**iPhone 13** 避让中，**iPhone 18** 离线。 [审计交接](../archive/handoffs/2026-12/ANTIGRAVITY-2026-12-20-CODE-AUDIT-AND-OPTIMIZATION.md)

2026-12-20 **第二批代码端优化（Swift 6 隔离清零、格式化器缓存与写缓存 trace）回归通过**。改动涵盖 `AppTheme`/`PhotoAlbumStore`/`PhotoSourceAdapter`/`PhotoVisionIndexer`/`TasksView`/`LocalArtworkCache`/`TVAudioPlayerView` 七文件；`LocalArtworkCacheTests` **5/5**、iOS 三套单测 **235 过（1 跳过、0 失败）**、`NastartTVTests` **145/145** 均过。本批未覆装真机（**iPad A16** 仍 `a6f7aac7…`，**Apple TV 4K** 仍 `58f6950b…`，**iPhone 13** 避让中，**iPhone 18** 离线）。 [审计交接](../archive/handoffs/2026-12/ANTIGRAVITY-2026-12-20-CODE-AUDIT-AND-OPTIMIZATION.md)

2026-12-20 **全仓代码审计优化并更新 iPad A16 与 Apple TV 4K**。完成 196 份 Swift / 151,458 行查缺补漏：LRC 正则缓存、`MineView` 导出 `ISO8601DateFormatter` 缓存、`PhotoAlbumModels` 零 `DateFormatter` 时间轴分组、`zh-Hans` 补齐 `"相册"`（2090/2090 对齐）及 `TVNASViews.swift` 三处 Swift 6/编译器告警清零。iOS 288 有效通过（1 跳过、0 失败），`NastartTVTests` **145/145** 通过。保数据覆装 **iPad A16**（`a6f7aac7…`，seq `2096`，PID `8571`，41 键零改动）与 **Apple TV 4K**（`58f6950b…`，seq `3048`，PID `3551`，22 键逐字节一致）。**iPhone 13** 避让中，**iPhone 18** 离线。 [审计交接](../archive/handoffs/2026-12/ANTIGRAVITY-2026-12-20-CODE-AUDIT-AND-OPTIMIZATION.md)

2026-12-20 **iPad A16 与 Apple TV 4K 双端音频诊断加固并保数据签装**。iOS `AudioAirPlayDiagnostics.swift` 新增多频段 FLAC/WAV 无损对照与实时输出参数回显（`NonPlaybackPolicyTests` 206 过、定向 3/3、iOS Release 过），`43f51de2…` 已覆装 **iPad A16**（seq `2080`，PID `8552`，41 键零改动）；tvOS `TVAudioPlayerView.swift` 补齐 `sampleRateHz`/`outChannels`/`ioBufferMs`/`latencyMs` 会话日志（`NastartTVTests` **145/145**），`b0fa06aa…` 已覆装 **Apple TV 4K**（seq `3040`，PID `3544`，22 键逐字节一致）。**iPhone 13** 避让中，**iPhone 18** 离线。 [本轮交接](../archive/handoffs/2026-12/ANTIGRAVITY-2026-12-20-AIRPLAY-MULTIBAND-FIXTURE.md)

2026-12-20 **视频、音频和投屏按入口核对**。补齐 SFTP、DSM 电视音频、Jellyfin 曲目及系统镜像与应用内投送的分项。MacBook 接收准备通过，用户报告的 iPhone 18 发闷缺发送端现场证据。iOS 15 项、tvOS 5 项和 6 项 File Station／WebDAV／FTP／FTPS／SFTP 回环通过。已用文件分析确认 AAC 夹具高频贡献很低，并留存多频段 FLAC。 [本轮证据](../archive/handoffs/2026-12/CODEX-2026-12-20-MEDIA-MATRIX-AND-AIRPLAY-PREFLIGHT.md)

2026-12-19 **20:08 当前工作树四台真机更新确认**。两端构建严格验签。iPhone 13、Apple TV 与并行更新的 iPhone 18、iPad 均按真实安装回执及设备现装查询核实，记录两份独立同源 iOS 构建的包指纹和四台设备偏好。 [安装回执](../archive/handoffs/2026-12/CODEX-2026-12-19-FOUR-DEVICE-2008-UPDATE.md)

2026-12-19 **四终端最新签名 Debug 包已保数据覆装并正常启动**。已核对并安装最新源码对应的严格验签包：iOS `0df0120d…`（ZIP `80ff0566…`）覆盖 iPhone 13、iPhone 18 Pro Max、iPad (A16)，tvOS `10f3da90…`（ZIP `6a6e4f80…`）覆盖 Apple TV 4K；四端均以无参数正常启动并确认新 Bundle 路径与运行 PID，偏好对比确认 `48`/`42`/`41` 键全部保留（非运行时键零差异）及 TV `22` 键逐字节一致，13 与 iPad 启动实屏展示 DS918+ 在线。未关闭功能验收项，待在四端继续文件编辑、Plus/提醒、实体遥控及大文件播放实测。 [部署回执](../archive/handoffs/2026-12/GEMINI-2026-12-19-FOUR-DEVICE-INSTALL.md)

2026-12-19 **iPhone、iPad 文件编辑及提醒和 Plus 页面更新**。支持批量上传、新建及编辑 TXT／MD／CSV，按当前 NAS File Station 权限处理，只读限制和保存前字节冲突检查均有定向回归。提醒表单和 Plus 页面参考 iPad 既有 Claude 设计实测。iOS 和 tvOS 构建通过，13 项定向单测及 iPhone 13 与 iPad A16 各 4 项模拟器 UI 通过。待真机验收真实 NAS 权限和可售订阅的标价。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-19-FILE-TEXT-REMINDER-PLUS.md)

2026-12-19 **移动端 DSM 单文件上传与签名包**。共享目录的更多菜单接系统文件选择器，提交前确认目录，DSM 拒绝覆盖同名文件。8 项定向请求测试、iPhone 13 和 iPad A16 各 3 项模拟器 UI 通过，签名包 `6fe8c37f…` 覆盖当前两机。待移动端独占窗口保数据覆装及专用目录真实写入验收。13 的 Jellyfin 测试继续等待现有 WDA 会话释放。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-19-DSM-FILE-UPLOAD.md)

2026-12-19 **Apple TV 新版已装，DSM 文件管理第一批已编译测试**。电视 `b413b3bd…` 覆装后 DSM 在线，22 项偏好一致，实体遥控待验。iPhone 和 iPad 的 DSM 文件浏览支持新建文件夹、重命名和二次确认删除单个文件，6 项请求单测、iPhone 13 和 iPad A16 各 2 项模拟器 UI 通过，待两机用专用临时目录验收真实 DSM 写入。iPhone 13 Jellyfin 大文件和特殊格式在 DS One 窗口释放后另测。 [电视与播放窗口](../archive/handoffs/2026-12/CODEX-2026-12-19-TV-POLISH-INSTALL-AND-IPHONE13-PLAYBACK-WINDOW.md) · [文件管理](../archive/handoffs/2026-12/CODEX-2026-12-19-DSM-FILE-MANAGEMENT.md)

2026-12-19 **Apple TV 页头与子页操作精修**。电视端页头统一 56 pt 高的圆角按钮、可见图标和文案、固定焦点尺寸。连接详情把操作与状态分开，存储与媒体换用语义匹配的连接管理入口。待真机验收。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-19-TV-TOOLBAR-POLISH.md)

2026-12-19 **Apple TV 界面统一与 DSM 卡片优化**。统一功能卡三列、160 pt 高度与 24 pt 间距，重做 DSM 状态、并排刷新与诊断，以及浅暗警示文字色。Apple TV 设备 Debug 包 `67e38ab6…` 已签名，待实体遥控和电视坐距复核。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-19-TV-UI-CONSISTENCY.md)

2026-12-19 **真机日志采集收尾**。应对上轮中断留下的大日志，采集按字节、时长和退出信号收尾，只回收自有采集子进程。回执接入播放报告，本机 5 项采集及 163 项报告相关测试通过。iPhone 13 与 iPad 两台当前均有活跃 WDA 会话，验收待原窗口负责人。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-19-BOUNDED-SYSLOG-CAPTURE.md)

2026-12-19 **整理导航与播放现场工具**。两页网页夹具已完成本机烟测。Range 报告 46 项定向用例通过，并复算三条已存真机窗口。现有 iPhone 13 存档补证启动台、我的两页 16 pt 顶距。待 Muse 核现装签名包、独占窗口和网页实际历史，iPhone 18 蜂窝继续按原场景。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-19-ACCEPTANCE-PREPARATION.md)

2026-12-18 **修复网页串流弹层草稿下拉丢失**。实际呈现容器接入编辑状态，保留空白表单拖下和显式取消。iPhone 13 与 iPad A16 模拟器通过网页前后历史和草稿，iPhone 另过边缘返回。Jellyfin 三项 Range 定向用例通过，真机前跳已采到目标画面。公网 h2 重播额外等待已缩小到后续 Range 与引擎就绪之前，待服务端对照及 iPhone 18 外地蜂窝样本。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-18-JELLYFIN-RANGE-AND-NAVIGATION-FOLLOWUP.md)

2026-12-18 **导航统一**。从分组与间距检查点迁移移动端搜索、网页、媒体库和队列的关闭或取消，保留原生 push 与电视遥控焦点。模拟器 Debug 编译通过，iPhone 13、iPad A16、Apple TV 定向 UI 9/9、8/8、6/6。待 Muse 在更新窗口验证 iOS 16 与新系统的实际边缘返回、分屏、VoiceOver、网页手势和实体遥控。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-18-NAVIGATION-CONSISTENCY.md)

2026-12-18 **Jellyfin 家庭 Wi-Fi 故障调查**。现装 iPhone 13 上实证原画与 HLS 可使用不同实际回源，同进程重播首个 LAN Range 24.819 秒无响应。后续用同版重抓请求与服务端时间线，补前向定位目标画面和 iPhone 18 外地蜂窝首重播。播放源码未改。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-18-IPHONE13-JELLYFIN-FIRST-PLAY-REOPEN-SEEK.md)

2026-12-18 **我的分组与三端区块留白**。移动端四区分列，统一 16 pt 顶部、16 pt 大卡、18 pt 区块及节头留白。iPhone 13、iPad 和 Apple TV 定向 UI 3/3、5/5、4/4，iOS 单测 2/2。iOS `bdc4176e…` 与 tvOS `362f215f…` 签名构建通过，未覆装真机。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-18-SETTINGS-SPACING.md)

2026-12-18 **三端字号、功能卡与胶囊统一**。iPhone 与 iPad 共用 Dynamic Type 语义层级，Apple TV 接入独立远视字号、留白和焦点表面。iPhone 13、iPad 与 Apple TV 定向 UI 分别 3/3、8/8、7/7，iOS 单测 24/24。iOS 签名包 `734e7dfe…`、tvOS 签名包 `e830af60…` 均验签通过，待真机窗口。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-18-MOBILE-TYPOGRAPHY.md)

2026-12-18 **队列双行高度与 Apple TV 无线前台复核**。iPhone 13 复现双行 Cell 高度差 1.33 pt，编辑态按整点向上对齐内容高度。队列单测 22/22、iPhone 与 iPad 定向 UI 4/4，签名包 `b17434bf…` 待真机复验。Apple TV 真机无线激活和实屏确认，模拟器定向 4/4，实体遥控与真机起播待验。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-18-QUEUE-ROW-AND-TV-NATIVE-CAPTURE.md)

2026-12-17 **音频队列可访问性**。时长、选曲和减号各自占据行内区域，原生 Cell 与截图行边界可复核。iPhone 13 和 iPad A16 横竖屏模拟器队列 UI 4/4，队列单测 22/22，三态时长右沿 Δ 0.0 pt。签名包 `36a43d13…` 待 Muse 真机复验。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-17-QUEUE-ACCESSIBILITY.md)

2026-12-17 **修正开发工具误用 Jellyfin 网页配置**。iPhone 13 的服务清单显示 18444 对应 code-server。开发工具优先按名称识别，保留 Jellyfin 已有端口映射。修复前复现三处断言失败，修复后四项服务识别及 TLS 诊断回归通过。21:39 iOS Debug 签名包 `384a5e8c…` 已验签，待真机覆装与网页回归。18444 指纹差异仍待服务端部署记录，Apple TV 实体遥控和起播仍待独占窗口。

2026-12-17 **Navidrome 复用已登录库端点与队列编辑删除**。服务详情复用同一服务已保存登录的原端点。编辑态提供每行减号，时长三态在 iPad 横竖屏和 iPhone 13 均实测零位移。33 项单测、18 项定向 UI 和 iOS 无签名 Release 通过，交 Muse 真机核对登录态与删除。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-17-NAVIDROME-ENDPOINT-AND-QUEUE-DELETE.md)

2026-12-17 **iPad 离线回归与队列时长修正**。按实际视口修正侧栏、窄窗和滚动测试，iPad A16 原 9 个失败用例全部通过。80 项累计 78 通过、2 项需要实际 820 pt 窗口而跳过，首轮 4 个异常与复验均已留档。横屏队列时长列恢复显示。Muse 在签名包 `cc1cefd9…` 的 iPad 横竖屏和 iPhone 13 验证三态位移 0.0 pt，曲目与暂停进度保持。 [队列真机回执](../archive/handoffs/2026-12/MUSE-2026-12-17-QUEUE-EDIT-REVERIFICATION.md) [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-17-IPAD-OFFLINE-SUITE-FOLLOWUP.md)

2026-12-17 **Muse 真机复验回执已归档**。签名包 `9f9f526b…` 在 iPad A16 与 iPhone 13 保数据安装，非运行时偏好零改动，原 DSM 实际会话在线。A3/A5/A4 触控及 AX 查询通过，A1/A2 的 62 个对比度点位全过，A6 搜索返回与 A7 已复验。A6 回退条目 AX 因片架为空待补，13 Navidrome 未登录，原生 VoiceOver 实听仍待现场。iPhone 18 字形容差裁定和 USB 补采按用户窗口接续。 [Muse 回执](../archive/handoffs/2026-12/MUSE-2026-12-17-A1-A7-REVERIFICATION.md)

2026-12-17 **媒体界面 A1–A7 代码批**。侧栏保持原区堆栈，预览回程完成后切启动台；第三方许可使用原生 Back、懒加载有界段落及全文复制；存储媒体、海报网格与音频列表采用实屏校验的文字角色；Jellyfin 搜索与合成回退详情补返回及节头覆盖。旧包 iPad 两次冻结与 GPL AX 超时保留为历史失败，新包真机及原生 VoiceOver 待 Muse。 NetworkMedia 471＋4、iPhone 13 单测 970 与定向 UI 16/16、Apple TV 144＋3、双端无签名 Release 通过。iPad 全集 80 项中 70 通过、1 跳过、9 失败，A1–A7 定点与连接表单均通过。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-17-A1-A7-MEDIA-UI-CLOSEOUT.md)

2026-12-16 **完成媒体服务/连接账号节头统一、正式主题预览／媒体概览 AA 对比度收口及全端扩面回归**：更新 `LaunchpadMediaLibraryViews.swift`（4 处分组头）与 `LaunchpadConnectionViews.swift`（`connect.section.account`）至 `NastartSectionHeader40`，升级 `MineView.swift` `LaunchpadThemePreviewScreen`、`commandPreviewMeter` 与 `LaunchpadLayoutViews.swift` `MediaOverviewTile` 副标题至 `DeviceInformationStyle.note`，扩展 `NonPlaybackPolicyTests.swift` 对比度防回退守护并修复 `OfflineMediaUITests.swift` iPad 横屏大字号连接表单底栏遮挡卷动。终版 `NetworkMedia` `470+4`、`iPhone 13` `970`（`3` 跳过）＋ UI `12/12`、`iPad A16` UI `9/9`、`Apple TV` `144/144`＋`3/3` 与双端 `Release` 全部通过，交 Muse 抽检与独立现场收尾。[收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-MEDIA-HEADERS-THEME-PREVIEW-AA-CLOSEOUT.md)

2026-12-16 **同步 `iPhone 18` 真机补采并收口 Jellyfin／文件预览／AirPlay 对照连续画布与 AA 对比度**：Muse 已完成 `iPhone 18 Pro Max`（`30498f7b…`，iOS 27.3）三主题启动台对照、`16.0 pt` 外观/服务详情顶距、流光浅/暗顶栏连续性及非运行时键 `0` 改动验证（仅 iOS 27.3 行盒顶偏致字形 `18.33/18.67 pt` 超 `≤18` 边缘 `1–2 px`，权衡护住 iOS 16 `13` 零裁切保持 `-2.5 pt`）。源码同步为 `JellyfinLibraryView` / 收藏 / 搜索 / 集合 / 音乐专辑、`LocalFilePreviewScreen` 与 `AudioAirPlayComparisonScene` 补齐连续画布、内联标题及 `DeviceInformationStyle.note`（消除 `JellyfinShelfHeader` `.tertiary` 低对比计数），并将 `NonPlaybackPolicyTests` 连续画布守门扩至 `15` 份 iOS 文件与 `tvos/` 源码。应用改动后 `iPhone 13` UI `8/8` 与 `iPad A16` UI `7/7` 通过，终版后 `NastartTests` `970`（`3` 跳过 `0` 失败）、`NastartTVTests` `144/144`＋核心 `TVLaunchTests` `3/3` 与双平台 `Release` 构建均通过，转交 Muse 下次签名周期按需抽检并继续 Split View / VoiceOver / AirPlay 实声 / 实体遥控等独立现场项。[收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-JELLYFIN-CONTINUOUS-CANVAS-AND-IPHONE18-SYNC.md) · [四轮及18回执](../archive/handoffs/2026-12/MUSE-2026-12-16-TOP-SPACING-RECHECK-3.md)

2026-12-16 **登记 `(e)` 第四轮真机全项收敛（`30498f7b…`）并收口连接／许可／文件连续画布与 iPad 横屏连接横幅**：`MUSE-2026-12-16-TOP-SPACING-RECHECK-3.md` 第四轮实机验证 `iPhone 13` / `iPad A16` 五页 `Section 0` 全部达标（帧高 `30 pt`、`frame gap 16.0 pt`、行盒顶偏 `0.33–2.00 pt` `≤ 2 pt`、字形净空 `16.33–18.00 pt`、跨机差 `0.83–1.33 pt`、`AXL` `30 → 59 pt` 无裁切零叠压），`(e)` 子页顶距至此收口。此后完成 [LaunchpadConnectionViews.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)、[ThirdPartyAcknowledgementsView.swift](../../ios/Nastart/Nastart/Features/Mine/ThirdPartyAcknowledgementsView.swift) 与 [DevicesView.swift](../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 剩余页面连续画布/`NastartSectionHeader40`/`DeviceInformationStyle.note` 迁清、iPad 宽屏大字号 `inlineBottomErrorBanner` 自适配减高，及 `OfflineMediaUITests` `testAcknowledgementListNoticeAndDetailAtAccessibilitySize` 与 `swipeFormSafely(up:)` 修复。终版后 `iPhone 13`（`NastartTests` `970` 含 `3` 跳过 `0` 失败 ＋ UI `8/8`）、`iPad A16`（UI `7/7`）、`Apple TV 4K`（`144/144`＋重点 UI `3/3`；全集 `104` 项含 `44` 项旧探针失败）与双端通用 `Release` 全部通过，交 Muse 按需抽检连接横幅、许可详情、`iPhone 18` 与独立现场项。[收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-CONTINUOUS-CANVAS-AND-IPAD-CONNECT-CLOSEOUT.md) · [四轮真机回执](../archive/handoffs/2026-12/MUSE-2026-12-16-TOP-SPACING-RECHECK-3.md)

2026-12-16 **完成 `(e)` 残差 2 终项（节头行盒顶偏削减 `-2.5 pt`）与全端回归**：承接 `MUSE-2026-12-16-TOP-SPACING-RECHECK-2.md`（`d3cdeff3…` 真机已通过残差 1 `16.0 vs 16.0`、两机首节头 `30 pt`、`frame gap 16.0 pt`、跨机差 `1.0–1.5 pt` 及 `iPad AXL`），在 `AppTheme.swift` 为 `NastartSectionHeader40(isFirstSection: true)` 非大字号路径补入 `-2.5 pt` 视觉顶偏微调（保持 `16.0 pt` `frame gap` 与 `AXL/AX5` 零偏移），并补 `glyphTopOffset` 与 `AX5` 扩展高度单测。终版 `iPhone 13`（`NastartTests` `970` 含 `3` 跳过 `0` 失败＋UI `6/6`）、`iPad A16`（UI `5/5`）、`Apple TV`（`144/144`＋UI `3/3`）及双端通用 `Release` 全部通过，待 Muse 最小复验两机节头字形净空 `14–18 pt`。[顶偏收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-HEADER-GLYPH-TOP-TRIM.md) · [第二轮真机回执](../archive/handoffs/2026-12/MUSE-2026-12-16-TOP-SPACING-RECHECK-2.md)

2026-12-16 **完成 `(e)` 子页顶距双残差二轮根治、全站次级节头统一与全端回归**：针对 `MUSE-2026-12-16-TOP-SPACING-RECHECK.md`（`fa4d91a0…` 已延续通过 `(a)(b)(c)(d)(g)` 与 `13 AXL`，`13` 音频 75/101 为 390 pt 窄宽 2 行自适应折行）留存的两条 `(e)` 残差，收拢 `NastartSectionHeader40(isFirstSection: true)` `.listRowInsets`/最小行高至 `28 pt`、升级 `NastartLegacyListTopMarginBridge` KVO 与双分支至 `16 pt`，统一各列表页 `16 pt` `topMargin` 并将网络详情/证书/Agent/服务资源/开发诊断/管理服务/事项详情与提醒接入 `NastartSectionHeader40`（`OfflineMediaUITests` 增补网络与诊断首节头几何断言）。`iPhone 13`（`NastartTests` `970` 含 `3` 跳过 `0` 失败 ＋ UI `6/6`）、`iPad A16`（UI `5/5`）、`Apple TV`（`144/144` ＋ UI `3/3`）及双端通用 `Release` 全部通过，待 Muse 定点复验 `(e)`。[二轮根治交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-TOP-SPACING-CONVERGENCE-FIX.md) · [二轮真机回执](../archive/handoffs/2026-12/MUSE-2026-12-16-TOP-SPACING-RECHECK.md)

2026-12-16 **三主题同构真机主要项过验并修复子页顶距双残差**：`MUSE-2026-12-16-LAUNCHPAD-ISOMORPHISM-VERIFICATION.md` 已在真机确认三主题启动台同构、全页行高令牌、我的/主Tab/主题列表连续渐变顶栏、去假行预览、100% `AccessibilityXL` 与 iPad 侧栏；代码侧针对回执指出的 iOS 16 首卡 `35 pt` 与节头开头页 `35–50.5 pt` 跨机残差，完成 `NastartLegacyListTopMarginBridge` / `NastartLegacyListInsetPolicy` 与 `NastartSectionHeader40(isFirstSection: true)` ＋ `topMargin: 0` 修复并全端通过验证（`iPhone 13` `NastartTests` `969` 含 `3` 跳过 ＋ UI `6/6`、`iPad A16` UI `4/4` ＋独立侧栏 `1/1`、`Apple TV` `144/144`＋`3/3`、双平台 `Release`），待 Muse 覆装定点复核顶距及 18 栈列/流光对照。[顶距收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-SUBPAGE-TOP-SPACING-CLOSEOUT.md) · [真机通过回执](../archive/handoffs/2026-12/MUSE-2026-12-16-LAUNCHPAD-ISOMORPHISM-VERIFICATION.md)

2026-12-16 **三主题启动台同构、预览示例清理、我的与主题列表顶栏主题化及全站行高令牌统一落地并收口 `MUSE-2026-12-16` 发现项**：以清流（`cleanGrid`）既定首页结构为准撤销栈列／流光首页分叉，清理主题预览假媒体行（「港湾灯火」等）为一致中性示例，统一 `我的`/`启动台主题`/`主题预览`/`Plus` 连续主题导航栏消除顶部纯白断层；将全站行组件及「外观」语言/显示菜单行、主题列表嵌入按钮、分组顺序、播放器节头、`ServiceDetailView` 与隐私/帮助行全部收齐 `56/68 pt` 最小行高、`36 pt` 图标、`16/12 pt` 内边距、`64 pt` 内缩分割线与 `40 pt` 组头。终版后 `iPhone 13`（`NastartTests` `968` 含 `3` 跳过 `0` 失败、UI `13/13`）、`iPad A16`（UI `6/6`）、`Apple TV 4K`（`144/144`＋UI `3/3`）及 `iOS`/`tvOS` 通用 `Release` 全部通过，下一步交 Muse 重建最新源码签名包覆装真机并现场核验。[本批交接](../archive/handoffs/2026-12/GEMINI-2026-12-16-LAUNCHPAD-ISOMORPHISM-AND-ROW-TOKENS.md) · [真机发现基线](../archive/handoffs/2026-12/MUSE-2026-12-16-TYPOGRAPHY-SIDEBAR-VERIFICATION.md)

2026-12-15 **iPad 全局左侧栏导航迁移完成离线与跨端回归（iPhone / Apple TV 不变）**：将 iPad 四主入口迁入单一可展开/收起侧栏（宽窗 `>= 900 pt` 默认展开，收起后顶栏提供与 `< Back` 分离的独立 `sidebar.left` 入口并让正文全宽展示；窄窗默认收起、非压缩浮层展开并选中自动收回），以持久 `ZStack`＋UIKit 隐藏页 `accessibilityElementsHidden` 保留「设备→文件」滚动位置与层级返回并按扣侧栏后实际宽度自适应单双栏。终版 `iPad A16` UI `4/4`（含 10 张展开/收起/窄窗对照图）、`iPhone 13` UI `2/2`＋4 套件单测 `227`（`1` 跳过/`0` 失败）、`Apple TV` `144/144`＋UI `2/2` 与双平台 `Release` 编译均过；真机系统 Split View 拖动、原生 VoiceOver 与跨端实机抽检待 Muse。[侧栏交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-IPAD-SIDEBAR-NAVIGATION.md)

2026-12-15 **全 App 四级文字角色、卡片容器及三端界面基准对齐完成并全端回归通过**：在 `AppTheme` 与 `TVViews` 建立共享 `NastartTextRole`（移动 `17/16/16/14`、TV 十尺映射）和 `NastartNavigationRowCard`，使清流「连接摘要」（常规行标题+次级状态+次级详情入口）、「存储与媒体」与 `Devices` 基准页共享 `<= 1.0 pt` 左右外沿、圆角、内边距与细分隔线分组；同步完成事项、我的、文件胶囊、服务详情、设备状态、外观、播放器与连接子页对齐。终版 `iPhone 13`（`219` 通过/`1` 跳过）、`iPhone 18 Pro Max`（UI `5/5`）、`iPad A16`（UI `4/4`）、`Apple TV`（`147/147`）及双端通用 `Release` 全部通过，下一步交 Muse/Dot 保数据覆装四台真机并做现场验收。[收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-UNIFIED-TYPOGRAPHY-AND-CARDS.md)

2026-12-15 **开机键图标候选送审**。同色同宽的 A 共笔开机键与 B 斜切直杆已核对 24、32、60 px 实尺寸和浅深壁纸。A 在 32 px 保留完整的开机轮廓，右上内折较含蓄。B 的斜切在 60 px 更明确，32 px 容易读成直杆断开。选定轮廓后再为 iPhone／iPad 与 Apple TV 按各自比例正式导出。 [候选对照](../design/app-icon/candidates-power-button-2026-12-15/nastart-power-comparison.png)

2026-12-15 **P0／P1 Debug 真机部署**：iPhone 13／iPad A16 主程序 `2036d8cb…`、Apple TV 4K `81814714…` 保数据覆装并普通启动；iPad／电视三份偏好字节一致，iPhone 13 仅诊断日志键变化。iPhone 18 按用户指示延后。iPad 隔离连接失败留值、修复取消通过部分流程，新连取消遇系统密码提示；真实 SMB、原生读屏、真分屏和实体遥控继续待验。 [装机回执](../archive/handoffs/2026-12/MUSE-2026-12-15-CLAUDE-MOBILE-SPEC-P0-P1-DEVICE.md)

2026-12-15 **界面规范统一（P0 共享规则与两条端到端路径 + P1 交互与代表性二级页收口）离线及跨尺寸过验**：围绕 `AppTheme`、`DevicesView`、`LaunchpadConnectionViews`、`MineView` 与 `LaunchpadView` 落实四级 Dynamic Type、`secondaryInk` AA 对比度、共享 `NastartAdaptiveMenuRow`、`NastartEmptyStateCard` 单动作按钮、文件同源媒体筛选与清空恢复锚点、连接就近校验与 AX10 全宽可滚动错误条、以及外观画廊/播放器菜单与附属关闭一致语义。终版后 `iPhone 18 Pro Max`（`221` 通过/`1` 跳过/`0` 失败）、`iPhone 13`（`4/4`）、`iPad A16`（`5/5`）与通用 iOS `Release` 无签名编译通过；真机签名装机、iPad 真分屏、原生 VoiceOver、真实 NAS 与 Apple TV 后续迁移交 Muse 及下批处理。 [规范收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-CLAUDE-MOBILE-SPEC-P0-P1.md)

2026-12-15 **按「设备」页收简六图复查补漏与离线回归收口**：修复清流启动台断连／缓存回退退回旧厚卡与 `LaunchpadNASStatus` `.unavailable` 状态漏洞、统一 NAS 摘要与「存储与媒体」`16 pt` 外沿并保留 0 告警「服务分组」标题、为分组头补 `44 pt` 热区；将「事项」监测默认跳转改为只读 `TaskWatchDetailView` 并加入折叠式「自动监测说明」；修复历史圆点改由 `TaskStatusDotTone` 严重度／生命周期规则驱动并直出真实 `completedAt`；重做播放器音频选择器 `AudioOptionMenuRow`（标准左题右值／大字号二行全量不截断）与「音频规则说明」。`iPhone 13`（单测 `13/13`、UI `6/6`）、`iPad A16`（UI `5/5`）及通用 iOS `Release` 通过，未动 `DevicesView` 与真机装机，待 Muse 按清单验收。 [补漏交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-SIX-SCREENS-POLISH-CLOSEOUT.md)

2026-12-15 **iPad 820 pt 辅助字号回归复核**。字号 10 与最大字号模拟器用例覆盖定时全文、徽章启用前后按钮间距、末行关闭及重开保留选中。原故障样本与剧集编辑均已有独立真机通过记录。 [当前工作树回归与真机记录](../archive/handoffs/2026-12/CODEX-2026-12-15-IPAD-VIDEO-MORE-AX5.md)

2026-12-15 **P2 影音附属页续验**。修复移动端共用外置播放器选择器的浅色行文字，按辅助字号离线验末行与取消回程。电视浅色补 Emby／Plex 目录和详情的两级软件遥控回焦。真实授权库、实体遥控及原生读屏的现场口径见[影音交接](../archive/handoffs/2026-12/CODEX-2026-12-15-P2-EXTERNAL-PICKER-AND-TV-LIBRARY-RETURN.md)。

2026-12-15 **P2 同包续验接续修复**。三端共用视频库空态的生产与隔离预览统一用系统主前景色。iPhone 13 文件局部刷新失败横幅在内容列放不下重试时改为纵排，保留宽窗横排、原缓存列表及刷新动作。旧包真机基线、新源码模拟器量测与待 Muse 补验项见[本批交接](../archive/handoffs/2026-12/CODEX-2026-12-15-P2-EMPTY-STATE-AND-FILE-BANNER.md)。

2026-12-15 **三端界面一致性 P2（共享模板、AX10 叠压修复、全量 AA 对比度补齐与自动守门）完成并同步 Batch 3 真机验收**：`MUSE-2026-12-15-UI-CONSISTENCY-BATCH3-DEVICE.md` 已核三端签装（`170a9f66…`/`7f0065be…`）及启动台服务详情/Audio Station/AX10 开发诊断回原项；代码侧解决 `NavidromeCategoryBrowserView` 缺失 `.navigationBarTitleDisplayMode(.inline)` 引起的 `AccessibilityXL` 标题叠压分段栏问题，收敛 `nastartInlineStackedPageList()`（29 处）与 `tvContinuousInformationPage()`（12 处），升级 `91` 处 iOS 与 `44` 处 tvOS 非图标静态功能文案／只读键标签至 `DeviceInformationStyle.note` / `TVTheme.note`，并在 iOS/tvOS 单元与 UI 套件补齐 WCAG AA、源码契约、分栏阈值及几何防叠守门。终版 `iPhone 13`（UI `7/7`、7 套件单测 `311` 含 `1` 跳过）、`iPad A16`（UI `5/5`）、`Apple TV 4K`（单测 `144/144`、UI `3/3`）与双平台通用 `Debug`/`Release` 构建通过；真机 AX10 `Navidrome` 分类页、VoiceOver、Split View 与实体 Siri Remote 待现场。 [P2 交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-UI-CONSISTENCY-P2-SHARED-TEMPLATES-AND-GUARDRAILS.md)

2026-12-15 **三端界面一致性 Batch 3（影音库、音乐库与服务管理详情）落地并通过全端回归**：按 `CLAUDE-THREE-PLATFORM-P1-AUDIT.md` 将 iPhone / iPad `EmbyLibraryView`、`PlexLibraryView`、`NavidromeLibraryView`、`AudioStationLibraryView`、`LaunchpadMediaLibraryViews`、`LaunchpadDirectMediaSetupView`、`LaunchpadServiceDetailViews`、`LaunchpadLayoutViews`（媒体目录）与 `SharedPlaybackExternalPicker` 切入 `continuousCanvas: true`、`16 pt` 内联顶距与 `DeviceInformationStyle.note`；Apple TV 同步迁移 `TVEmbyView`、`TVPlexView`、`TVNavidromeView`、`TVAudioStationView`、`TVViews`、`TVNASViews`、`TVTaskViews` 至 `.tvPageTheme(continuousCanvas: true)` 与 `TVTheme.note`。终版 `iPhone 13`（UI `7/7`、单测 `212` 含 `1` 跳过）、`iPad A16`（UI `6/6`＋17 对 BEFORE/AFTER 视觉核对）、`Apple TV 4K`（UI `6/6`、`NastartTVTests` `142/142`）及双端通用 `Debug`/`Release` 构建均过；真机 VoiceOver、Split View、实体 Siri Remote 与 P2 样式防回归留待后续。 [Batch 3 交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-UI-CONSISTENCY-BATCH3-THREE-PLATFORMS.md)

2026-12-15 **三端界面一致性 Batch 2（设备与我的全部子页）落地并通过全端回归**：按 `CLAUDE-THREE-PLATFORM-P1-AUDIT.md` 排程不重复已过样板与 P0，完成 iPhone / iPad `Devices` 全设备管理子页（概览、服务资源、容器画布、套件、网络、证书、Agent）与 `Mine` 全设置子页（分组排序、播放器、隐私/钥匙串/导出、帮助主题、`开发诊断`）及 `ReminderCreateView` 的连续画布、`16 pt` 内联顶距和 `DeviceInformationStyle.note` 迁移，并补齐离线宿主 `DiagnosticLogStore` 注入；Apple TV 同步统一 `TVViews` / `TVNASViews` 设备与设置页画布、`TVTheme.note` 及帮助/隐私 Back 回焦。终版 `iPhone 13`（UI `6/6`、单测 `212` 含 `1` 跳过）、`iPad A16`（UI `5/5`）、`Apple TV 4K`（UI `5/5`、`NastartTVTests` `142/142`）及双端通用 `Debug`/`Release` 构建均过；真机 VoiceOver、Split View、实体 Siri Remote 与 Batch 3 媒体面板另列。 [Batch 2 交接](../archive/handoffs/2026-12/GEMINI-2026-12-15-UI-CONSISTENCY-BATCH2-THREE-PLATFORMS.md)

2026-12-15 **P1 三端启动台、事项与 iCloud 样板**。移动端增加容器原列表回程记录。Apple TV 连接详情承接时长和诊断，保留影音首落焦；事项和 iCloud 范围各按电视遥控路径回原位置。iPad、iPhone 和 Apple TV 的定向模拟器回归及通用 iOS／tvOS Release 通过。真实分屏、原生 VoiceOver 和实体 Siri Remote 独立待验，样板确认后继续迁移。 [A01–A18 审计](../design/CLAUDE-THREE-PLATFORM-P1-AUDIT.md) · [三端回执](../testing/results/2026-12/2026-12-15-P1-THREE-PLATFORMS.md)

2026-12-15 **P0 同包回执与 DEBUG 连接夹具修正**：Debug 主程序 `121fa2d5…` 已保数据更新三台，安装偏好逐字节一致。iPad 模拟故障通过同页报错、就地重试和取消。共享钥匙串预填仅在 DEBUG 离线夹具切断，iPhone 13 模拟器含合成凭据的定向 UI 和通用 iOS Release 构建通过。授权 NAS 样本在栈列／清流均回原条目，清流搜索词保留。列表居中恢复条目，纵坐标有变化，无需再滚找，保留现行实现。iPad 系统双 App 分屏和原生 VoiceOver 沿用该同包待现场。 [本批交接](../archive/handoffs/2026-12/CODEX-2026-12-15-P0-OFFLINE-DSM-PREFILL.md) · [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-15-P0-CONNECT-AND-FILES-DEVICE.md)

2026-12-14 **界面与导航一致性 P0（「连接 NAS／恢复连接」与「设备 → 文件 → 详情 → 返回」）落地并通过双端离线回归**：围绕 [全站体验优化总任务单](../design/CLAUDE-INSPIRED-NASTART-UX-BACKLOG.md) 完成 P0-a 与 P0-b 最小改动。P0-a 统一连接/修复命名并移出快速导入中的 Agent 配对（明确独立于 DSM 登录），引入底部安全区主按钮与行内错误卡片保留表单/凭据并支持就地重试与键盘/大字号 10 堆叠；P0-b 为 `FileBrowserView` 补齐 `FileBrowserReturnResolver` 与 `ScrollViewReader` 原项锚点/同组相邻回退、顶部安全区部分失败与回退横幅、空筛选/空搜索分流及大字号纵排，仅在 `#if DEBUG` 隔离测试参数下注入离线状态。终版后 `iPhone 13`（UI `3/3`、2 套件单测 `212` 含 `1` 跳过 `0` 失败）、`iPad A16`（UI `4/4` ＋ 7 张 AFTER 截图对比）及通用 iOS `Debug`/`Release` 均过；P1/P2 暂未开始，真机签名验证、iPad Split View 与原生 VoiceOver 交 Muse。 [P0交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-CLAUDE-P0-CONNECT-AND-FILES-RETURN.md)

2026-12-14 **界面简化开始按用户任务迁移**：首批处理移动端外观预览回程、辅助字号许可列表和未连接欢迎页。下一批聚焦连接任务分流与文件详情回原路径；容器、证书、诊断等能力保留，但降低首页权重。当前没有整站换肤或变更 NAS、门控及播放策略。 [页面与验收](../testing/UI-CONSISTENCY-MATRIX.md) · [本批交接](../archive/handoffs/2026-12/MUSE-2026-12-14-UI-CONSISTENCY-DETAILS.md)

2026-12-14 **iPad 大字号片头／片尾编辑真机通过并收口**：沿用已核签 `iPad A16` 主程序 `150ac86392a837f58cc6fcd4f49aea8fef0585632b06221a94205da35529624b`，820 pt 竖屏、系统辅助字号 10、免费「栈列」，真实 Jellyfin《国王大道》S01E02 片尾/片头编辑末行（「使用当前时间」「保存」「删除片尾标记」「删除标记」）均完整可达，关闭重开保留入口与临时保存值；测试标记已清除并复核存储键与偏好原样，系统字号 3、横屏与 Debug Plus 已恢复。无需改码，亦不重测画质、章节、字幕滚动与睡眠定时；Apple TV 实体 Siri Remote 与已授权媒体库详情两级 Back 保持独立待验，不计入本轮通过。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-IPAD-SIZE10-EPISODE-MARKERS-DEVICE.md)

2026-12-14 **iPad 820 pt 辅助字号 10 更多播放控制真机复验通过并收口**：保数据覆装签名 Debug 主程序 `150ac86392a837f58cc6fcd4f49aea8fef0585632b06221a94205da35529624b`（ZIP `961f1c57…`）、无参数启动，39 键偏好字节一致。免费栈列 Jellyfin《指环王1：护戒使者》实片暂停（820×1180 pt、字号 10）下，定时文字完整（约 `388×57 pt`）、激活「播完停止」徽章后顶栏四键（间距 12 pt）与底栏图标无挤叠、面板末行与关闭可达，关闭重开保持选中。片头／片尾另由同包真实剧集回执收口。Apple TV 实体遥控与授权库详情两级 Back 留待现场。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-IPAD-820PT-SIZE10-PLAYER-SETTINGS-DEVICE.md)

2026-12-14 **iPad 820 pt 竖屏辅助字号 10 视频更多控制排版与顶/底栏图标防护落地并离线过验**：针对 `f3429003…` 在 iPad A16 820 pt 竖屏、免费「栈列」、辅助字号 10 暂停片源时「更多播放控制」定时选项截断和顶部投屏/静音/锁屏挤叠问题，修复 `LaunchpadView.swift` 的辅助字号定时单列布局、顶栏 `fixedSize` 与降优先级片名截断、睡眠徽章缩放上限、底栏及主控固定图标字号与方向选项折行；同步扩展 `OfflineVideoAccessoryScene` 与 `OfflineMediaUITests` 字号 10 / 820 pt 双字号覆盖。终版复验：`iPad A16` 定向 UI 4/4、`iPhone 13` UI 2/2 与 3 套件单测 220 项（1 跳过、0 失败）及 iOS `Debug`/`Release` 通用编译全部通过，不改主题门控、播控语义或连接逻辑；后续 iPad 实片及剧集标记验证见上方两份真机回执。 [修复交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-IPAD-820PT-SIZE10-PLAYER-SETTINGS-FIX.md)

2026-12-14 **栈列收口三端签装并抽验**：iPhone 13／iPad A16 主程序 `f3429003…`，Apple TV `3e4954d0…`，均保数据覆装并无参数启动。移动端三主题预览、选季留存与免费流光引导通过；iPad 抽验大字号音视频附属页，发现视频更多面板定时文字截断和顶部图标挤叠。电视软件遥控首下文件、七格及 Emby／Plex 取消回焦通过；实体遥控与授权库详情另验。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-STACKED-CLOSEOUT-DEVICE.md)

2026-12-14 **栈列电视补盲、同数据主题预览与播放器附属面板**。接入 Apple TV 的 Emby／Plex、连接和播放器设置分组及原入口回焦。移动端三主题共用合成任务与剧集，补字幕、画质、章节、片头片尾及音频选项的大字号布局。已拆分事项、设备状态、播放器选项、封面和 PiP 委托，PiP 针对无控制器的模拟器保留硬件测试跳过。iOS 全量单测 962 项含 3 跳过、零失败，iPhone 13 与 iPad A16 各 8 项定向 UI 经复跑通过。NetworkMedia 470 项、Apple TV 142 项单测与 81 项离线遥控均通过。双平台通用 arm64 Debug／Release 无签名构建通过。构建证据与真机待验见 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-14-STACKED-OFFLINE-CLOSEOUT.md)。

2026-12-14 **栈列第 3/5 批移动端媒体库列表、文件列表与外置打开表单对齐收口**。将 `EmbyLibraryView`、`PlexLibraryView`、`NavidromeLibraryView`、`AudioStationLibraryView`、`FileBrowserView` 列表与 `SharedPlaybackExternalPicker` 全部切入 `.nastartStackedRoot()` / `.nastartStackedPageList()`，并修复 `AppearanceStoreInjectionTests` 在 Debug `NASTART_NO_ICLOUD` 下的测试注入。iPad A16（UI `5/5`）、iPhone 13（`328` 单测含 `1` 跳过、UI `4/4`）及通用 iOS Debug/Release 编译通过；既有 `PlaybackNextCoreTests` PiP 用例在模拟器因 `AVPictureInPictureController == nil` 失败保持单列。 [本批交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-STACKED-BATCH35-LIBRARIES-AND-EXTERNAL-PICKER.md)

2026-12-14 **栈列第 2/4 批移动端「设备／事项／我的／启动台／连接」列表与详情收口及双机回归通过**。基于 `nastartStackedPageList()` 完成 `DevicesView`、`TasksView`、`MineView` / 致谢、`LaunchpadServiceDetailViews`、`LaunchpadLayoutViews`、`LaunchpadMediaLibraryViews`、`LaunchpadDirectMediaSetupView` 与 `LaunchpadConnectionViews` 的全面对齐，收敛事项／媒体详情标题字重并修复免费栈列下 iPad 切换 Plus 误关外观分栏的问题。最终编辑后 iPhone 13（`NonPlaybackPolicyTests` `201` 含 `1` 跳过、`OfflineMediaUITests` `3/3`）、iPad A16（`OfflineMediaUITests` `2/2`）与通用 iOS Debug/Release 全部通过，不干扰 Sandbox 与现场 WINDOW。 [本批交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-STACKED-DEVICES-TASKS-MINE-BATCH24.md)

2026-12-14 **Plus 第一批三端免费栈列补验闭环，交接独立 Sandbox／CloudKit 前置核查（不动门控与商品）**。三端（`iPhone 13`、`iPad A16` `3e78f506…` 及 `Apple TV 4K` `1f19c8df…` 软件遥控）均在免费栈列完成真实 NAS 文件浏览、Jellyfin 影片详情与起播出画，Plus 第 1 批核心免费路径与门控真机验证已齐全（TV 实体 Siri Remote 与 HDMI 另验）。下一窗口聚焦独立 Sandbox 前置检查：现装 Debug 因无 CloudKit 签名且 Scheme 挂有 `Nastart.storekit` 无法结案，待核实测试账号、现有订阅商品可用态、两台 iOS 设备 CloudKit 权限与容器环境后，再验真实到期（保留设置/书签/记录）、恢复购买与测试数据跨端写读；tvOS 正式权益接入与多 NAS 槽位继续单列。 [收口与前置清单](../archive/handoffs/2026-12/GEMINI-2026-12-14-PLUS-BATCH1-CLOSEOUT-AND-SANDBOX-PREFLIGHT.md)

2026-12-14 **Plus 第一批真机验收口径对齐与后续分工收口（未改代码与商品）**。已依据 [MUSE-2026-12-14-PLUS-BATCH1-DEVICE.md](../archive/handoffs/2026-12/MUSE-2026-12-14-PLUS-BATCH1-DEVICE.md) 将端间「流光」验收表述统一为：iPhone / iPad 走**主题预览加 Plus 引导**（非弹窗，维持现行交互），Apple TV 弹「需要 Nastart Plus」；已通过的免费栈列、流光门控、`iPad` 关闭后保留 `glassDeck` 及 `TV` 关闭回退／重开恢复不再重复改门控。下一步转由 Muse 补齐免费栈列下文件／影音库至起播首帧真机证据，真实订阅到期／恢复购买与跨端同步独立验收；第 2 批启动前待产品先确认 TV 同步是否纳入 Plus 及多 NAS 槽位。 [对齐交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-PLUS-BATCH1-STACKED-FREE-AND-EXPIRY.md)

2026-12-14 **Plus 第 1 批三端装机与门控实测**。iOS ZIP `c25b0ee3…`、tvOS `e7bedb7a…`。免费栈列、流光门控、iPad 两项官方权益及关闭后流光偏好保留、电视 Debug 关闭与恢复均已分设备记证；免费文件／影音首帧未闭环，iPhone 18 未动。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-PLUS-BATCH1-DEVICE.md)

2026-12-14 **Plus 权益第一批整改（栈列开放免费 + 能力宣称收敛 + tvOS 非破坏到期回退）离线与编译验收通过**。全端（iOS / iPadOS / tvOS，含 tvOS `#else` Release 分支）已放行 `commandCenter` 给免费与过期用户；`PlusFeature` 与 `NastartPlusOverview` 移除 `unlimitedCards` / `multipleDevices` / `moreReminders` 占位词条，仅保留可验证的「流光高级外观」与「自动 iCloud 云同步」；tvOS 移除 `TVAppearanceSettings` / `TVPlusView` 强制改写 `UserDefaults` 为 `cleanGrid` 的 4 处逻辑，到期后保持 `glassDeck` 键值并渲染回退。iOS `NastartTests`（`212 executed, 1 skipped, 0 failures`）、`OfflineMediaUITests`（`4/4`）与 `NastartTVTests`（`142/142`）、`TVLaunchTests`（`3/3`）及双平台通用 Debug/Release 构建均过；tvOS iCloud StoreKit 门控与多 NAS 槽位仍留待第 2 批决策，真机复验交 Muse。 [第一批整改交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-PLUS-BATCH1-STACKED-FREE-AND-EXPIRY.md)

2026-12-14 **Apple TV「设备」页入口分工盘点与双主题回归完成（仅补全 UI 测试，未改产品 UI）**。评估「资源概览 / 服务资源 / 容器 / 套件」内容、动作与遥控步数，确认 `TVDeviceOverview` 与服务发现无职能重叠，且保留「服务资源」（跨类联合搜索及 `openDockerServiceDirectory` 验收，避免把证书与安全推高到 5 步）、「容器」（4 步直达 + 栈列双栏）与「套件」（5 步直达）各自价值更高，故不做纯视觉改动。`TVLaunchTests` 覆盖清流深色与栈列顶栏首下落「文件」及进出文件/网络/资源概览/容器/套件后 Back 回原卡（留存 4 张截图），`NastartTVTests` `142/142`、`TVLaunchTests` `13/13` 与通用 `tvOS` Debug/Release 均过；现装 `45573ae6…` 不重装，「我的」双主题实体遥控及未闭项待 Muse 现场复验。 [盘点交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-TV-DEVICES-ENTRY-DIVISION-AUDIT.md)

2026-12-14 **Apple TV「我的」重组已保数据装机**。签名 Debug ZIP `45573ae6…`，tvOS 27.2 无参数启动，22 键偏好字节一致。清流深色与栈列的实体遥控回焦、取消断开和真实待办待现场。 [装机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-TV-SETTINGS-DEVICE.md)

2026-12-14 **Apple TV 四区细审与 iPhone Duo 兼容评估**。「我的」重排为影音与显示、连接与同步、账户与支持。播放器设置移除仅用于状态卡的重复服务发现，连接管理显示已保存影音授权并统一提供 NAS 断开确认。设备保留已验首下及快捷入口，后续比较服务资源与容器／套件的实际遥控步数。Duo 优先验证内外屏、搜索键盘和折叠时的播放连续性，本机缺兼容 iOS 运行时。当前 SDK 对应的 2027 年 4 月商店截图要求已记入发布准备。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-14-TV-SETTINGS-AND-IPHONE-DUO-REVIEW.md)

2026-12-14 **Apple TV 续播回焦修复已保数据装机**。签名 Debug ZIP `0e4aa960…`，tvOS 27.2 普通启动、22 键偏好字节一致，清流深色首页见两条真实续播。待实体遥控核原卡以及自然移除时的相邻回焦。 [装机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-TV-LAUNCHPAD-FOCUS-FALLBACK-DEVICE.md)

2026-12-14 **Apple TV 启动台动态回焦**。记住续播横排及影视／音乐列的原有顺序，原卡消失后先保留最近的同组旧卡。离线已复现并修复续播更新后落到新插入卡片的问题。实体遥控与自然续播列表变化仍待 Muse 的实机回执。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-14-TV-LAUNCHPAD-FOCUS-FALLBACK.md)

2026-12-14 **Apple TV 影音优先启动台已保数据更新**。签名 Debug ZIP `0d93dd6a…`，tvOS 27.2 无参数启动，22 键偏好字节一致。清流深色实屏见两条真实 Jellyfin 继续观看及影视／音乐入口；实体遥控续播与回焦、启动台设置、网络诊断导出待验。 [装机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-TV-MEDIA-FIRST-LAUNCHPAD-DEVICE.md)

2026-12-14 **Apple TV 启动台简化与影音聚焦**。首屏保留简洁的 NAS 状态，接入当前 Jellyfin 账号的继续观看和已授权影视／音乐入口。显示偏好、服务目录、资源指标及连接诊断分别从启动台设置或设备页进入。140 项单测、10 项离线遥控 UI 与通用 tvOS Debug／Release 编译通过。实体遥控与授权库现场验证交 Muse。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-14-TV-MEDIA-FIRST-LAUNCHPAD.md)

2026-12-14 **AirPlay 切换采样修复候选已验签，等待装机与实声对照**。完整工作树重建的 iOS Debug ZIP `0bc6a309…`、主程序 `f5e89a03…` 已确认包含 `AudioAirPlayDiagnostics.swift`。iPhone 13 为基线，原故障 iPhone 18 Pro Max 单独核验。待 Muse 三轮录音与同窗日志回传后，区分切换瞬态、持续杂音与采样缺失，再判断是否需要改动缓冲或采样率。 [签名回执](../archive/handoffs/2026-12/MUSE-2026-12-14-AIRPLAY-AUDIO-CHECKPOINTS-SIGNING.md)

2026-12-14 **音频 AirPlay 修复发送端采样与真实路由切换的关联**。同一端点的类别或路由配置通知会保留切换编号及原定 1 秒／30 秒采样。换到另一接收端或停播后，旧采样失效。修复前已离线重现，修复后 iPhone 13 模拟器 13 项单测与 1 项 A/B UI 通过，iOS 通用 Debug／Release 编译通过。真机接收端实声仍待 Muse 独立采集。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-14-AIRPLAY-AUDIO-CHECKPOINTS.md)

2026-12-14 **Apple TV「设备」首步下移真机通过（软件遥控）**。签名 Debug ZIP `4648ebfb…` 保数据覆装，无参数启动，22 键偏好文件字节一致。清流深色下，顶栏「设备」一次 Down 到「文件」，文件／网络／容器 Back 各回原卡。首下焦点收口。实体 Siri Remote 待验，待办为空，等现有真实同步条目出现再验详情 Back 回原行。播放器与连接管理沿用上一包软件遥控预验，AirPlay 另开窗口。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-TV-DEVICES-FIRST-DOWN-DEVICE.md)

2026-12-14 **Apple TV「设备」首步下移修复与离线回归**。针对上一包顶栏首步落「网络」的问题，`TVDevicesView` 为「媒体与网络」首排绑定 `mediaFocusScope`，并以 `.prefersDefaultFocus` 优先聚焦「文件」。新增完整顶栏路径回归后，`NastartTVTests` `138/138`、`TVLaunchTests` `13/13` 与通用 tvOS Debug／Release 编译通过。 [修复交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-TV-DEVICES-TAB-FIRST-DOWN-FIX.md)

2026-12-14 **Apple TV 去运维真机已保数据装机，软件遥控预验**。签名 Debug ZIP `3e274765…`、主程序 `5fa32d6b…`；偏好字节一致。设备七格、容器/播放器/连接服务回焦和事项切签实屏通过；顶栏下移实际落网络，待办无样本，实体 Siri Remote 未测。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-TV-DEOPS-FOCUS-DEVICE.md)

2026-12-14 **Apple TV 去运维精简与遥控焦点恢复完成离线验证（未改源码共享包或播控）**。在 `TVNASViews` 收敛 `TVPlayerSettingsView` 空白外置播放器占位、`TVDevicesView` 重复「重新发现」与 `.agent`（将「媒体与网络」提至首排）及 `TVTasksView` 遥控新建入口（「关注」转为可聚焦组合只读监测列表），并在设置／连接／设备／事项补齐 `.focusSection()` 与 `@FocusState` 回焦。`NastartTVTests` `138/138`、`TVLaunchTests` `12/12` 及通用 `tvOS` Debug／Release 编译均过，待 Muse 重签真机用实体 Siri Remote 复核；启动台首页低保真重组方案仍待确认后单独落地。 [本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-TV-DEOPS-FOCUS-OPTIMIZATION.md)

2026-12-14 **音频 AirPlay 新候选已验签，iPhone 13 排为对照基线**。含最新栈列音乐集合；ZIP `471f0d6f…`、主程序 `1fdd7756…`。原故障机是暂不在家的 iPhone 18 Pro Max；MacBook 仍静音，未确认独立近距录音，暂未覆装或发声。 [复检回执](../archive/handoffs/2026-12/MUSE-2026-12-14-AIRPLAY-AUDIO-REFRESHED-PREFLIGHT.md)

2026-12-14 **栈列第 3 批扩面：音乐媒体库歌单／艺术家／集合详情完成双端迁移与离线回归**。iOS/iPadOS `NavidromeArtistDetailView`、`NavidromePlaylistDetailView` 与 `AudioStationTrackCollectionView`（非专辑路径）接入 `NastartStackedPage`，tvOS `TVNavidromePlaylistView`、`TVNavidromeArtistView` 与 `TVAudioStationCollectionPage` 统一 `TVAlbumDetailSplitContainer`／栈列回焦并修复网格 `.focusSection()`；iPhone `5/5`、iPad `5/5`、`NastartTests` `301`（`1` 跳过）、`NastartTVTests` `138/138`、`TVLaunchTests` `6/6` 与双端通用 Debug／Release 编译全部通过，待 Muse 同批复核（`cleanGrid`/`glassDeck` 与播控不变；TV 启动台与其余 Tab 去运维精简方案已提交待确认）。 [本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-STACKED-MUSIC-COLLECTIONS-BATCH3.md)

2026-12-14 **音频 AirPlay 真机候选签名已核，实声待采**。当前工作树 arm64 Debug 签名 ZIP `644949c8…`、主程序 `89492012…`；iPhone 13 既有 USB 配对可用，待确认原故障手机。MacBook 处于静音、无已确认独立近距录音输入，未覆装、未发声，不判修复。 [预检回执](../archive/handoffs/2026-12/MUSE-2026-12-14-AIRPLAY-AUDIO-DEVICE-PREFLIGHT.md)

2026-12-14 **移动音频 AirPlay 会话、VLC 输出诊断加固与 A/B 候选完成离线验证**。常规 VLC 音频路径移除 `.playback` 下显式 `.allowAirPlay`，独立记录 `setCategory`/`setActive` 与 `playbackGeneration` 对齐的 iPhone 会话及 VLC 输出，修复 `AudioVLCOutputTap.detach()` 停播改 `library.loggers` 触发的 `libvlc` ABBA 死锁，120 秒合成本地 AAC 对照页同时支持启动参数与「诊断日志」内进入；`NetworkMediaTests` `470+4`、`NastartTests` 音频与策略 `301`（`1` 跳过）、音频 UI `4/4` 及通用 iOS Debug／Release 编译均过，待 Muse 真机核对 MacBook 切换瞬间、30 秒实声及一条授权网络原始流，视频 PX-17 独立。 [收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-AIRPLAY-AUDIO-STATIC-DIAGNOSTICS-AND-AB.md) · [前轮交接](../archive/handoffs/2026-12/CODEX-2026-12-14-AIRPLAY-AUDIO-OUTPUT-AB.md)

2026-12-14 **Apple TV 启动台信息架构评审**。低保真健康与连接异常首屏已出，首页以继续观看和可直入的影视／音乐库为主。纳入来源资格、单一异常重试、遥控步数与返回路由。评审确认后实施。 [两张草图与规则](../design/APPLE-TV-LAUNCHPAD-MEDIA-FIRST-REVIEW.md)

2026-12-14 **AirPlay 音频杂音源码初排**。iPhone→MacBook 用户报告杂音，发现 `.playback` 显式带 `.allowAirPlay` 与公开契约不符且异常被静默，待 iPhone/MacBook 同源 VLC／AVPlayer 实声对照。视频 PX-17 独立，不据此判回归。 [排查交接](../archive/handoffs/2026-12/MUSE-2026-12-14-AIRPLAY-AUDIO-STATIC-TRIAGE.md)

2026-12-14 **电视单集焦点框真机通过**。同一台 Apple TV 4K（tvOS 27.2）保数据签装 Debug `09bad7d9…`；真实 36 集季的第 2／3 集橙框完整包含标题与封面，Mac 软件遥控进第 2 集后两级返回通过。已恢复原清流主题；实体 Siri Remote 单独待验。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-TV-STACKED-EPISODE-FOCUS-ROW-DEVICE.md)

2026-12-14 **电视单集焦点框行尺寸**。36 集隔离夹具受限提议复现真机 96.33 pt 窄行与内容溢出，栈列单集按钮改按内容高度测量。修正后同条件 36 行 198 pt，焦点框／内容边界、第 2／3 集切换、两级返回和 tvOS 通用 Debug 通过。真实设备的上游约束来源及新包实屏留 Muse。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-14-TV-STACKED-EPISODE-FOCUS-ROW.md)

2026-12-14 **iPhone Debug 同步**。iPhone 13／iPhone 18 Pro Max 均已用同一签名 Debug 保数据覆盖并普通启动；iPhone 18 原 DSM 域名与端口不变。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-IPHONE-DEBUG-SYNC.md)

2026-12-14 **电视剧真机布局日志与指纹抽查**。Apple TV 与 iPad 保数据更新。电视第 2／3 集旧裁切未复现，两级回焦通过，但聚焦框穿字；实机按钮高 96.33 pt、标签高 150 pt，已取同窗几何与实屏。电视展示及 iPad 实际复制白名单通过；实体遥控仍待现场。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-FINGERPRINT-TV-SERIES-PLUS-DEVICE.md)

2026-12-14 **指纹二次收口、电视剧集候选与 Plus 体验**。指纹对展示和复制统一输出受控字段，Docker 内部识别与请求沿原规则。电视单集候选改成只裁圆角背景并加可选矩形证据，实际标题裁切进新包复核。新增同机同数据主题对照及 Plus 评审，「编排」作为显示名候选，先验证预览、启动台卡片管理与跨设备同步的日常价值。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-14-FINGERPRINT-TV-SERIES-PLUS-REVIEW.md) · [Plus 评审](../design/PLUS-EXPERIENCE-REVIEW.md)

2026-12-14 **栈列剧集两项真机复验**。iPad A16／Apple TV 已保数据签装。iPad 同页字号 3→10→3 实时切栏并保留第 2 季，返回锚定原海报；系统窄窗 375／左平铺 585 pt 已取证。电视软件遥控两级回焦通过，第 2、3 集标题上缘仍裁切；实体遥控、双 App Split View 和原生旁白保留待验。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-SERIES-DYNAMIC-TYPE-AND-TV-CLIPPING-DEVICE.md)

2026-12-14 **剧集详情实时动态字号即时收栏与 Apple TV 27.2 单集标题裁切修复完成本地回归**。移除 `LibraryPosterWall` 与 `SeriesViews` `.navigationDestination` 的 `dynamicTypeSize` 冻结覆写并接入 `UIContentSizeCategory` 实时监听，保障 iPad 已打开详情页字号 `3→10→3` 即时单双栏切换、选中季保持与海报墙返回锚点恢复；同时在 `MediaEpisodeRow`（tvOS）增加垂直保护留白与行距消除单集标题上缘裁切风险（海报墙回焦、播控、已过指纹与签名边界未改）。`NetworkMediaTests`（`MediaPresentationTests` `8/8`、`ServiceWebUIProberTests` `7/7`）、iPad UI `4/4`、iPhone UI `3/3`、tvOS UI `2/2`＋`138/138` 与双端通用 Debug／Release 均过，待 Muse 真机复验。 [修复交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-SERIES-DYNAMIC-TYPE-AND-TV-CLIPPING-FIX.md)

2026-12-13 **容器指纹收紧、战列／事项视觉修正与栈列剧集详情第三批完成本地回归**。收紧 `ServiceWebUIProber` 允许清单（展示／复制一致剔除 Docker Compose 宿主机路径、摘要与未验证标签，保留内部识别）；核明 iPhone 18 仍驻留旧包 `1f1f59a4…`、未含前两批改动；修复 iOS「事项」分段与空态粗体、启动台 `MetricProgressBar` 压扁及 3 列挤压，并拉开战列分组／画布辨识度；完成 `NetworkSeriesPage`／`NetworkSeasonPage`／`LibraryPosterWall`（`commandStyle`）iPhone 窄屏、iPad 宽窄窗与 tvOS 焦点恢复迁移（清流、流光、海报墙与播控不动）。`ServiceWebUIProberTests` `7/7`、iPhone UI `7/7`、iPad UI `6/6`、iOS 定向单测 `214`（1 跳过）、tvOS `138/138`＋UI `3/3` 与双端通用 Debug/Release 均过，待 Muse 含 iPhone 18 重签保数据实机验收。 [本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-13-FINGERPRINT-STACKED-UI-AND-SERIES-BATCH3.md) 四台已保数据签装；复制与电视指纹通过。iPad 大字号已开页不即时收栏、TV 单集标题裁切待修；实体遥控／Split View／读屏仍待验。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-14-FINGERPRINT-STACKED-UI-AND-SERIES-BATCH3-DEVICE.md)

2026-12-13 **栈列第二批先接容器管理**。电视启动台分类重分配标题、计数和勾选宽度，深色模拟器已验「收藏」单行。容器目录及详情在 iPhone 窄屏、iPad 宽窗、电视左右切栏与两级返回通过定向模拟器回归。双端通用 Debug 编译通过。首批 iPhone 13 窄屏真机证据沿用，iPad 真窄窗、辅助大字号、原生 VoiceOver 和实体遥控待 Muse。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-13-STACKED-CONTAINERS-AND-TV-CATEGORY.md) 三台已保数据签装；iPhone 容器返回、TV 单行和软件遥控往返已取证。TV 实体遥控及 iPad 独立窗口待验。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-13-STACKED-CONTAINERS-AND-TV-CATEGORY-DEVICE.md)

2026-12-13 **栈列全 App 布局首批**。方向已确认，四根页与设备文件、音乐专辑、外观主题三条路径接入布局。移动端按可用窗宽逐级进入或分栏，电视模拟器已证左右切栏和返回原控件。剩余媒体对象、设备管理、表单及播放器附属面板按批次迁移。 [首批交接](../archive/handoffs/2026-12/CODEX-2026-12-13-STACKED-APP-LAYOUT-BATCH-1.md) · [评审与迁移顺序](../design/STACKED-APP-LAYOUT-REVIEW.md) iPhone 13／iPad／Apple TV 已保数据签装。窄屏首轮通过；真实 iPad 窗口、原生读屏及实体遥控仍待现场。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-13-STACKED-APP-LAYOUT-BATCH-1-DEVICE.md)

2026-12-13 **Apple TV 启动台主题与 Audio Station 大库目录**。已连接启动台按有效主题使用栈列分栏或清流／流光网格，NAS 状态同行、运行时长次行。四类音乐目录按实际页长继续加载并保留已加载列表。通用 tvOS Debug、iOS Release、20 项共享客户端测试及 5 项 tvOS 定向通过。Plus 权益、实体遥控和授权真实库分别按真机交接核对。 [主题交接](../archive/handoffs/2026-12/CODEX-2026-12-13-TV-STACKED-LAUNCHPAD-PARITY.md) · [分页交接](../archive/handoffs/2026-12/CODEX-2026-12-13-TV-AUDIO-STATION-CATALOG-PAGING.md)

2026-12-13 **Apple TV DSM 同批状态和诊断导出**。Debug `3404adb0…` 的实体 Siri Remote 已证中央确认后展开 `F01-E26A`。逐行导航和七阶段 JSON 回读由 Mac Device Hub 窗口取得。原超时根因保持待查，自然出现同批系统信息超时且共享成功时再核顶部提示和文件入口。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-13-TV-DSM-DIAGNOSTICS-DEVICE.md) · [离线交接](../archive/handoffs/2026-12/CODEX-2026-12-13-TV-DSM-DIAGNOSTICS-LIST-EXPORT.md)

2026-12-13 **File Station 投射播放与 Apple TV DSM 状态**。海报墙接当前账户版本化分段读取，电视按当前全刷的两条核心结果区分超时、目录可达、会话失效和未确认可达，四个 iOS 根标题改常规字重。39 项播放及 22 项 DSM 定向通过，双端 Debug 编译与验签完成。18 保数据装机及原端点已核，电视 4016 仍阻塞安装和现场采集。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-13-FILE-STATION-PLAYBACK-AND-TV-DSM-STATUS.md) · [电视排查回执](../archive/handoffs/2026-12/MUSE-2026-12-13-TV-DSM-TIMEOUT-TRIAGE.md)

2026-12-13 **Emby 移动端长剧选集分页**。隔离夹具 15 项客户端和 4 项目录策略结果沿用，无签名 iOS Release 与 tvOS Debug 产物的三项哈希复核一致。两台真机仍为旧签名 Debug `5c41b4d6…`，未签装或实播分页候选，目前无新缺陷证据。后页实屏与跨页下一集依赖独立授权长剧。 [真机预检](../archive/handoffs/2026-12/MUSE-2026-12-13-IOS-EMBY-EPISODE-PAGING-PREFLIGHT.md) · [离线交接](../archive/handoffs/2026-12/CODEX-2026-12-13-IOS-EMBY-EPISODE-PAGING.md)

2026-12-13 **音乐详情搜索真机子项**。iPhone 13／iPad A16 保数据更新同源签名 Debug `5c41b4d6…`。Audio Station 简繁查询、iPad 无匹配及清空恢复原顺序通过。Navidrome／Subsonic 已过离线筛选和播放回调，真机仍需独立授权库验证三类页面、续播及被筛掉的相邻曲。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-13-IOS-MUSIC-COLLECTION-SEARCH-DEVICE.md) · [离线交接](../archive/handoffs/2026-12/CODEX-2026-12-13-IOS-MUSIC-COLLECTION-SEARCH.md)

2026-12-13 **Apple TV Emby 部署前阻塞**。读取现装 App 身份报 CoreDevice 4016，本轮仅核无签名 tvOS Debug 双哈希。电视离线回归沿用，真实 Emby 在既有链路及独立双账号授权窗口就绪后用实体遥控验证。 [真机前置核对](../archive/handoffs/2026-12/MUSE-2026-12-13-TV-EMBY-PREFLIGHT.md) · [离线交接](../archive/handoffs/2026-12/CODEX-2026-12-13-TV-EMBY-FAVORITES-AND-WATCHED.md)

2026-12-13 **栈列文字入口真机复验与 Plex 分页接续**。iPhone 13／iPad 保数据更新签名 Debug `5b6a8226…`，入口浅暗及真实窄窗辅助大字号通过。原生 VoiceOver 与 Plex 跨页实播仍待现场。Apple TV 在读取现装身份时遇 CoreDevice 4016，属于部署预检阻塞。iPhone 18 本窗未更新，保留原配对及 DSM 域名＋显式端口。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-13-ATTENTION-LINK-AND-PLEX-PAGING-DEVICE.md)

2026-12-13 **栈列资源配色真机复验**。同源签名 Debug `1f1f59a4…` 已保数据覆装三台 iOS 装置。iPhone 13 浅暗首页及预览、iPad 真实前台窄窗和大字号通过；18 保持原配对与 DSM 域名＋端口，资源卡对照与原生 VoiceOver 待现场。筛选和分组恢复沿用上一包证据。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-13-STACKED-RESOURCE-PALETTE-DEVICE.md)

2026-12-13 **整行卡片及导航子页宽度**。iOS 整行侧边距和导航子页查验已接统一布局。手机 16 pt、iPad 按可用窗宽并保留上限。补验兜底媒体库、连接表单、主题预览及行内对齐。List/Form 兼容分支在模拟器查实，iOS 16 真机、系统分屏与未覆盖子页见逐页矩阵。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-13-PAGE-WIDTH-AUDIT.md)

2026-12-13 **四端同步更新**。本批将 iPhone 18 和 Apple TV 纳入同源 Debug 更新。版本实证与保数据覆装交 Muse，电视功能与亮屏分窗。 [构建与逐台接续](../archive/handoffs/2026-12/CODEX-2026-12-13-FOUR-DEVICE-BUILD-SYNC.md)

2026-12-13 **Emby 下拉刷新与四根页布局**。旧下拉任务中途取消已复现，新的会话任务能完成 43 秒夹具回读。正常 NAS 状态收口、四 Tab 对齐及栈列宽窄布局分两批。双端模拟器及无签名 Release 验证完毕，iOS 16 实机、系统分屏、VoiceOver 和真实 Emby 验收保持开放。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-13-EMBY-REFRESH-AND-LAUNCHPAD-ROOTS.md)

2026-12-12 **iOS Emby 收藏及观看状态推进**。收藏由服务端过滤分页，电影／单集详情接已看与未看，剧集目录接收藏。确认后同步继续观看与本地书签。Emby 定向 11 项及 iPad 夹具界面回归通过，真实服务、账号重开回读和下拉刷新对照待 Muse。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-12-EMBY-FAVORITES-AND-WATCH-STATE.md)

2026-12-12 **设备文件 AVPlayer 画中画子项已验收**。iPhone 13 沿用签名 Debug `b01c18eac…`，从 DSM 文件普通续播 S19，4G `F280DE0C` 命中验证匹配的 Jellyfin HLS，AVPlayer 实屏、系统暂停／继续、两态回原文件和独立关闭均通过，`BA2E60F6` 回读 223.486 秒并出画。原 Wi-Fi 已恢复，自有调试已停止。Jellyfin 与系统 Home 命令沿用，实体手势、HDR／Dolby、字幕、实声仍分窗。 [本轮真机回执](../archive/handoffs/2026-12/MUSE-2026-12-12-PIP-DSM-FILE-AV-DEVICE.md) · [前轮真机回执](../archive/handoffs/2026-12/MUSE-2026-12-12-PX05-PX07-PIP-DEVICE.md)

2026-12-12 **PX-14 iPad KSPlayer 片末停止、重播和手动下一集通过**。Jellyfin《国王大道》`E2022C11` 由定时器在自然 EOF 停于 3317.346 秒。一次播放的 `seekGeneration=3` 回 0 秒成功并采到实际片头，手动下一集出画。1.59–2.12 秒为截图采样范围。 [Muse 真机回执](../archive/handoffs/2026-12/MUSE-2026-12-12-PX14-KS-EOF-REPLAY-DEVICE.md)

2026-12-12 **PX-17 路线与签装候选已核对**。当前非文档构建输入与留档签名 Debug 一致，设备现装身份在开窗核对。DSM 已有 MP4 原画候选，编码与准备仍待核。Jellyfin 合格原片及同一接收器实声、实屏与暂停断开继续待现场。 [现场前核对](../archive/handoffs/2026-12/CODEX-2026-12-12-PX17-AIRPLAY-WINDOW-PREFLIGHT.md)

2026-12-12 **PX-14 移动端片尾标记已完成本地验证**。按本集保存片尾及可选彩蛋，自动跳过默认关闭。修正全屏播放器用过期场景状态判断前台的问题。iPad 模拟器已验暂停跳到彩蛋、重开与删除，以及主动定位进片尾留在原集、连续播放越过片尾起点才换集。iOS 无签名 Release 通过，真实彩蛋落点、自动下一集与末集待真机。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-12-PX14-CREDITS-MARKERS.md)

2026-12-12 **PX-13 Jellyfin 双端真机子项通过**。同签 Debug `a3115d2e…` 在 KSPlayer 原画验证冷开场非零标记、播放／暂停跳过及意图保持、编辑回读删除、本集优先、同季继承、跨季隔离。两端验收标记已清空。Emby、Plex、不同账号和无季号节目仍待验。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-12-PX13-INTRO-MARKERS-DEVICE.md) · [实现与本地回归](../archive/handoffs/2026-12/CODEX-2026-12-12-PX13-INTRO-MARKERS.md)

2026-12-12 **PX-11 本地导入的两条真机路线通过**。同签 Debug `f6b4efd4…` 验证 iPhone 13 KSPlayer 原画 UTF-8 SRT 和 iPad 固定 12 Mbps AVPlayer/localHLS UTF-16 LE BOM WebVTT。自制测试台词均验证出字、Off、同集重开重选、相邻集隔离、取消与坏文件保护。iPad 重开走 Auto／KSPlayer，仍可重选同一 WebVTT。字幕偏移、暂停定位、服务器烧录、原片外置 SRT 与活动 PGS 仍分窗。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-12-PX11-LOCAL-SUBTITLE-DEVICE.md)

2026-12-11 **PX-02 S19 原画远跳正例已验**。同签 Debug `2710c6f7…` 在 iPad 与 iPhone 13 的播放和暂停中共四次成功定位，均出目标画面并保持输入状态，正常退出后重开详情的读回与对应 stopped 位置一致。自然定位失败和物理实声继续待验。失败时钟与状态已有本地回归，真机仅收自然失败证据。PX-01 同版 S01 继续等待两入口可读片源。 [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-11-PX02-FAILED-SEEK-CLOCK-DEVICE.md) · [本地实现与回归](../archive/handoffs/2026-12/CODEX-2026-12-11-PX02-FAILED-SEEK-CLOCK.md)

2026-12-11 **PX-01 前台有缓冲恢复计数真机通过**。iPhone 13／iPad 已在同签 Debug `daf6d687…` 保数据覆装并普通启动。iPad 固定 12 Mbps 暂停 13.450 秒后，缓冲 51.786→51.760 秒，`stallCount` 保持 1，恢复画面继续推进。此前两路前台有缓存的长暂停和原画并播证据沿用。S01 双入口继续等可读同版片源，备用路线、物理实声、冷缓存和后台恢复仍待。 [真机复验](../archive/handoffs/2026-12/MUSE-2026-12-11-PX01-BUFFERED-RESUME-DEVICE-RETEST.md) · [前批实测](../archive/handoffs/2026-12/MUSE-2026-12-11-PX01-DEVICE-STARTUP-AND-PAUSE.md)

2026-12-11 **iPad PX-12 选集重开与双请求真机通过**。新签 `b7fab678…` 的独立坐标窗录得 0.821 秒 `keepOpen`、S02E03 `replaces`、尝试 3 `abandoned`、仅尝试 4 提交 `B10EB681`。批量触控窗只收到菜单关闭，作为工具输入记录。现有实现保留。真人输入窗 `BCD08220` 已确认固定档实屏与自动隐藏。手持单击未确认且同 trace 无显隐动作，VoiceOver 未执行。下一现场独立取两项证据。约 0.42 秒真机未证，历史 `153E8DA4` 对时仍开放。TV `7af960a2…` 等亮屏。 [Muse 真机回执](../archive/handoffs/2026-12/MUSE-2026-12-11-IPAD-PX12-REOPEN-DEVICE-RETEST.md) · [重开修复](../archive/handoffs/2026-12/CODEX-2026-12-11-IPAD-PX12-EPISODE-REOPEN.md) · [真人输入窗口](../archive/handoffs/2026-12/MUSE-2026-12-11-IPAD-PX12-HUMAN-INPUT-WINDOW.md)

2026-12-10 **PX-03 原画锁顶真机复验通过，Apple TV DSM 批次诊断待新包装机**。iPhone 13 Debug `7ab2f7cf…` 证实二次回落至 12 Mbps 后原画锁生效，独立窗口证实显式 Off 保持和回 Auto 后短窗 AX 可用。待补授权外置 SRT、PGS 活动台词实屏、PX-12 非默认偏好及竞态、PX-15 真实来源章节及首帧。Apple TV 后续进度见上方。[真机回执](../archive/handoffs/2026-12/MUSE-2026-12-09-PX03-ORIGINAL-LOCK-DEVICE-RETEST.md) · [复验清单](../archive/handoffs/2026-12/CODEX-2026-12-10-PX03-RECEIPT-AND-TV-FOLLOWUP.md)

2026-12-09 **依据 [MUSE-2026-12-09-PX03-PX12-PX15-DEVICE-RECEIPT.md](../archive/handoffs/2026-12/MUSE-2026-12-09-PX03-PX12-PX15-DEVICE-RECEIPT.md) 登记四端阶段成果并修复 `PX-03` 双脉冲防回荡原画锁顶失效（不延长冷却或放宽门槛，保留 DSM／证书／现有配对）**：① **已证能力**：`iPhone 13`（`aceda106…`）通过 `1 Mbps` 三小段复合入账＋原画恢复、PGS 源轨 2 保持与 `original → auto`；`iPad A16`（`aceda106…`）通过 `PX-12` 同季断点／跨季从头与 `PX-15` 隔离 MKV 章节。② **防回荡修正**：针对 `E5705BC8（Original）→ 7DE588F9（12 Mbps）→ 8D6EC0BC（Original）` 在请求 `recordDownshiftActivity(currentCeiling: nil)` 清空 `lastCommittedUpshift` 致丢锁的问题，于 [PlaybackPlanningPolicy.swift](../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift) 与 [GreenfieldVideoPlayerView.swift](../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 保留请求窗口直至 fallback 提交完成锁顶、增设 `originalRecoveryLockedAfterDownshift` 并在 `upgradeTarget` 拦截 `.original` 目标，补齐 [PlaybackNextCoreTests.swift](../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift) 真实时序回归；`iPhone 13` 五套件 `608`（1 跳过，`0` 失败）、`NastartTVTests` `129/129` 与双端通用 `Release` 构建均过；晚间真机结果与剩余项见上方最新记录。[本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-09-PX03-ANTI-PING-PONG-ORIGINAL-LOCK.md)

2026-12-09 **完成 tvOS DSM 启动台批次隔离、分阶段连接／首字节／总时长、脱敏错误码与核心先上线去争用修复（不放宽 `10s`/`6s` 超时、未动真机、未改 NAS／账号／端点／证书）**：定位 `storage_info 3636 ms [ok]` 与新轮 `6002 ms [timeout]` 混排（无批次边界＋仅更新 `storage_catalog`）及 `system_info 18290 ms`／`directory_shares 18289 ms` 的可能争用路径（`discoverServices` `t = 0` 共用 `TVDSMTransport.session` 连接池，待结合真机分段计时确认）。已在 [TVDSMClient.swift](../../tvos/NastartTV/Sources/TVDSMClient.swift) 与 [TVNASViews.swift](../../tvos/NastartTV/Sources/TVNASViews.swift) 落地 `TVDSMDashboardCoordinator`（`Fxx`/`Rxx`/`Dxx` 批次栅栏、晚到丢弃、旧值批号与失败胶囊、核心先上线后发可选／探测及 `.ephemeral` WebUI 探测会话）、`TVDSMTaskMetricsDelegate`（`connectMs`/`ttfbMs`/`durationMs`）与 `sanitizedErrorCode(for:)`；[TVClientTests.swift](../../tvos/NastartTV/Tests/TVClientTests.swift) 新增单测并通过 `NastartTVTests` `129/129`（`0` 失败）与 `tvOS Release` 通用构建；待 Muse 装机复验 Apple TV 4K 真机全刷／独立重试与分段耗时。[本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-09-TV-DSM-BATCH-DIAGNOSTICS.md)

2026-12-09 **完成 `PX-12`（播放器内部选季、选集）与 `PX-15`（视频章节显示与跳转）双端实现与离线／模拟／`Release` 编译验证（未动真机；`iPhone 18` 已带回家中）**：在 [PlaybackChapterAndEpisodePolicy.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/PlaybackChapterAndEpisodePolicy.swift)、[EmbyClient.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/EmbyClient.swift)、[PlexClient.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/PlexClient.swift)、[PlaybackPlanningPolicy.swift](../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift)、[LaunchpadPlaybackCore.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)、[GreenfieldKSPlayerRenderer.swift](../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift)、[GreenfieldVideoPlayerView.swift](../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)、[LaunchpadView.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[EmbyLibraryStore.swift](../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryStore.swift)、[PlexStore.swift](../../ios/Nastart/Nastart/Features/Launchpad/PlexStore.swift) 与 tvOS（`TVModels` / `TVJellyfinClient` / `TVPlaybackSession` / `TVNASViews` / `TVUnifiedPlayback` / `TVViews` / `TVEmbyView` / `TVPlexView`）接入实际章节解析/异步加载/高亮跳转与多季连点防串源选集；`NetworkMediaTests` `455`（6 跳过）+ `4/4`、iPhone 13 五套件 `607`（1 跳过，`0` 失败）、`NastartTVTests` `127/127` 与双端通用 `Release` 构建均过；待 Muse 重签装包联测。[本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-09-PX12-PX15-EPISODES-AND-CHAPTERS.md)

2026-12-09 **完成 `PX-03` 手动切档字幕保持、KSPlayer AX 节流与 `1 Mbps`／双脉冲调试路径（依据 [MUSE-2026-12-09-PX03-QUALITY-AND-BUFFER-DEVICE-RETEST.md](../archive/handoffs/2026-12/MUSE-2026-12-09-PX03-QUALITY-AND-BUFFER-DEVICE-RETEST.md)，保留 `33a6a083…` 已过自动升档／缓冲释放／固定 12 Mbps 限速隔离，零放宽门槛与证书、暂不动 `iPhone 18`）**：修通 [PlaybackPlanningPolicy.swift](../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift) `Change.quality(..., Tracks?)`、[GreenfieldKSPlayerRenderer.swift](../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift) `connectControls()` 预种 `sourceRuntimeTracks` 与 ~2 Hz 时钟节流＋`.accessibilityHidden(true)`、[GreenfieldVideoPlayerView.swift](../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) `applyingSourceTrackRuntimePreferences` 保护及 [LaunchpadView.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 面板布局与 `NASTART_TEST_DOWNSHIFT_TARGET_BPS`／[DevicesView.swift](../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 双脉冲调试开关。最终编辑后 iPhone 13 五套件 `606`（1 跳过，`0` 失败）、`NastartTVTests` `126/126` 与双端通用 `Release` 通过；待 Muse 重签覆装 `iPhone 13` 复验启用字幕保持、同会话 `original → auto`、`1 Mbps` 累计入账与 `120s` 双脉冲防回荡。[本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-09-PX03-SUBTITLE-PRESERVATION-WDA-AND-DUAL-PULSE.md)

2026-12-09 **完成 `PX-03` 逐门槛诊断、AVPlayer 交接后缓冲上限释放与 Greenfield 清晰度固定档入口恢复（依据 [MUSE-2026-12-09-PX03-HLS-CAPACITY-DEVICE-RETEST.md](../archive/handoffs/2026-12/MUSE-2026-12-09-PX03-HLS-CAPACITY-DEVICE-RETEST.md)，零放宽门槛，暂不动 `iPhone 18`）**：查清 `70E5E366` `42.3 Mbps` 选到 `12 Mbps`（`min(currentCeiling - 1, safeCapacity)` 下探规则）与 `77A30E73` `159s` 内缓冲屡破 `5s` 根因（`avRetainsHandoffBuffer` 阻止 `.playing` 将 `preferredForwardBufferDuration = 3` 释放为 `0`），并在 [PlaybackPlanningPolicy.swift](../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift)、[GreenfieldVideoPlayerView.swift](../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 与 [LaunchpadView.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 完成逐门槛诊断（冷却/新鲜度/段边界与缓冲/候选选择/持续健康）、`.playing` 后释放 `preferredForwardBufferDuration = 0`、以及 KSPlayer/AVPlayer 双分支固定档 `qualityChange` 恢复。最终编辑后 iPhone 13 五套件 `605`（1 跳过，`0` 失败）、`NastartTVTests` `126/126` 与双端通用 `Release` 通过；待 Muse 重签覆装 `iPhone 13` 复验升档、`1 Mbps` 小段累计、固定档、音字幕保持与防回荡。[本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-09-PX03-GATE-DIAGNOSTICS-BUFFER-RELEASE-AND-QUALITY-UI.md)

2026-12-09 **完成 PX-03 `localHLS` 媒体段吞吐入账、资源/缓存区分及跨 Trace 关联代码修正与离线验证（未放宽升档门槛，真机待 Muse 重签覆装复验）**：依据 [MUSE-2026-12-09-PX03-REAL-HLS-DOWNSHIFT-AND-RECOVERY.md](../archive/handoffs/2026-12/MUSE-2026-12-09-PX03-REAL-HLS-DOWNSHIFT-AND-RECOVERY.md)，`a1a43a65…` 在 `584710D5 → 7311D7F3` 降档恢复后 `22` 次 HTTP `200` `hlsRole=segment` 传输（`498,952–584,492 B` / `96–185 ms`）被 `PlaybackRecentThroughputStore.record` 单次传输 `>= 1 MiB` & `>= 0.25 s` 门槛过滤。现不放宽该门槛与升档策略，于 [PlaybackPlanningPolicy.swift](../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift) 与 [DevicesView.swift](../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 补充 `recordHLSSegment(...)`（按同 `traceID` 仅累计合法 HTTP `2xx` 非回环/非 `localCache`/非 Debug 限速媒体段的主动传输字节与时长并在达 `>= 2` 段、`>= 1 MiB`、`>= 0.25 s` 后记为 `routeLowerBound` 复合样本）、`Estimate.latestEvidenceUptime`、`AVPlayer` 无 `bufferTargetSeconds` 时 `>= 5.0 s` 缓冲检查及 `httpResourceFetchType`/`throughputOutcome` 分类日志；于 [LaunchpadPlaybackCore.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)、[LaunchpadView.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 与 [GreenfieldVideoPlayerView.swift](../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 贯通 `parentPlaybackTraceID`、`fromTraceID`、`toTraceID`。最终编辑后 iPhone 13 指定 5 套件 `604` 测（1 跳过，`0` 失败）、`NastartTVTests` `126/126` 与双端通用 `Release` 构建均过；真机升档落地、音字幕保持、固定档隔离、波动防回荡、TV 队列、真实 SMB 重解析点及音频现场项继续待 Muse。[本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-09-PX03-HLS-THROUGHPUT-AND-TRACE-LINKAGE.md)

2026-12-09 **三端新包部署（`a1a43a65…` / `7078b07e…`）、SMB loopback `7/7` 及 PX-03 iPhone 13 受控入片阻塞已同步至 [PLAYBACK-FUNCTION-MATRIX.md](../testing/PLAYBACK-FUNCTION-MATRIX.md) 与 [AUDIO-ACCEPTANCE-MATRIX.md](../testing/AUDIO-ACCEPTANCE-MATRIX.md)（未改源码，不判 PX-03 回归或改策略）**：依据 [MUSE-2026-12-09-TV-VIDEO-QUEUE-PX03-SMB-DEVICE-DEPLOYMENT.md](../archive/handoffs/2026-12/MUSE-2026-12-09-TV-VIDEO-QUEUE-PX03-SMB-DEVICE-DEPLOYMENT.md)，`iPhone 13` 与 `iPad A16` 已保数据更新至 Debug `a1a43a65…` 并普通启动（`44/35` 键一致），`Apple TV 4K` 已升至 Debug `7078b07e…` 并普通启动确认启动台（`22` 键一致、`TVOut` 亮屏未确认），`iPhone 18 Pro Max` 按用户指示延后且保持配对（候选 `2f893998…` 待装）。临时 Python 环境完成 SMB `7/7`（含 3 MB 跨范围比对，不关闭真实 `symlink`/`junction`）；iPhone 13 `PX-03` 普通启动可达 Jellyfin《冰与火之歌S01》S1E1《凛冬将至》，两次 `2.4 Mbps` 限速窗卡于搜索框未进片起播，已恢复无参数普通启动；下一轮先稳定入片后再录同一 `traceID` 真实 HLS 降档→恢复驻留/健康窗→升档请求与落地事件，TV 实体遥控四来源队列/片尾/HDMI、音频实声及 Navidrome 跨端继续待 Muse。[同步交接](../archive/handoffs/2026-12/GEMINI-2026-12-09-TV-VIDEO-QUEUE-PX03-SMB-DEPLOY-SYNC.md)

2026-12-09 **Apple TV 视频／剧集队列、iOS PX-03 自适应升档、及 SMB 越根中间路径防护已完成编码、双端模拟／离线回归与通用 `Release` 编译（未动真机）**：① [TVUnifiedPlayback.swift](../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift)、[TVPlaybackSession.swift](../../tvos/NastartTV/Sources/TVPlaybackSession.swift)、[TVViews.swift](../../tvos/NastartTV/Sources/TVViews.swift)、[TVJellyfinClient.swift](../../tvos/NastartTV/Sources/TVJellyfinClient.swift)、[TVNASViews.swift](../../tvos/NastartTV/Sources/TVNASViews.swift)、[TVEmbyView.swift](../../tvos/NastartTV/Sources/TVEmbyView.swift) 与 [TVPlexView.swift](../../tvos/NastartTV/Sources/TVPlexView.swift) 打通 tvOS 多来源视频／剧集队列（上一项／下一项／3 秒重播规则／列表选集／单集及列表循环／随机／睡眠定时片尾拦截），单视频焦点保持不变；② [PlaybackPlanningPolicy.swift](../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift)、[LaunchpadPlaybackCore.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)、[LaunchpadView.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 与 [GreenfieldVideoPlayerView.swift](../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 落地 `PX-03` 播放中自动升档／原画恢复与 `120s` 防 ping-pong 封顶（新增 `diagnostics.jellyfin.playback_upshifted` 中英文键）；③ [SMBConnection.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SMBConnection.swift) 与 [SMBLibrarySource.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SMBLibrarySource.swift) 引入 `SMBPathPolicy` 实现逐级中间祖先目录 `SMB2_FILE_OPEN_REPARSE_POINT` 校验、中毒目录项拦截与 `creation_time` 防换包核验；④ 最终代码后实跑 `NetworkMediaTests` `455`（6 跳过，0 失败）、`NastartTVTests` `126/126` + `TVLaunchTests` 4/4、iPhone 13 `NastartTests` `603`（1 跳过，0 失败）与 iOS/tvOS 通用 `Release` 构建均过；真机验证（TV 剧集连播、PX-03 限速恢复、SMB 真实挂载及既有音频现场待验）交 Muse 按重签包执行。[本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-09-TV-VIDEO-QUEUE-PX03-AND-SMB-CONFINEMENT.md)

2026-12-08 **iPhone 18 Pro Max（`9b37c013…` / ZIP `fb2393f2…`）与 iPhone 13（`70a4515d…`）/ Apple TV（`8c1a751d…`）第 3 批收口构建部署回执同步至 [AUDIO-ACCEPTANCE-MATRIX.md](../testing/AUDIO-ACCEPTANCE-MATRIX.md)（未改源码，仅记部署，不关闭休眠定时、实声或 Navidrome 双向联测待验项）**：依据 [MUSE-2026-12-08-IPHONE18-SLEEP-TIMER-BUILD-SYNC.md](../archive/handoffs/2026-12/MUSE-2026-12-08-IPHONE18-SLEEP-TIMER-BUILD-SYNC.md) 与 [MUSE-2026-12-08-TV-ALBUM-AND-SLEEP-TIMER-DEPLOYMENT.md](../archive/handoffs/2026-12/MUSE-2026-12-08-TV-ALBUM-AND-SLEEP-TIMER-DEPLOYMENT.md)，用户确认 USB 配对且安装前系统相机正常后，iPhone 18 于 `22:27:09` 保数据覆装同源码 Debug `9b37c013…` 并 `22:27:10` 无参数启动成功（`42` 键整文件字节一致，原 DSM 域名与显式端口保持；安装未开远控/采屏、安装后相机未复验、未测媒体实际路线）；Apple TV `8c1a751d…`（`22` 键一致、`TVOut backlight off`）与 iPhone 13 `70a4515d…`（`44/45` 键一致）同步列明，iPad 维持 `b7307389…`。休眠定时新包回调日志与物理静音、独立近距实声/断连/来电/VoiceOver、TV 双栏专辑实体遥控及 Navidrome 双向联测继续待 Muse 现场取证；CarPlay 禁用、TV Release 维持 CloudKit 门槛。[部署同步交接](../archive/handoffs/2026-12/GEMINI-2026-12-08-IPHONE18-SLEEP-TIMER-DEPLOY-SYNC.md)

2026-12-08 **统一音频第 3 批收口代码优化（双端休眠定时专用回调日志 + tvOS 真实双栏专辑详情页）已完成开发与离线/模拟器/Release 全验证并同步 [AUDIO-ACCEPTANCE-MATRIX.md](../testing/AUDIO-ACCEPTANCE-MATRIX.md)（未动真机，对应 [设计方案](../design/AUDIO_UNIFIED_PLAYER_AND_IA_REDESIGN.md) 第 3 批收口巩固）**：① iOS `AudioPlaybackSession.pauseForSleepTimer` 新增 `diagnostics.media.audio_sleep_timer_pause`（含中英文本地化）与 `generation`/`pausedBySleepTimer`/`speakerAudio=manualRecordingRequired`，tvOS `TVAudioPlaybackSession.pauseForSleepTimer` 新增 `event=sleepTimerPause gen=...`（未改播停或定时策略）；② tvOS 落地 `TVAudioPlaybackHost.activeSourceSongID` / `dismissalCount`、`TVAudioHostObserver`、`TVAlbumDetailSplitContainer` 与结构稳定的 `TVAlbumTrackRowContent`（将 `01..N` 编号、胶囊「在播」、心形与聚焦框分离，防止队列切歌覆盖期间失焦），升级 Audio Station 与 Navidrome 专辑详情为生产级双栏并覆盖 `14` 首长列表滚动、长标题截断、`playAll ↔ track(0)` 左右移动与 Back 焦点恢复；③ 最终代码后实跑 `NetworkMediaTests` `454`（6 跳过、0 失败）、iPhone 13 `NastartTests` `96/96`、`NastartTVTests` `123/123`、`NastartTVUITests` `11/11`（`6/6` + `5/5`）及双端通用 `Release` 构建均过；④ 既有真机包（TV `6d74cd99…`、13/iPad `b7307389…`、18 `98fd6e99…`）早于本轮修改，待 Muse 按需重签更新后补测定时回调日志与新版 TV 双栏专辑详情，其余独立实声、Navidrome 跨端与逐图负对照继续按既定顺序推进；CarPlay 禁用、TV Release 维持 CloudKit 门槛。[本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-08-TV-ALBUM-DETAIL-AND-SLEEP-TIMER-LOGS.md)

2026-12-08 **Apple TV Debug `6d74cd99…` 部署回执同步至 [AUDIO-ACCEPTANCE-MATRIX.md](../testing/AUDIO-ACCEPTANCE-MATRIX.md)（四端源码现已全部对齐，未改代码，未标 Home/Back 实声/遥控焦点/停播策略已验）**：依据 [MUSE-2026-12-08-TV-DUAL-ROUTE-DEBUG-DEPLOYMENT.md](../archive/handoffs/2026-12/MUSE-2026-12-08-TV-DUAL-ROUTE-DEBUG-DEPLOYMENT.md)，`Apple TV 4K`（`tvOS 27.2 / 24K122`）已保数据覆装同源 Debug `6d74cd99…`（ZIP `65eac4a9…` / dylib `b08da0f3…`，描述文件至 `12-14 10:06:33`），无参数启动见 `3840×2160` 启动台且 DSM 在线，`22` 键偏好整文件字节一致；`iPhone 13` / `iPad A16`（`b7307389…`）与 `iPhone 18`（`98fd6e99…`）未重签且 `iPhone 18` 保持 Device Hub 取消配对（不重配不采屏）。后续 Navidrome 双向写入/测试星标可用手机本机手动操作配合 iPad 联测，4 首仅 1 图须逐图核验，独立近距实声、断连、来电、VoiceOver 与 TV 实体遥控/Home-Back 30 秒实声继续由 Muse 现场补证；CarPlay 禁用、TV Release 维持 CloudKit 门槛。[TV 部署同步](../archive/handoffs/2026-12/GEMINI-2026-12-08-TV-DUAL-ROUTE-DEPLOY-SYNC.md)

2026-12-08 **iPhone 18 同源对齐 Debug `98fd6e99…` 与四端版本核对同步至 [AUDIO-ACCEPTANCE-MATRIX.md](../testing/AUDIO-ACCEPTANCE-MATRIX.md)（暂不改源码，保留三台 iOS 同源态解锁跨端联测）**：依据 [MUSE-2026-12-08-IPHONE18-SIGNED-UPDATE-AND-DEVICE-VERSION-CHECK.md](../archive/handoffs/2026-12/MUSE-2026-12-08-IPHONE18-SIGNED-UPDATE-AND-DEVICE-VERSION-CHECK.md)，`iPhone 18 Pro Max` 已取得覆盖三台 iOS 至 **12-15 18:57:45** 之新描述文件并保数据覆装同源 Debug `98fd6e99…`（ZIP `ee8f1808…`，换签嵌入框架绕过自动包 `10002` / FBS Security，第 2 条新安装路径与无参数启动进程存在，`42` 键整文件一致，原 DSM 域名与显式端口保留，本窗跳过录音），功能源码与 `iPhone 13` / `iPad A16`（`b7307389…`）一致，可直接开展 **iPhone 18 ↔ iPad Navidrome 双向写入/测试星标跨端正例**、`4 首仅 1 张有效图` 逐图负对照及独立近距实声；`Apple TV 4K`（`b1ef3039…`）早于 tvOS 双口径路由日志改动，测试前需先更新同源包。CarPlay 禁用、TV Release 维持 CloudKit 门槛。[对齐与下一步](../archive/handoffs/2026-12/GEMINI-2026-12-08-IPHONE18-UPDATE-AND-NEXT-STEP.md)

2026-12-08 **iOS 新描述文件部署回执已同步至 [AUDIO-ACCEPTANCE-MATRIX.md](../testing/AUDIO-ACCEPTANCE-MATRIX.md)（未改源码，不把任何现场项标通过）**：依据 [MUSE-2026-12-08-IOS-PROFILE-RENEWAL-AND-AUDIO-PREFLIGHT.md](../archive/handoffs/2026-12/MUSE-2026-12-08-IOS-PROFILE-RENEWAL-AND-AUDIO-PREFLIGHT.md)，同源 Debug `b7307389…`（ZIP `ecf9d8c5…`，新描述文件有效至 **12 月 14 日 10:29:16**，覆盖 iPhone 13 与 iPad A16、**不覆盖 iPhone 18**）已保数据覆装并无参数启动 iPhone 13（`45` 键偏好 plist 三方字节一致）与 iPad A16（`35` 键偏好 plist 三方字节一致）；iPhone 18 不可达、保留原配对及原 DSM 域名/端口，TV 沿用 `b1ef3039…`。明确 iPhone 13 当前 Navidrome 仅弹通用「打开媒体串流」（联测双向写入/星标须第二个原生授权窗口）及 4 首仅 1 张有效图负对照须逐图证明、不沿用旧缺陷；独立近距实声、定时静音、断连、来电与 TV 实体遥控继续由 Muse 验，不改已过项与播停策略。[部署回执同步](../archive/handoffs/2026-12/GEMINI-2026-12-08-IOS-PROFILE-RENEWAL-DEPLOY-SYNC.md)

2026-12-08 **iPad A16 USB 触控恢复与 Navidrome 测试歌单跨端读取已同步至 [AUDIO-ACCEPTANCE-MATRIX.md](../testing/AUDIO-ACCEPTANCE-MATRIX.md)（未改源码，不重做已过项）**：依据 [MUSE-2026-12-08-IPAD-USB-NAVIDROME-CROSS-DEVICE-RECEIPT.md](../archive/handoffs/2026-12/MUSE-2026-12-08-IPAD-USB-NAVIDROME-CROSS-DEVICE-RECEIPT.md)，iPad A16（`iPadOS 26.6 / 23G71`）恢复 USB 触控并保数据覆装同源 Debug `ecd83583…`（`35` 偏好键整文件字节一致），在原生 Navidrome 读到 iPhone 18 所建 `Muse Nav UAT 1208 0602`（`4 首`、`10:39`、`2×2` 封面，详情「曲目（4）」）。**只关闭歌单跨端读取**，不关闭双向写入/实时刷新、服务端星标跨端同步（iPad「我喜欢」仅见 `0 首 · 服务端` 空态读取）及任何现场音频实声项；下一轮继续独立近距实声、TV 实体遥控与真人 VoiceOver，不改正式歌单/评分/端点/证书或播停策略。[同步记录](../archive/handoffs/2026-12/GEMINI-2026-12-08-IPAD-NAVIDROME-CROSS-READ-SYNC.md)

2026-12-08 **AirPlay 路由状态真机回执拆分登记与双口径 `AVAudioSession` 路由观测补强已完成（未改 AS 拼图/重选、未改播停策略、未动真机）**：依据 [MUSE-2026-12-08-AUDIO-PHYSICAL-ROUTE-AND-TIMER-RECEIPT.md](../archive/handoffs/2026-12/MUSE-2026-12-08-AUDIO-PHYSICAL-ROUTE-AND-TIMER-RECEIPT.md) 更新 [AUDIO-ACCEPTANCE-MATRIX.md](../testing/AUDIO-ACCEPTANCE-MATRIX.md)：① iPhone 13（Debug `afee8683…`）通过 `generation=5` `Speaker → AirPlay`（`06:36:02`）与暂停态 `AirPlay → iPhone` 回切（`06:37:01–06:37:13`，三屏维持 `01:46／「播放」`），**仅关路由与播放状态**；48s Mac 内建麦采样因 `macOS 输出为静音` 且信号无可确认曲音/播停声学差异，外放 ≥30s、零漏音、耳机/蓝牙断连、来电恢复（缺该代次 `audio_interruption`）与物理扬声器出声继续待验；② 15 分钟休眠定时（`06:37:40` 开启、`06:38:13` 确认，预计 `~06:52:40`）记为「已启动待到点回执」；③ 查明回切 `fromRoutes=Speaker` 为 `AVAudioSessionRouteChangePreviousRouteKey` 通知即时前路由语义所致，已在 `AudioSessionObservability` 与双端播放会话补入 `AudioRouteObservationTracker` 区分 `notificationPreviousRoutes` 与 `lastObservedRoutes`（不改播停策略），并通过 `NetworkMediaTests` `454`（6 跳过）、iPhone 13 `74/74`、`NastartTVTests` `122/122` 及双端 `Release` 构建（0 失败）。iPad USB、Navidrome 跨端、播客续播（无授权样本）、TV 实体遥控与真人 VoiceOver 待 Muse；CarPlay 禁用、TV Release 要求有效 CloudKit 描述文件。[同步交接](../archive/handoffs/2026-12/GEMINI-2026-12-08-AIRPLAY-ROUTE-DIAGNOSTICS-AND-MATRIX-SYNC.md)

2026-12-08 **真机回执 [MUSE-2026-12-08-PLAYLIST-COLLAGE-AND-RECENT-RESELECT-DEVICE-RECEIPT.md](../archive/handoffs/2026-12/MUSE-2026-12-08-PLAYLIST-COLLAGE-AND-RECENT-RESELECT-DEVICE-RECEIPT.md) 已同步至 [AUDIO-ACCEPTANCE-MATRIX.md](../testing/AUDIO-ACCEPTANCE-MATRIX.md)（未动代码，不重改已过修复）**：① iPhone 13（Debug `afee8683…`）实证 Audio Station `Muse UAT 1208 0445` 首页与列表进详情前后均为 2×2 四图（`4` 候选、`3` 首缺 `album_artist`、`4` 有效图，「共享歌曲」`0` 首占位），以及普通歌停在 `00:05` 经「最近播放」重选回 `00:00`、无弹窗、主控与迷你条均显「暂停」并自动推进时钟（仅关界面与时钟，不关物理实声与播客续播）；② iPhone 18（`afee8683…`）实证 Navidrome `Muse Nav UAT 1208 0602` 本端新建、4 首刷新及四图通过，跨端同步待验；③ Apple TV 4K 已装 Debug `b1ef3039…`（无 `4016`）；后续持续按 `playbackGeneration` 留脱敏诊断，Route/Interruption、TV 实声、iPad USB 触控与真人 VoiceOver 交 Muse，CarPlay 禁用、TV Release 继续要求有效 CloudKit 描述文件。

2026-12-08 **Audio Station 歌单 2×2 拼图校验修复与最近播放重选起播修正已完成并登记真机测试单回执（未覆装真机）**：① [真机回执](../archive/handoffs/2026-12/MUSE-2026-12-08-AUDIO-FAVORITES-PLAYLIST-DEVICE-RECEIPT.md) 证实 iPhone 13（`d69010ba…`）Audio Station 本机收藏/全部播放/空态、`Muse UAT 1208 0445` 个人测试单新建/去重与「共享歌曲 0 首」、停于 `00:05` 普通歌重选回 `00:00` 无续播提示，以及 iPhone 18 Navidrome 服务端收藏 0→1→0；同时暴露该测试单 4 专辑只显 1 图及重选快照按钮停在「播放」。② 新增 `AudioStationPlaylist.extractPlaylistArtworkCandidates` 与 `AudioStationStore.ensurePlaylistArtworkResolved`（保留 `coverAlbum` 原边界，逐格按同源 `getcover`/`getsongcover`/`playedSongArtwork`/唯一匹配专辑验证并去重，修复 `size: 48` 子格错配与并发预取早退，绝不跨专辑猜图或以曲目数充数）。③ [AudioPlaybackSession.showsPauseControl](../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) 同步主/迷您播放器缓冲起播状态并放宽 `scheduleStartupPlayRetry`，确定普通歌重选即起播（播客保持续播）。④ 实跑 `NetworkMediaTests` `454`（6 跳过）、iPhone 13 `73/73` + UI `7/7`、iPad UI `4/4`、`NastartTVTests` `122/122` 及双端 `Release` 构建全过（`0` 失败），真机复测交 Muse（CarPlay 禁、TV Release 保持 CloudKit Profile 边界）。[修正交接](../archive/handoffs/2026-12/GEMINI-2026-12-08-PLAYLIST-COLLAGE-AND-RECENT-RESELECT-FIX.md)

2026-12-08 **音频验收表维护、全端「我喜欢／＋新建并加入歌单／拼图／轻量最近播放」、路由与中断可观测日志、以及第 4 批 CarPlay 权限门槛准备已完成开发与双端全回归（未覆装真机）**：① 新增 [AUDIO-ACCEPTANCE-MATRIX.md](../testing/AUDIO-ACCEPTANCE-MATRIX.md) 按「已通过 / 已实现但缺真机证据 / 未实现」维护音频基线；② 全端落地顶层「我喜欢」（AS 本机收藏 / Navidrome `getStarred2`/`star`/`unstar`）与「＋ 新建歌单并加入」（失败保留歌单 ID 仅重试加歌、只读与切账号守卫）、2×2 专辑拼图与轻量「最近播放」（[AudioRecentPlaybackStore](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioRecentPlaybackStore.swift)，普通歌不存/强制断点，大字号下 `AudioHomeQuickAccessGrid` 保首屏真实专辑可见）；③ [AudioSessionObservability](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioSessionObservability.swift) 与双端播放会话分离记录 `routeChangeNotification`（拔耳机/断蓝牙立即用户暂停防漏音）、`interruptionNotification` 恢复守卫与后台状态；④ 第 4 批 [CarPlayAudioSupport.swift](../../ios/Nastart/Nastart/Playback/CarPlay/CarPlayAudioSupport.swift) 完成最近/喜欢/歌单薄目录与 `CarPlayEntitlementGate` 四道门槛检查（Apple 授权、App ID、Profile、`Info.plist`/编译开关），确认现包 `Info.plist`/`.entitlements` 不伪造支持；⑤ `NetworkMediaTests` `453`（6 跳过）、iPhone 13 `55/55` + `6/6` UI、iPad `4/4` UI、`NastartTVTests` `122/122` + `11/11` UI 与双端 `Release` 构建全过（0 失败），真机交付 Muse 按各自窗口核实。[本批交接](../archive/handoffs/2026-12/GEMINI-2026-12-08-AUDIO-FAVORITES-PLAYLIST-CARPLAY-PREP.md)

2026-12-07 **Apple TV 后台音频放行、左图右词静态舞台与等高三区底栏、TV 专辑详情草图、iOS 顶部队列/纯净底栏、以及 DSM/音播分层诊断已完成编码与双端模拟/Release 验证（未覆装真机）**：① [Info.plist](../../tvos/NastartTV/Info.plist) 新增 `UIBackgroundModes: audio`（实查通用 `Release` 包 `Info.plist` 已写入）；`KSOptions.allowsBackgroundPlayback`、`KSPlayerLayer.shouldPauseOnBackground` 与 `TVAudioPlaybackSession.shouldResumeAfterInterruption` 仅放行专用音频实例后台播并守卫中断不偷播，视频默认行为不变。② [AudioPlayerView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) 将紧凑端队列移至顶栏（大字号折为图标），底栏精简为主控与随机/循环并保留 iPad 横屏侧栏与旋转；[TVAudioPlayerView.swift](../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) 与 [TVNavidromeView.swift](../../tvos/NastartTV/Sources/TVNavidromeView.swift) 默认呈现左完整封面右直出歌词静态舞台（暂退满屏粒子），进度条独立一行、三区按钮外置焦点标签保持中心 `midY` 等高、对 Audio Station（本机）/Navidrome（服务同步）放直达心形并彻底隐藏无支持来源的假心形，另附 `1920x1080` `TVAlbumDetailSketchView` 专辑详情草图。③ [TVDSMClient.swift](../../tvos/NastartTV/Sources/TVDSMClient.swift) 与 [TVNASViews.swift](../../tvos/NastartTV/Sources/TVNASViews.swift) 拆清 `session_restore`、`system_info`、`utilization`、`storage_*` 与服务发现耗时，核心系统信息到达即结束阻塞转圈，并发拉取可选指标（`6s` 超时）并配独立重试按钮（注记 `4016` 为调试链路）；[MEPlayerItem.swift](../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/MEPlayer/MEPlayerItem.swift) 增补首个非空音频帧 `audioFirstPCMRendered` 及双端 `playbackGeneration` 阶段耗时（未改动音频缓冲策略）。④ `NastartTVTests` `120/120`、`NastartTVUITests` `11/11`、iPhone `NastartTests` `921` 执行（2 设备环境跳过，`0` 失败）+ `OfflineMediaUITests` `9/9`、iPad A16 `4/4` 与双端通用 `Release` 构建全通过；Apple TV 后台连续 >=30 秒扬声器出声、实体遥控、VoiceOver、iPad 旋转与真机 DSM 阶段日志由 Muse 接手。[本批交接](../archive/handoffs/2026-12/GEMINI-2026-12-07-TV-AUDIO-FOLLOWUP-AND-DSM-HARDENING.md)

2026-12-07 **4 台真机阶段回执已登记，且已修补 iPhone 18 辅助大字号 Audio Station 首页搜索提示被「专辑漫游」挤占截断的问题（未再覆装真机）**：[真机回执](../archive/handoffs/2026-12/MUSE-2026-12-07-AUDIO-HOME-AND-TV-STAGE-DEVICE-RECEIPT.md)确认 4 台设备已完成保数据更新，两部 iPhone 通过新版首页顺序与《夜曲》双向滑/短拖/播停意图/队列返回及快捷 AirPlay 列表，TV 录得 4K 单帧 `00:43`。本轮在 [AudioArtworkAppearance.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioArtworkAppearance.swift)、[AudioStationLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift) 与 [NavidromeLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift) 调整 `AudioHomeSearchRow`：辅助字号或 `< 340pt` 窄屏下搜索独占整行（`lineLimit(2)` + 弹性高度）并把「专辑漫游」迁入「发现」头部（`AudioHomeRoamButton`）及顶栏「⋯」菜单，普通字号维持紧凑并排；同步堆叠文件夹「按目录直读」与放宽两行专辑/歌单标题，未改播放引擎/Seek/TLS/NAS 数据。实跑 iPhone 13 `NastartTests` `103/103` + `OfflineMediaUITests` `14/14`、iPhone 18 Pro Max 模拟器 `2/2` 全过；tvOS 既有 `NastartTVTests` `115/115` + `NastartTVUITests` `11/11` 未改动保持。两部 iPhone VoiceOver、iPad 新版触控与旋转、Apple TV 实体 Siri Remote/低清无图/微粒停振/减少动态效果/近距出声、自然私网→4G、原生 Navidrome 与长无损/冷门真样本继续待 Muse 真机补验。[本批交接](../archive/handoffs/2026-12/GEMINI-2026-12-07-AUDIO-HOME-AND-TV-STAGE-OVERHAUL.md)

2026-12-07 **第 3C 批 TLS 请求关联与真实锁屏真机通过登记；iPhone 18 Pro Max 恢复连通升为下一独立签装窗口优先项**：[第 3C 批 TLS/锁屏回执](../archive/handoffs/2026-12/MUSE-2026-12-07-BATCH-03C-TLS-CORRELATION-DEVICE-RECEIPT.md)确认 iPhone 13（`iOS 16.3.1 (20D67)`，签名主程序 `669f6910ed71aa6648a268646b8fdbede72c0194a6900c2a2f4b85d60d7e344d`）实测通过：`dsmClient` `pin_mismatch`（`B228F6B3`/`37AC63FA`/`D7974A48`）与《夜曲》`mediaProbe`/`206`（`C54C38ED`，`tlsCallback=notObserved`，`reason=noChallengeFromURLSession`）均实现 8 位请求 ID 对齐且未放宽证书策略；真实锁屏亮屏上屏《夜曲》、周杰伦及封面并可解锁恢复。不重复测试 iPad 队列/输出、全曲库、3B 规格、媒体卡图或缓冲暂停；物理扬声器出声因 8 秒对照麦克风未采到可靠差异且无留存录音（不记失败），留近距离麦克风或现场有声录像补证。**iPhone 18 Pro Max（`iOS 27.0 / 24A8428`）已恢复 CoreDevice 连通与 App 查询，列为下一独立签装窗口优先项（保留原 DSM 域名与端口）**；Apple TV 4K 仍报 `4016`，自然私网→4G（`routePrivate=no` 未触发）、原生 Navidrome、长无损/冷门真样本与 CarPlay 保持待验。[TLS 交接](../archive/handoffs/2026-12/GEMINI-2026-12-07-BATCH-03C-TLS-CORRELATION.md)

2026-12-07 **第 3C 批真机封面/缓冲暂停通过登记 + TLS 单次请求 ID 与探针回调三态修补（未动真机）**：[第 3C 批封面/TLS/缓冲回执](../archive/handoffs/2026-12/MUSE-2026-12-07-BATCH-03C-ARTWORK-TLS-BUFFERING-DEVICE-RECEIPT.md)确认 iPhone 13（`iOS 16.3.1`，`e0bff609...`）已验证《夜曲》320k 转码同曲文件头封面与同曲缓存（主播放器/迷你条/SpringBoard 媒体卡有图；物理亮屏与实声待补）及《蓝色风暴》起播暂停保持 `00:00` 恢复推进 `00:03`。修补同窗同一脱敏主机不同端口的 TLS 可观测性：① `DSMClient`/`LANDiscoveryService` 通过本地 `URLSessionDataTask.taskDescription` 与兜底 ID 为 `dsmClient` `pin_mismatch` 补齐单次 `requestID`（消除 `-`）；② `MediaProbeTrustDelegate`/`MediaPlaybackProbe` 在探针结果写入 `tlsCallback`（`executed:*`/`rejected`/`notObserved`），未触发证书回调时落盘 `probe_tls_decision(decision=notObserved)`（`plaintextHTTP`/`noChallengeFromURLSession`），不放宽校验；③ 新增同主机多端口（`5001`/`5006`）X.509 `pin_mismatch` 与三态隔离回归。实跑 iPhone `NastartTests` `101/101`、音频 UI `12/12`（非音频 `testWebDAVPasswordVisibilityWithTouchAndKeyboard` 1 败，2 iPad 用例跳过）与 iOS/tvOS Release 编译通过；物理亮屏/出声、自然私网→4G、原生 Navidrome、`4016` 设备与冷门真样本继续待验。[TLS 交接](../archive/handoffs/2026-12/GEMINI-2026-12-07-BATCH-03C-TLS-CORRELATION.md)

2026-12-07 **第 3C 批 iPhone 13 实屏定位通过登记 + 同曲转码封面/TLS 关联/缓冲暂停修补（双端模拟与 Release 编译全过，未动真机）**：[第 3C 批回执](../archive/handoffs/2026-12/MUSE-2026-12-07-BATCH-03C-SEEK-DEVICE-RECEIPT.md)确认 iPhone 13 通过 Audio Station《夜曲》拖条实时预览与歌词跳转（`320k MP3` `10/37 ms`、直通 `FLAC` `6/0 ms`，指标为 `vlcClockSettleOnly` 未采实声）。修补实机两项差异与缓冲保护：① `AudioStationStore` / `AudioPlaybackTrack` 新增按 `songID + authorizationGeneration` 严格隔离的同曲内嵌封面缓存与转码同曲直通头前缀读取，禁止跨歌或跨授权兜底；② `CertificatePinStore` 与全部 TLS 委托补齐脱敏 `TLSPinDiagnosticsContext`（`target`/`stage`/`requestID`/指纹前缀）区分 `pin_mismatch` 与 `206` 探针，并封闭 `MediaProbeTrustDelegate` 等 3 处 `pin_mismatch` 时回退 `.performDefaultHandling` 的漏洞；③ `AudioPlaybackSession.syncState()` 补齐缓冲期间暂停防偷播守卫与确定性门控测试。实跑 iPhone `NastartTests` `100/100` + UI `4/4`、iPad UI `3/3` 与 iOS/tvOS Release 构建全过；TV/iPhone 18 的 `4016` 不记为产品失败，自然私网→4G、Navidrome 原生行为、实体遥控实声、冷门真样本与 CarPlay 仍待。[修补交接](../archive/handoffs/2026-12/GEMINI-2026-12-07-BATCH-03C-ARTWORK-TLS-AND-BUFFERING-FIX.md)

2026-12-07 **统一音频第 3C 批（Navidrome 实时转码 `timeOffset` 寻址、交互Seek/拖拽预览优化与 5 种冷门/非 faststart 离线回归通过，未动真机）**：在保留已通过的 iPad A16 队列/输出、第 3 批全曲库与第 3B 批 iPhone 13 四层流规格基础上，新增 `SubsonicClient.streamURL(timeOffset:)` 及双端 `audioTranscodeSeekURL`/`transcodeSeekURL` 支持，使无 `Accept-Ranges` 的 `HTTP 200 chunked` 实时转码流支持歌词点击与进度跳转并严格保持暂停意图；优化 iOS 滑块实时预览、纯音频缓存（`150/250/500 ms`）、缓冲中暂停切换与 `AudioSeekCoordinator` 分级保持窗口（`1.5s/2.5s/4.0s`），并同步调小 tvOS `probesize`（`512 KB`）。新增 `AIFF`/`WMA`/`DTS`/非 `faststart` `M4A`/`DSF` 本地 HTTP `206` 解码寻址与 `chunked` `timeOffset` 测试；实跑 `NetworkMedia` 音频/Subsonic `78/78`、iPhone `NastartTests` `94/94` + UI `4/4`、iPad UI `3/3`、`NastartTVTests` `112/112` + UI `4/4` 及双端 Release 构建通过（未动真机）。真机切网/出声、Apple TV/iPhone 18（`4016`）、Navidrome 原生曲库边界、真实高码率样本与 CarPlay Entitlement 仍待。[第 3C 批交接](../archive/handoffs/2026-12/GEMINI-2026-12-07-BATCH-03C-SEEK-TRANSCODE-AND-COLD-FORMATS.md)

2026-12-07 **第 3B 批真机回执登记（iPhone 13 四层流规格展示通过；无新增产品回归）**：iPhone 13（`iOS 16.3.1 (20D67)`）保数据更新（主程序 SHA-256 `72902c67ea71dcf1651836c21f8c5ae7d4b6530a078dd8ed0be13dbbc7813bd0`，legacy IPA `73352e75...`）后偏好字节一致，Audio Station《夜曲》「更多」实屏与 AX 独立呈现源文件 `FLAC / 44.1 kHz`、请求 `MP3 (320k 策略)`、`HTTP 206 audio/mpeg` 与 VLC `decoderTrack` 实测 `mp3 / 44.1 kHz / 2 ch / 320 kbps`（不以请求策略冒充实测解码）。待验保持开放：iPhone 13 Wi-Fi 已为 `routePrivate=no` 未切 4G，真机三态选路、失信证书阻断与扬声器实声待验；Apple TV 4K 与 iPhone 18 Pro Max 查询报 CoreDevice `4016`（环境/连接阻塞，非产品回归）；Navidrome「打开媒体串流」仅入通用 URL 入口不算原生曲库，服务端喜欢/歌单边界待验；授权样本仍仅两份 60s FLAC，长无损与 `APE/WMA/DSF/DFF/DTS`/非 faststart `M4A` 待真样本。已通过的 iPad A16 队列/输出与第 3 批全曲库结果保留，不重复开发或复验。[第 3B 批真机回执](../archive/handoffs/2026-12/MUSE-2026-12-07-BATCH-03B-DEVICE-RECEIPT.md)

2026-12-07 **统一音频第 3B 批（双端实测流规格显示 + tvOS 全曲库切换/Navidrome 歌曲页/繁简显示对齐，离线与双端模拟器全过，待真机与 CarPlay Entitlement）**。共享 `AudioStreamFormatEvidence` 在 iOS（`MediaPlaybackProbe.probeAudio` + `VLCMedia.tracksInformation`）与 tvOS（`KSPlayerLayer` 音轨描述）诚实区分展示「请求策略 / HTTP 响应 / 实测解码规格」；tvOS 完成 `TVPlayerSettingsView` 切换范围开关、`TVAudioStationStore`/`TVNavidromeStore`（含 `librarySongs`「歌曲」页签）全曲库上下曲切换及 `AudioDisplayText.display` 对齐。实跑 `NetworkMediaTests` 450/450（6 skipped）、`NastartTVTests` 111/111 + `NastartTVUITests` 4/4、iPhone `NastartTests` 76/76 + UI 3/3、iPad UI 3/3 及 iOS/tvOS Release 编译通过。真机待验保持开放：Apple TV（待 4016 恢复）、iPhone 13 自然私网→4G 与扬声器实声、iPhone 18、Navidrome 服务端边界与长无损/冷门格式；CarPlay 第 4 批待 `com.apple.developer.carplay-audio` Entitlement 获批后启动。[第 3B 批交接](../archive/handoffs/2026-12/GEMINI-2026-12-07-BATCH-03B-TVOS-AND-FORMAT-EVIDENCE.md)

2026-12-07 **iPad A16 队列旋转/输出入口真机通过登记；iPhone 13 私网→公网重选、证书拒绝与实际出声保留待验**。[真机回执](../archive/handoffs/2026-12/MUSE-2026-12-07-IPAD-QUEUE-ROTATION-AND-CELLULAR-TLS-DEVICE-RECEIPT.md)（主程序 `eca17be3…`、IPA `181e8d06…`）验证 iPad A16（iPadOS 26.6）全部队列旋转（播放中与暂停态横→竖→横保留、竖屏关闭/下滑不重开、竖开往返）、歌词双向保留、底部主控坐标保持、快捷 AirPlay 与「更多 → 音频输出 → 系统输出列表」中等弹层首屏直达，登记真机通过并停止重做（含此前已通过的第 3 批全曲库/专辑边界）。iPhone 13（iOS 16.3.1）在 Wi-Fi 已使用原保存公网域名（`routePrivate=no`），未触发私网→公网切换；Wi-Fi `206`/MP3 解码不作切网重选或实际出声结论，真机三态选路（`route-kept` / `route-reselection` / `route-reselection-failed`）、证书拒绝与扬声器出声继续保留待验（既有 [AudioLyricsTests.swift](../../ios/Nastart/NastartTests/AudioLyricsTests.swift) 隔离夹具已等价覆盖旧私网会话、公网重选、无公网端点及不受信任证书严格阻断且失败不复用旧私网会话，无需重复开发，待真实私网会话自然可用再交 Muse）。iPhone 18、Navidrome 边界、长无损与冷门真样本、Apple TV 继续按各自窗口推进。

2026-12-07 **iPad 队列双向旋转保持、「更多 → 音频输出」可达与蜂窝私网→公网及证书阻断回归完成修补（双端模拟器与通用 Release 编译通过，待 Muse 真机复验）**。针对真机回执 [MUSE-2026-12-07-IPAD-AIRPLAY-AND-CELLULAR-DEVICE-RECEIPT.md](../archive/handoffs/2026-12/MUSE-2026-12-07-IPAD-AIRPLAY-AND-CELLULAR-DEVICE-RECEIPT.md) 修复 `DedicatedAudioPlayerView` 横屏开队列→竖屏→回横屏因紧凑 sheet `Binding` 捕获旧 `wide` 值误清 `queuePresentation` 的缺陷（保留用户主动关闭清除队列、暂停/播放双向旋转、歌词与快捷 AirPlay）；将「音频输出」前置到 `AudioPlayerOptionsPanel` 分区首位确保 `.medium` 弹层可达；增强 `AudioStationEndpointResolver` / `AudioStationStore` 区分 `route-kept`、`route-reselection` 与 `route-reselection-failed` 并覆盖「旧私网会话 → 蜂窝 → 公网域名」重建与未受信任证书严格阻断回归。保留第 3 批已通过的全曲库与专辑边界行为；iPad 真机队列旋转与更多输出、真实私网→4G 换址、iPhone 18、Navidrome、长无损及冷门格式继续待 Muse 验收。[本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-07-IPAD-QUEUE-ROTATION-AND-CELLULAR-TLS.md)

2026-12-07 **iPad 横屏快捷 AirPlay 与 Audio Station Wi-Fi → 4G 切网选路/解码遥测最小修补（模拟器与通用 Release 编译通过，真机待 Muse 复验）**。针对第 3 批真机回执两项回归缺陷完成修补：在 `DedicatedAudioPlayerView` 横屏顶栏直出 `audio.player.airplay_quick` 并通过 `PlaybackAirPlayRouteButton` 传递无障碍标识（切换歌词/队列及横竖屏旋转保持主控不变位与 `audio.player.more_menu`）；接通 `PlaybackNetworkObserver` 切网通知、`DSMSession` 私网切换回用户保存的 `primaryDomain:port`（清除过期 LAN 不改用户设置与 TLS 策略）及 `AudioStationStore` 缓存失效/会话重建/即时起播防私网回退；新增 `AudioStreamSpecTelemetry`、`MediaPlaybackProbe` 与 `VLCMedia.tracksInformation` 采样区分请求策略、HTTP 响应与解码器规格。保留第 3 批全曲库切换逻辑；真机跨网《夜曲》、iPad 横屏 AirPlay、iPhone 18、Navidrome 边界、长无损及冷门格式继续由 Muse 验收。[本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-07-IPAD-AIRPLAY-AND-CELLULAR-ROUTE.md)

2026-12-07 **统一音频重构第 3 批（全曲库连续上下曲、主界面直显高频控件、Seek 优化与 7 格式测试，iPhone 13 与 iPad 模拟器通过，待 Muse 签装真机复验真实 NAS 流延迟与冷门格式）**。完成全曲库连续切歌（`AudioQueueSwitchingScope` / `AudioLibraryQueueBuilder`，`SubsonicClient.librarySongs` 与 Navidrome「歌曲」分类）、播放主页面直出「喜欢/取消喜欢」（`favoritesSyncToServer` 诚实区分 Navidrome 同步与 Audio Station 仅本机收藏）、快捷「加入歌单」、对称「随机/循环」与底栏 AirPlay，以及 `AudioSeekCoordinator` + 纯音频预缓冲调优（本地 250ms / 内网 400ms / 公网 800ms）与 7 格式（`WAV`/`MP3`/`M4A-AAC`/`ALAC`/`FLAC`/`OGG`/`OPUS`）本地 HTTP Byte-Range 解码/Seek 回归；CarPlay 因需 `com.apple.developer.carplay-audio` Entitlement 单列为第 4 批。[第 3 批交接](../archive/handoffs/2026-12/GEMINI-2026-12-07-BATCH-03-LIBRARY-QUEUE-SEEK-CONTROLS.md)

2026-12-07 **统一音频重构第 2 批（音视频设置拆分、繁简展示开关、歌词门槛与 Navidrome 首页/操作对齐；iPhone 13 与 iPad 模拟器通过，待 Muse 真机与晚间 TV 复核）**。完成 [设计方案与实施拆分](../design/AUDIO_UNIFIED_PLAYER_AND_IA_REDESIGN.md) 第 2 批：双端设置拆分视频与音频并落地「随系统/简体/原文」仅展示切换（`AudioTextDisplayPreferences`）；完善 `LRCLIBClient` 低置信度跳过与纯文本提示；为 `SubsonicClient`/`NavidromeStore` 补齐 `star`/`unstar`、个人可编辑歌单写入、只读归属拦截及 `getLyricsBySongId`/`getLyrics` 歌词读取，并将 `NavidromeLibraryView` 重排为「分类 → 我的专辑 · 查看全部/真实专辑 → 歌单/发现」。`NetworkMediaTests`（`Subsonic|Audio` 28/28）、iPhone 13（274 单元/1 跳过 + 9 UI 全过）、iPad（73 单元 + 6 UI 全过）及 iOS/tvOS 无签名 Release 编译通过；Apple TV 真机暂因 `4016` 待晚间用户返家再验。[第 2 批交接](../archive/handoffs/2026-12/GEMINI-2026-12-07-BATCH-02-SETTINGS-LYRICS-NAVIDROME.md)

2026-12-07 **第 1 批真机部署补记（仅移动端更新/启动通过，Apple TV 4016 阻塞）**。`iPhone 18 Pro Max`（`iOS 27.0`）已与 `iPhone 13`、`iPad` 使用同版 iOS 候选保数据覆盖安装并普通启动，39 个应用偏好键逐字节一致，原 DSM 域名和端口保持不变（功能交互仍待验）。Apple TV 唤醒后可见 AirPlay，但开发连接仍报 `4016`，未覆装、未验收；暂不因 `4016` 改产品代码，待 Muse 恢复开发连接后继续三入口、实体遥控与实声验收。[第 1 批交接](../archive/handoffs/2026-12/GEMINI-2026-12-06-BATCH-01-AUDIO-HOST-AND-INTERACTION.md#3-真机部署回执与第-2-批计划)

2026-12-06 **统一音频重构第 1 批（tvOS 共享播放宿主 + 双端播放器交互与保意对齐，待 Muse 真机验收）**。落地 [设计方案与实施拆分](../design/AUDIO_UNIFIED_PLAYER_AND_IA_REDESIGN.md) 第 1 批：Apple TV 新增 `TVAudioPlaybackHost` 实现三源共享会话与后台播放、顶栏「正在播放」回访及 `Menu`/子面板精准焦点归还；iOS/iPadOS 在窄屏底部提供显式 `[ 封面 | 歌词 ]` 切换器并保持横竖屏及切歌时的歌词/队列状态；修正 `AudioPlaybackSession.seekToLyric` 暂停时自动续播的问题，并补齐同歌多实例入队与 3×2 循环/随机矩阵回归。`NetworkMediaTests`（448 过 / 6 跳过）、iOS 单测 71/71 + iPhone 5 UI + iPad 3 UI、tvOS 单测 110/110 + 4 UI、以及双端无签名 Release 编译全部通过，待 Muse 真机复验。[本批交接](../archive/handoffs/2026-12/GEMINI-2026-12-06-BATCH-01-AUDIO-HOST-AND-INTERACTION.md)

2026-12-06 **Audio Station 四项交互与目录修复（待 Muse 真机签名验收）**。已完成共享目录状态机（自环/祖先环/同父重复 ID 拦截、乱序与连点防抖、保留同名不同 ID 子目录、修复移动端文件夹标签错配）、iPhone/iPad 首页「我的专辑 · 查看全部」直达与无描边不居中吸附标准横滑「发现」架、Apple TV 电影详情式封面融底与底部上下双组居中、全端曲目行与正在播放「更多」的「加入歌单」写后刷新（含只读/重复/切账号处理）与明确的「喜欢（仅本机收藏）」（已核 DSM 服务端不提供跨端喜欢接口）。离线 `NetworkMedia`（56/56）、iPhone 13 UI（7/7）、iPad iOS 27.0（36 单测+9 UI）、Apple TV tvOS 27.2（17 单测+5 UI）及 iOS/tvOS Release 通用编译通过，未动真机与真实 NAS。[详单交接](../archive/handoffs/2026-12/GEMINI-2026-12-06-AUDIO-FOLDER-HOME-TV-SONG-ACTIONS.md)

2026-12-06 **跨端候选部署回执（仅部署通过，功能待验）**。iPhone 13 与 iPhone 18 Pro Max 已保数据安装与 iPad 同版 iOS 候选 `1711cd37…`，Apple TV 已装上同批 tvOS 候选 `0ca107e1…`；三端均无参数启动、应用偏好前后一致，iPad 维持已装包。Audio Station 封面与 Apple TV 实体 Siri Remote／AudioSeek／实际出声均尚未标记通过；下一轮先以已装包补齐 iPad 三张专辑定点取图与重开来源，并独立验收 Apple TV 遥控、跳转和出声。 [部署回执](../archive/handoffs/2026-12/MUSE-2026-12-06-GETCOVER-THREE-DEVICE-ROLLOUT.md)

2026-12-06 **Audio Station 专辑封面 404 根因已定位并修补（待真机验收）**。同授权浏览器对照确认《十一月的肖邦》等 8 张无 `album_artist` 专辑网页均有封面；省略 `album_artist_name` 会致 `cover.cgi` 返回 404，固定传 `album_artist_name=` 返回 200 JPEG。已修补 `AudioStationClient` 并完成离线测试、iPad 模拟器单测/UI 回归与 iOS/tvOS Debug 构建，待 Muse 更新真机复测并补《阳明山》《七里香》与重开结果。 [本轮交接](../archive/handoffs/2026-12/GEMINI-2026-12-06-AUDIO-STATION-GETCOVER-EMPTY-ARTIST.md)

2026-12-06 **开发临时接续**。用户将近期开发交 Gemini，优先完成 Audio Station 专辑封面定点诊断。其余验收与付费发布计划沿用各自证据与约束。 [开发进度与接续单](../archive/handoffs/2026-12/CODEX-TO-GEMINI-2026-12-06-DEVELOPMENT-HANDOFF.md)

2026-12-06 **iPad 封面回填**。`283e4e1f…` 已验证《十一月的肖邦》完整目录缺原始专辑艺人和可用版次 ID，《夜曲》内嵌封面上屏。File Station 截图确认该专辑与《七里香》均有 `Cover.jpg`。待核 JPG 预览、群晖网页专辑封面及同候选的其余回执。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-06-AUDIO-STATION-ALBUM-IDENTITY-DIAGNOSTICS.md)

2026-12-06 **Audio Station 专辑缺图**。移动端候选复用已成功播放的本专辑内嵌图，现有服务器封面优先。真实三案需重新验收。[本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-06-AUDIO-STATION-PLAYED-ALBUM-ARTWORK.md)

2026-12-06 **Apple TV 封面与歌词跳转**。候选能按原始分辨率区分高清横图、完整方图和低清图，音频定位可合并旧请求并保留显式暂停。完成本机签名，真实《夜曲》图像、实体遥控与实际出声仍需 Muse。[本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-06-TV-AUDIO-ARTWORK-AND-SEEK.md)

2026-12-06 **Audio Station 音乐库重排与图片诊断**。iPhone 18 与 Apple TV 均确认已保数据覆装 12 月 6 日候选并无参数启动。Apple TV 的全屏封面、歌词与实体遥控待验。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-06-AUDIO-STATION-NATIVE-LIBRARY-AND-ARTWORK.md)

2026-12-05 **Audio Station 交互修整**。移动首页轻量曲库入口、紧凑推荐和更靠前的我的专辑；移动播放面板去透底，电视专辑与歌单调整唱片信息层级。普通歌曲仅从头，明确有声内容保留原续播路径。真实图像及实体遥控待验。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-05-AUDIO-LIBRARY-QUEUE-AND-TV-COLLECTIONS.md)

2026-12-05 **Audio Station 候选回执与短拖定位**。旧包 `0fef7801…` 在 iPhone 13 复现 18 pt 短拖误进专辑，普通歌曲默认从头通过。iPad 报 TLS −1202，开关开启后的旧书签未确认。候选分开触点位移与翻页，新增同窗封面、证书与书签对照，待 Muse 用新包验收。[真机回执与本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-05-AUDIO-STATION-SHORT-DRAG-AND-BOOKMARK.md)

2026-12-05 **Audio Station 18:57:30 冻结回执**。iPhone 13 两首转码曲目确认周杰伦、FLAC／MP3 44.1 kHz、专辑图和 LRCLIB 同步歌词。NAS 解析 0 行，回复形状及实际码率待取证。iPad 本轮无真机错误码，Apple TV 当前 CoreDevice 4016。冻结后封面更新独立待验。[冻结回执与诊断](../archive/handoffs/2026-12/CODEX-2026-12-05-AUDIO-STATION-FROZEN-RECEIPT-AND-TRACE.md)

2026-12-05 **音频舞台与请求身份**。清晰四边海报、播放默认焦点和面板返回已实现。推荐中心方向识别、图片归属及普通歌曲列表起点均有隔离回归，真实封面、手势和 VoiceOver 留现场。[本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-05-AUDIO-STAGE-ARTWORK-AND-RESUME.md)

2026-12-05 **Audio Station 真实曲目转码元数据**。iPhone 13 两首 MP3 320k 无艺人／实图／同步歌词，候选在播放请求保留源标签并补同源专辑图和歌词查询回退。iPad 真机隔离布局、旋转续位和曲终定时通过，真实专辑证书及实际音频输出待核。[本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-05-AUDIO-STATION-TRANSCODE-METADATA.md)

2026-12-05 **WebDAV 单目录只读与音频正在播放**。真实缺图下一窗可从 Debug 入口确认单个父目录，互不影响生产图片缓存与影库。Apple TV、iPhone、iPad 的全屏音频显示收敛到单主区及按需面板，共用封面背景。真机输出、旧系统布局及真实目录结果待现场验收。[本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-05-SINGLE-DIRECTORY-DIAGNOSTICS-AND-NOW-PLAYING.md)

2026-12-05 **音乐首页和 WebDAV 四端回执**。iPad 横屏侧栏开关、两台 iPhone 纵向滚动、三台移动端 WebDAV 剧集动态背景 6 组及 Apple TV 三条密码遥控已核。保留模拟器慢转场的历史证据。隔离图片测试分别核命名、HTTP、解码和屏幕，真实缺图仍待授权只读诊断。[本轮回执](../archive/handoffs/2026-12/CODEX-2026-12-05-AUDIO-SCROLL-AND-ARTWORK-DIAGNOSTICS.md)

2026-12-05 **WebDAV 剧集转场与四端构建**。移动端分别用前台窗口、选季控件和横幅像素核对剧集详情，独立整屏记录同一慢窗。iPad、两台 iPhone 与 Apple TV 后续以设备各自验核的同源签名包为基线。[本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-05-WEBDAV-SERIES-TRANSITION-AND-DEVICE-ROLLOUT.md)

2026-12-05 **iPad 音乐首页滚动与 WebDAV**。iPad 首页宽度测量移到纵向滚动视窗，候选恢复正文与推荐封面的垂直拖动。WebDAV 密码按钮加入明确方向焦点，增量索引写入本地横幅，图像请求、缓存、呈现分阶段记录。[iPad 首页](../archive/handoffs/2026-12/CODEX-2026-12-05-IPAD-AUDIO-STATION-HOME-SCROLL.md) · [WebDAV](../archive/handoffs/2026-12/CODEX-2026-12-05-WEBDAV-PASSWORD-AND-INDEXED-ARTWORK.md)

2026-12-05 **Apple TV 音频续播与 Navidrome 入口**。隔离夹具证实旧版有位置时选曲抵达但提示未呈现。十二首真机专辑已复验提示、00:17 继续、从头及取消返回。Navidrome 真机媒体服务入口可达，设置无已保存授权，真实库待用独立账号核验。[实现与初验](../archive/handoffs/2026-12/CODEX-2026-12-05-TV-AUDIO-RESUME-NAVIDROME-AND-ISO-RECEIPT.md)

2026-12-04 **Apple TV 暂停 PGS 与 +15 追加诊断**。真片暂停关闭正常，切回 zho 勾选但不出画。候选在同帧恢复已可见位图，合成 M2TS 的提前回读及音频时钟修正覆盖软件与允许硬解两组。等待授权 ISO 的精确 PTS、实屏与 HDMI 输出。[本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-04-TV-ISO-PGS-DEVICE-FOLLOWUP.md)

2026-12-04 **Apple TV 暂停 PGS 定点修复进入真机接续**。合成 M2TS 区分了活动 cue 被定位跳过、无 cue 间隙及实际首个字幕像素。候选保持暂停时可开关及切语言，恢复后按 PTS 呈现，并记录首个新轨 PCM。签名包 `734be412…` 的两条遥控路径与 ISO 时长、时钟跳转、普通退出已有真机证据；新包真片字幕、实际听音、DVD VOB 待验。[本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-04-TV-WALL-FOCUS-AND-ISO-PLAYBACK.md#暂停-pgs-定向诊断)

2026-12-04 **Apple TV 海报墙焦点与 ISO 离线修补**。两条模拟遥控路径通过。共享 Range 读整块并校验边界，Jellyfin ISO 挂载失败清理候选会话，VOB 使用 MPEG 与 PTS 时长策略，暂停字幕随当前定位清理。新包实播时长和切换延迟待取证。[本批交接](../archive/handoffs/2026-12/CODEX-2026-12-04-TV-WALL-FOCUS-AND-ISO-PLAYBACK.md)

2026-12-04 **Apple TV 复验连接详情全宽布局并定位 401 海报墙焦点及 ISO 兼容 4 处根因**。`Appletv`（`b2c70069…`）实屏通过关联库删除与 `我的 WebDAV` 详情布局（宽 `1487.0 pt`，右上角「完成」`56×56 pt`）；定位 `LibraryPosterWall` 外层 `LazyVStack` 使 401 提示初始不在初始视图树、`TVLaunchTests` `folderEdit` 取消方向旧断言，以及 `ISOHTTPRangeReader` 逐字节读取、`TVJellyfinClient` ISO 路径/HLS 回退、`vob` 策略缺失和 tvOS 切轨细节，已出 Codex 修补指令并恢复 `Appletv` 普通启动（PID `7687`）。[本批交接](../archive/handoffs/2026-12/GEMINI-2026-12-04-TV-CONNECTION-LAYOUT-AND-ISO-DIAGNOSIS.md)

2026-12-04 **WebDAV 双库恢复与原封面保留已在 iPad A16 验收通过并收尾**。iPad A16（`iPadOS 26.6`，`23G71`，主程序 `98f88626…` / ZIP `240f7063…`）未覆装即与签名包逐文件一致；同一独立测试连接 `/saved/Movies` 与 `/saved/Series` 实测 401→部分 403（`/saved/Series`）→双 207 恢复，三阶段旧索引逐字节不变、封面缓存 SHA-256 与预置原图一致且 0 次预置后封面 `GET`，测试连接已清理、真实库未改动。未发现生产缺陷，恢复实现保持未改，隔离回归（`NetworkLibraryCredentialRecoveryTests` 2/2）继续覆盖两张不同原图、403 路径与恢复后不重下载断言，本项无需重开真机验收。[上批交接](../archive/handoffs/2026-12/GEMINI-2026-12-04-IPAD-WEBDAV-RECOVERY-AND-POSTER-TESTS.md)

2026-12-04 **原凭证重试标明 WebDAV 被拒绝目录**。Apple TV `ee756a57…` 已实屏验证 401、403 及正常库各自的提示。当前工作树补充原凭证验证两座目录时的失败文案，保留未成功提交的连接与索引。[上批交接](../archive/handoffs/2026-12/CODEX-2026-12-04-WEBDAV-SAVED-CREDENTIAL-RETRY.md)

2026-12-04 **扫库失败和恢复入口按库隔离**。解决后失败的库覆盖前一座 WebDAV 401 提示的问题。取消刷新保留原提示和索引，成功或删除后按范围清理。用当前工作树签名后可复验三座合成库。[本批交接](../archive/handoffs/2026-12/CODEX-2026-12-04-LIBRARY-SCAN-FAILURES.md)

2026-12-04 **iPhone 18 文件夹侧滑的本机复测与真机待验范围**。同型号模拟器复现 x=2pt 起滑停留，x=4pt 和 x=12pt 返回一级。保存中拦截及校验结束后恢复均已验证。Muse 接续同一签名包的手指侧滑，iPad 实屏继续暂停。[本轮证据](../archive/handoffs/2026-12/CODEX-2026-12-04-IPHONE18-FOLDER-EDGE-REPRO.md)

2026-12-04 **iPhone 13 真机通过目录逐级返回与取消（`25e1b688…`）**。iPad 已保数据覆装，应用户要求暂停真机交互与恢复普通启动。 [真机回执](../archive/handoffs/2026-12/DOT-2026-12-04-MOBILE-FOLDER-NAVIGATION.md)

2026-12-04 **移动端文件夹子页分开系统返回和关闭**。复现 390pt 屏上两项动作挤在左上角后，将子页关闭移到标题栏右侧，并扩大共享顶栏图标的触控区域。iOS 16 真机原地换目录和新系统实屏验证由 Muse 继续。[本批交接](../archive/handoffs/2026-12/CODEX-2026-12-04-MOBILE-FOLDER-TOOLBAR.md)

2026-12-04 **Apple TV 已验收两座关联媒体库的取消与删除（`1f4b6fc2…`）**。普通模式未重现已删除的真实 WebDAV；独立场景取消后两库保留，确认后仅移除目标及两库，另一连接和库不受影响；已恢复普通启动。 [真机回执](../archive/handoffs/2026-12/DOT-2026-12-04-TV-LINKED-WEBDAV-REMOVAL.md)

2026-12-04 **删除连接时保护确认范围和并发扫描**。媒体库列表变化后提示重新核对，删除事务进行时暂停编辑和关闭。离线验证覆盖取消、确认删除两座关联库、同地址另一连接保留与旧缓存恢复。带关联库的实屏验收可用独立测试来源。[本批交接](../archive/handoffs/2026-12/CODEX-2026-12-04-LINKED-LIBRARY-CONNECTION-REMOVAL.md)

2026-12-04 **Apple TV 保数据更新并完成「我的 WebDAV」删除复验（`ade0b609…`）**。关联库为 0；App 重开后不再显示该连接，Synology DSM 保留；流光主题右侧 × 和遥控器返回通过。 [实测记录](../archive/handoffs/2026-12/DOT-2026-12-04-TV-WEBDAV-DELETE-AND-RETURN.md)

2026-12-03 **独立存储连接可在连接管理删除**。单独移除媒体库会保留独立连接记录，标题行新增紧凑关闭和返回控件，并复查手机端工具栏。其余主题外观及手机端顶角动作待真机复验。[本批交接](../archive/handoffs/2026-12/CODEX-2026-12-03-SAVED-CONNECTIONS-AND-CORNER-CONTROLS.md)

2026-12-03 **WebDAV 凭证更新支持仅获准读取所选媒体目录的账号**。同地址的已有库按各选根扫描，全部通过再提交。本机 HTTP 测试覆盖成功、第二目录拒绝回滚、改地址和空连接检查。Apple TV 实际账号验证与媒体读取待验。[本批交接](../archive/handoffs/2026-12/CODEX-2026-12-03-WEBDAV-SCOPED-CREDENTIAL-UPDATE.md)

2026-12-03 **iPhone 18 Pro Max 已通过 Wi-Fi 安装当前工作树签名包（`785e7a5b…`）并普通启动**。覆盖前后 39 项偏好完全一致，已保存 DSM 地址不变。仅验证安装和启动，未做功能回归。 [安装记录](../archive/handoffs/2026-12/DOT-2026-12-03-IPHONE18-WIFI-INSTALL.md)

2026-12-03 **WebDAV 401 恢复入口已接媒体库海报墙**。提示按失败库归属展示。可从该库编辑绑定连接，已保存凭证再次提交时验证原媒体目录，凭证改动沿既有扫描和原子提交流程执行。模拟界面验证取消后仍能浏览旧海报。Apple TV 当前账号实际认证、刷新和播放等待真机回归。[本批交接](../archive/handoffs/2026-12/CODEX-2026-12-03-WEBDAV-401-RECOVERY.md)

2026-12-03 **Antigravity 完成 Apple TV 最新构建（`d316f747…`）Audio Station 两张歌单卡「连按两次下」实屏遥控验收（详情见 [短歌单货架实屏交接](../archive/handoffs/2026-12/GEMINI-2026-12-03-TV-PLAYLIST-DOWN2-FOCUS.md)）**：
- 基于 `TVAudioStationView.swift` 外层 `.focusSection()` 修正构建并保数据覆装 `Appletv`（`NastartTV` `d316f747…` / `NastartTV.debug.dylib` `062b3936…` / `UDFRead` `625289d2…`），实测完成后还原 `TVLaunchTests.swift`、确认偏好 `19 -> 19` 零差异并普通拉起。
- **真实 2 张歌单卡路径全部通过（`46.761s`，`0 失败`）**：`2、歌单` → `.down` → `全部 2` → `.down` → 右侧 `周杰伦 - 寻找周杰伦` → `.left`（`共享歌曲`）→ `.right`（`周杰伦 - 寻找周杰伦`），以及 `.down` 进 `文件夹` 后连续 `.up` 返回 `共享歌曲` / `150、歌曲` 与右卡直按 `.up` 至 `5、歌手` 均无跨跳失焦。

2026-12-03 **Audio Station 两张歌单卡的 tvOS 模拟器基线**。从「全部 2」按下跳到搜索框的现象已在模拟器复现。移动焦点区后同一按键进入歌单卡。[本批交接](../archive/handoffs/2026-12/CODEX-2026-12-03-TV-AUDIO-SHORT-PLAYLIST-SHELF.md)

2026-12-03 **Antigravity 完成 Apple TV 最新构建（`9e2a53a8…`）实屏遥控焦点复验与正常拉起（详情见 [Apple TV 实屏遥控交接](../archive/handoffs/2026-12/GEMINI-2026-12-03-TV-AUDIO-AND-SEASON-FOCUS.md)）**：
- 现场确认 `Appletv`（`tvOS 27.2` `24K122`）保数据覆装最新签名 `NastartTV.app`（`NastartTV` `9e2a53a8…` / `NastartTV.debug.dylib` `66643024…` / `UDFRead` `625289d2…`），测试完成后还原 `TVLaunchTests.swift`、`19 -> 19` 偏好零差异校验通过并恢复普通启动。
- **两条实屏遥控路径全部通过**：Audio Station（`63.464s`）确认「更多」弹出/返回焦点、歌单 `周杰伦 - 寻找周杰伦` 返回焦点与 `全部歌曲 (100)` 分类打开均准确（并记录 2 项左对齐歌单从右侧 `2、歌单` 直接下按时的焦点跨跳现象）；网络剧集《庆余年》`第 2 季` / `第 2 集`（`96.165s`）逐层 `.menu` 返回确认恢复 `第 2 集`（转场约 `1.5–2.3s` 落稳）与 `第 2 季`。

2026-12-03 **Apple TV 音乐库与剧集导航新增离线回归**。模拟遥控确认可到达 Audio Station「更多」、歌单货架与歌曲分类，返回时可恢复按钮焦点。网络剧集可打开第 2 季和第 2 集，系统切换完成后可逐层恢复焦点。[本批交接](../archive/handoffs/2026-12/CODEX-2026-12-03-TV-AUDIO-AND-SEASON-FOCUS.md)

2026-12-03 **Antigravity 完成 FTP 修补包与 390pt UI 修正的签名装机及真机复验（详情见 [FTP 与 UI 复验交接](../archive/handoffs/2026-12/GEMINI-2026-12-03-FTP-REVERIFY-AND-UI-PASS.md)）**：
- 基于工作树重签并保数据覆装 `常立文的iPad`（`299b4044…`，`28 -> 28`，PID `8119`）、`Appletv`（`f4fad5d0…`，`19 -> 19`，PID `7062`）与 `iPhone 13`（`299b4044…`，`40 -> 40`，PID `32206`/`32211`），`iPhone 18` 离线保留。
- `iPad`（旧 `2026-11-08` `54U` 索引实测命中 `uniqueRevalidated`）与 `iPhone 13` 完成《百变星君》和《火影》第 21 集刷新前起播/跳转/退出、`我的 FTP` 全量刷新（`2,304` 项）及重播；`iPad` 通过 `28.25 GB` `Transformers.iso` UDF 播放/快切/退后台恢复/退出重入；`iPhone 13` Audio Station（黑胶占位、单行「文件夹」、「共享歌曲」）、相册网格与亮图详情对比度/音轨胶囊全数通过。当前仅剩 `Apple TV` 真机遥控焦点/选季与 `iPhone 18` 归位待续验。

2026-12-03 **真机回执后的 FTP 与紧凑界面修补已完成离线验证**。FTP 待按版本比较、被动数据连接和目录结果取证，旧包 08976ceb… / c82a8647… 的现场失败保留。[修改与验收](../archive/handoffs/2026-12/CODEX-2026-12-03-FTP-PLAYBACK-AND-COMPACT-UI.md)

2026-12-03 **Antigravity 完成 Codex A/B/C 修补包签名装机与真机复验（详情见 [真机复验交接](../archive/handoffs/2026-12/GEMINI-2026-12-03-CODEX-PHYSICAL-VERIFY.md)）**：
- 基于工作树完成 iOS/tvOS 签名构建（iOS `08976ceb…` / tvOS `c82a8647…`），保数据覆装并正常拉起 `常立文的iPad`（`28 -> 28`，PID `8107`）、`Appletv`（`19 -> 19`，PID `7022`）与 `iPhone 13`（`37 -> 37`，PID `32034`）；`iPhone 18 Pro Max` 离线未动、原 DSM 域名+端口保持不变。
- `iPhone 13` / `iPad` 大型 `SMB` 与 `WebDAV` 浏览/播放/重播/取消扫库保海报及相册网格切换已实测通过；**检出 `我的 FTP` 在两台 iOS/iPadOS 机上播放报 `networkMedia.staleFile` 且刷新报「连接未完成」，以及 Audio Station 黑胶穿透占位卡、「文件夹」折行、`__SYNO_AUDIO_SHARED_SONGS__` 原键、网格视频文字与大小标签重叠、详情亮底返回对比度 5 项 UI 问题**，已汇总交回 Codex 修正；`ISO` 与 `Apple TV` 遥控交互受设备可见资源与 tvOS 远控限制待续测。

2026-12-03 **Codex 完成 A/B/C 代码复查、网络媒体库扫库与详情页收敛**。WebDAV 认证及断线重试按作用域隔离，FTP 被动断开后单次重连，SMB/FTP 共用字面路径，ISO 回收按标题及空闲监听范围执行。音频晚回包、缩略图取消和详情可读性进入 Antigravity 真机验收。[实现与复验](../archive/handoffs/2026-12/CODEX-2026-12-03-ABC-AUDIT-NETWORK-LIBRARY-DETAILS.md)

2026-12-03 **DS One P1（音频主屏重构）与 P2（文件/相册缩略图网格）完成回归并部署三台在位真机（详单见 [音频主屏与相册网格交接](../archive/handoffs/2026-12/GEMINI-2026-12-03-AUDIO-HOME-AND-PHOTO-GRID.md)）**：
- `AudioStationLibraryView` / `NavidromeLibraryView` 将直通/转码设置收入顶栏 `···` 菜单，重构为「搜索与专辑漫游 + 精选轮播 + 4 格统计入口卡 + 我的歌单/黑胶专辑货架 + 分类浏览子页」，同步对齐 tvOS `TVAudioStationView` 与 `TVNavidromeView`（「更多」设置弹窗 + 4 格 `.focusSection()` 统计卡）。
- `FileBrowserView` 新增顶栏与菜单「缩略图网格 / 列表」切换、全部/图片与视频/仅图片/仅视频筛选栏与方形多媒体缩略图网格 `FileGridThumbnailCell`（复用 `FileMediaThumbnailView` 只读缩略图管道）；`NastartTests`（`370/1 skip`，含 `DSONEAudioAndPhotoTests` `3/3`）与 `NastartTVTests`（`84/84`）通过，`iPad A16`（PID `8022`）、`Apple TV 4K`（PID `6924`）与 `iPhone 13`（PID `31831`）已保数据覆装并拉起，`iPhone 18 Pro Max` 因无线休眠 `CoreDeviceError 4016` 待唤醒补装；详情页微调项待用户真机目视后按需精准调整。
- 磁盘清理与协同分工：已将本地历史调试证据安全校验转移至 NAS `/Volumes/home/Nastart-DebugEvidence`（MacBook 可用空间恢复至 **199 GiB**）；Codex 额度恢复后切换为「Codex 主负责代码复查与后续优化、Antigravity 主负责真机装机/调试/复验」，详见 [Codex 协同推进指令](../development/CODEX-NEXT-DEVELOPMENT-PROMPT.md)。

2026-12-03 **网络媒体库 Cinema Hero、海报/头像修复、tvOS 焦点/胶囊、全端 `.iso` 原盘直播及主题/图标/致谢/WebDAV 加速全四端真机已部署（详单见 [网络媒体库与四端部署交接](../archive/handoffs/2026-12/GEMINI-2026-12-03-NETWORK-MEDIA-CINEMA-ISO-AND-DEPLOY.md)）**：
- 修复新扫 FTP/WebDAV 海报不显示（`8 MiB` 上限 + `NetworkLibrariesModel.cachedSources` 共享连接防登录风暴 + 瞬态重试）与演职员缺少演员/导演图片（解码与合并 TMDB `profile_path` 至 `NetworkCreditPortrait`），同步把 WebDAV/FTP/SMB/SFTP 电影（`NetworkLocalMediaDetail`）与剧集（`NetworkSeriesPage`）全端升级至与 Jellyfin 一致的 `MediaCinemaDetailHero` 方案。
- 修复 Apple TV 海报墙顶栏「更多」放大遮挡「搜索」（`MediaLibraryCapsuleStyle` + `24pt` 间距）与遥控上下跳焦（全区分区 `.focusSection()`），完善 Apple TV FTP/SMB/SFTP 入口显露，并在 iOS/iPadOS 与 tvOS 打通 `NetworkMedia` 内 `.iso` 原盘镜像直接播放（`UDFRead` + `ISOPlaybackAdapter`）。全端单测与模拟器通过，4 台真机已保数据覆装并验证运行（`iPhone 18` 保持 `REMEMBERED_HOST_PRESERVED: True`）。

2026-12-03 **流光主题展开容器修正、全页矢量图标统一对齐、致谢排版重构与 WebDAV 扫库加速完成离线及双端模拟器回归（详单见 [主题图标致谢与WebDAV扫库交接](../archive/handoffs/2026-12/GEMINI-2026-12-03-THEME-ICONS-LICENSES-AND-WEBDAV-SCAN.md)）**：
- 修复 `OtherDiscoveredServicesDrawer` 展开项在流光主题下的白底问题；建立共享 `NastartRowIcon`（`28pt` 对齐列）消除 `HelpAboutView`、`DeviceStatusView` 等页内图标缺失与高低错位；重构 `ThirdPartyAcknowledgementsView` 摘要卡及 80 列纯文本重排；完成 `WebDAVClient` 连接池复用/瞬态重试与 `ReadOnlyLibraryScanner` 并发波次扫描+`nfoFingerprint` 增量重扫优化，实跑 `NetworkMedia`（`372` + `13` + `18`）、`NastartTests`（`367`）与 `NastartTVTests`（`84/84`）零失败，并已与上述同批改动一并完成四端签名部署。

2026-12-02 **全端 Cinema Hero 详情页重构与 DS One UI/UX 对标精修已在四台真机同步上线（详单见 [Cinema Hero 与 DS One 精修交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-CINEMA-HERO-AND-DSONE-POLISH.md)）**：
- 完成跨端海报主色调萃取 `MediaAmbientPalette`（复用至 `AudioArtworkAppearance`）及 `MediaCinemaDetailHero` 全套件：iOS/iPadOS 在 Jellyfin/Emby/Plex/本地影库全面启用顶栏全出血海报+底色融底渐变+居中 ClearLogo+单主播放胶囊；Apple TV（Jellyfin/Emby/Plex）改用 100% 全屏剧照+毛玻璃简介框与圆形毛玻璃图标钮，同步消除 `TVDetailView` Hero 横向焦点重滚与水平安全区 80pt 偏移；另完成 `MineView` 一屏紧凑双卡、`TasksView` 状态色统一与 `EmbyCatalogView` 16:9 媒体库宫格升级。
- 终版通过 `NetworkMediaTests`（`371/6 skip/0 fail`）、`NastartTests`（`366/1 skip/0 fail`）、`NastartTVTests`（`84/84`）+ `NastartTVUITests` 离线 4 项（`4/4`）；签名包（iOS `0b99cdc2…` / tvOS `28136299…`）已保数据覆装并拉起 `Appletv`、`常立文的iPad`、`iPhone 18 Pro Max` 与 `iPhone 13`，待用户在真机实际观影目视验收。

2026-12-02 **Apple TV Spotlight 轮播按钮重塑与启动台首页一体化重构上线（详单见 [TV Spotlight 与启动台一体化交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-TV-SPOTLIGHT-AND-UNIFIED-LAUNCHPAD.md)）**：
- 修正 Jellyfin 媒体库首页精选轮播卡违和按钮与多余小海报，重塑为统一 `56pt` 电影胶囊 + `56×56` 圆形毛玻璃切换钮；重构 `TVNASOverview` 将多块分散卡区与多个带折叠按钮的 `TVServiceGroup` 合一为「单控制台 + 内联遥测条 + 连续 3 列快捷服务宫格」，大幅减少遥控器方向键跨区操作，并已通过 `NastartTVTests` `84/84` + 离线 4 项 `NastartTVUITests` 回归及 `Appletv`（`f719c15e…` / `20 -> 20`）保数据部署。

2026-12-02 **详情页 Hero 电影级动态海报重构与滑动流畅度修复已在四台真机同步上线（详单见 [Hero 动态海报与视差交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-HERO-MOTION-AND-PARALLAX.md)）**：
- 修复 `NavigationStack` 入场抑制 `.repeatForever` 动画导致仅在播放退出后才生效的问题（改用 `.task(id: motionEnabled)` `60ms` 后启动），全面剔除 `.plusLighter` 扫光条、左下角小海报上下晃动与动态层 `.blur(...)` 离屏渲染卡顿源，并以 `.mediaDetailScrollContainer()` 在 iOS/iPadOS 详情页接入下拉弹性延伸缩放 + 上滑 `0.35x` 景深视差，实况片段防抖缩至 `300ms`、多剧照轮播提速至 `4.5s`/`5s`。
- `NetworkMediaTests`（过滤子进程 HTTP 后 `370/6 skip/0 fail`）、`iPhone 17e` `NastartTests`（`366/1 skip/0 fail`）、`tvOS 27.2` `NastartTVTests` `84/84` + 离线 4 项 `NastartTVUITests` 均通过；签名包（iOS `652f8019…` / tvOS `7d29bf5f…`）已在 `常立文的iPad`、`iPhone 18 Pro Max`、`iPhone 13` 与 `Appletv` 全部保数据覆装并拉起，待用户现场观感与跟手度确认。

2026-12-02 **全屏视频「双击暂停/播放 + 横滑快进退」与 DS One「视频/音频/相册」主界面专项对标上线（详单见 [视频手势与主界面对标交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-VIDEO-DOUBLE-TAP-PLAYPAUSE.md)）**：
- 修复视频全屏双击误触发左右 ±10 秒快进退的问题，改为全屏域双击切换播放/暂停（带居中反馈 HUD），横滑屏幕快进退保留并补强 `±秒数` 实时差值提示；`iPhone 17e` `365/366`（1 跳过，0 失败）通过，`iPad` / `iPhone 18 Pro Max` / `iPhone 13` 保数据覆装启动均成功。
- 扩写 [DS One 全量拆解与对标方案](../research/DSONE-FULL-UI-UX-TEARDOWN-2026-12.md) 第 3 章覆盖「视频 / 音频 / 相册」主界面设计体系与 Nastart P1/P2 改造映射，待按优先级推进后续媒体主页重构与视觉统一。

2026-12-02 **Apple TV「事项」页聚焦切换与全端同质按钮字体统一上线 `Apple TV 4K`（详单见 [TV 事项聚焦与按钮统一交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-TV-TASKS-FOCUS-AND-BUTTON-UNIFICATION.md)）**：
- 通过共享 `TVFocusSegmentedBar`、`TVHeaderActionButton`（`TVType.body.weight(.medium)` / `56pt` 胶囊）与 `TVFormActionButton`，解决 `TVTasksView` 切「关注 / 待办 / 历史」需二次按确定、以及「立即检测 / 添加事项」和跨页面同质按钮字号/风格不统一问题；`tvOS 27.2` 模拟器 **87/87（0 失败）**通过，`Apple TV 4K` 保数据覆装（`226e1644…` / `20 -> 20` 键不变 / PID `6728`）完成，待用户在电视端目视与遥控复验。

2026-12-02 **竞品 DS One（v2.4.7）真机全盘 UI/UX 拆解与对标优化计划落盘（详见 [DS One 全量拆解与对标方案](../research/DSONE-FULL-UI-UX-TEARDOWN-2026-12.md)）**：
- 经 iPhone 13 USB WDA 只读全量遍历 DS One 首页工具链（套件/资源监控/Container 5-Tab/登录门户/任务计划/文件浏览器）、视频（精选轮播/聚合与本服搜索/电影剧集详情/选集工具栏/媒体技术双卡）、音频、相册及「我的」（10 行高密度卡片与全部设置子页），留存 63 帧截图+控件树于私有证据区，并在完成后停止 WDA 守护进程。
- 已明确可吸收亮点（详情页单主播放按钮+紧凑图标条、氛围背景延展、剧集工具栏、「我的」单卡高密度收纳、`Container` 5-Tab 闭环）与需规避缺陷（混用白/灰底卡、390pt 概览裁切、亮海报文字保护不足、裸浮返回按钮），形成 P0–P2 Nastart UI 精修路线图待下一步实施。

2026-12-02 **详情页 2.5D 双色氛围运镜 + Wi-Fi 12 秒正片精选片段循环同步更新 4 台设备（详单见 [2.5D与Wi-Fi片花交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-25D-MOTION-AND-WIFI-CLIP-PREVIEW.md)）**：
- `NetworkMedia` 实现更显著的 2.5D 景深运镜/双色光效与 `NWPathMonitor` 守卫的 12 秒 Wi-Fi 高光片段有界循环；Jellyfin 与 Emby（iOS/iPadOS/tvOS）无 `-trailer` 时均可直接播放动态电影片花背景，外观设置新增 `appearance.liveClipPreviewOnWiFi` 开关。
- `NetworkMedia`（`407`/`6 skip`）、`NastartTVTests`（`84`）、`NastartTVUITests`（`2`）、`NastartTests`（`366`/`1 skip`）全通过，4 台物理机（`iPhone 18 Pro Max`、`iPhone 13`、`iPad A16`、`Apple TV 4K`）均已保数据安装并截图验证通过。

2026-12-02 **实况动态海报、`LocalTrailers` 预告轮播与 Apple TV 精选栏同步上线三台真机（详情见 [实况预告交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-LIVE-TRAILER-AND-SPOTLIGHT.md)）**：
- `NetworkMedia` 新增 `MediaLiveTrailerOverlay`（防抖静音循环预告播放，正片拉起互斥暂停）与 `appearance.livePosterPreview` 全局外观开关，双端外观设置均有显式控制项。
- Apple TV 影音首页新增 `TVJellyfinSpotlightCarousel`，iOS/iPadOS 与 tvOS Jellyfin 详介页统一接入多剧照 8 秒淡入轮播与 `LocalTrailers` 实况流；全部四台物理设备（`iPhone 18 Pro Max`、`iPhone 13`、`iPad A16`、`Apple TV 4K`）均已完成保数据安装与启动验证。

2026-12-02 **Apple TV 启动台顶部收口、影片详情页居中全宽与双端「动态海报展示」已验证更新真机（详情见 [动态海报与TV精修交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-TV-HEADER-HERO-AND-MOTION-POSTER.md)）**：
- tvOS `TVNASOverview` 去除重复标题与三行堆叠状态，整合为单行 DSM 摘要+状态胶囊+刷新胶囊；`MediaDetailSummary` 扩至全宽且 `MediaDetailHero` 垂直居中，`TVEmbyDetailView`/`TVPlexDetailView` 同步统一。
- 在 `NetworkMedia` 实现共享 GPU `MediaMotionBackdrop`（Ken Burns + 柔和流光）与 `MediaPosterCard` 描边/焦点光泽，同时覆盖 iOS/iPadOS 与 tvOS 的影片详情头图、Jellyfin 首页轮播及多背景淡入切换；三台在线真机保数据更新完成并截图核验。

2026-12-02 **UI 规范统一、Apple TV 精修与三端 `#if DEBUG` Plus 一键解锁完成并更新 `iPhone 18 Pro Max` / `iPad (A16)` / `Apple TV 4K`（详情见 [UI 精修交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-UI-OVERHAUL-AND-TV-CRAFT.md)）**：
- iOS/iPadOS 完成 `AppTheme` 圆角 `20`/图标徽章 `10`/语义色/`.nastartCompactListSpacing()` 收敛，修正图 1 `TasksView`、图 2 `MineView`、图 3 `AgentSetupGuideView` 与 `ServiceCardView`/`DevicesView` 一致性。
- tvOS 完成图 4 `MediaDetailPresentation` L 形双向遮罩与 `TVHeroSecondaryButtonStyle` 统一胶囊按钮，全子页 `TVType.*` 字号收敛与横向条 `.focusSection()` 补充，以及 `TVAgentStatusView` 遥测/mDNS 发现/二维码配对增强。
- 三端在 `#if DEBUG` 下直接提供 Plus 1 键开启与锁定主题一键应用（不改动 `#if !DEBUG` Release 门禁），三台在线真机保数据覆盖安装成功并留存启动截图验证（`iPhone 18` 保持 `REMEMBERED_HOST_PRESERVED: True`）；`iPhone 13` 仍未配对解锁。

2026-12-02 **T15 离线 Release 校验与配置收敛完成：tvOS `C-P1-06` CloudKit/Entitlements/PrivacyInfo 对齐，双端无签名 Release Archive 与全量 871+83 单测通过（待付费计划与真机窗口）**：
- 已将 tvOS Release CloudKit 对齐共享容器 `iCloud.com.changliwen.nastart`、分离 `NastartTV.Debug.entitlements` / `NastartTV.entitlements`、补齐 `PrivacyInfo.xcprivacy` 与 `Info.plist`，验证双端无签名 Release Archive 编通、Debug 开关剥离、及全量 `NastartTests`（含 505 项 `PlaybackNextCoreTests`，871 执行 / 2 跳过 / 0 失败）与 `NastartTVTests`（83/83 0 失败）。详单见 [T15 离线 Release 报告](../archive/handoffs/2026-12/GEMINI-2026-12-02-T15-OFFLINE-RELEASE-READINESS.md)。当前仅剩需付费团队与物理真机解锁/归位解锁的在机验收与发布项。

2026-12-02 **Phase 2 Wave 3B（`T13` + `T14`：三主题/对比度/确认收口与文案/多语言全对齐）20 处改动已验证并部署至 `iPad A16` 与 `Apple TV 4K`，Phase 2 全波次代码与离线校验收口（`iPhone 13` 未配对、`iPhone 18` 外出未动）**：
- `NetworkMediaTests`（407 执行/6 跳过/0 失败）、`NastartTests`（跳过 `PlaybackNextCoreTests`，366 执行/1 跳过/0 失败，含 `testWave3BIntegrationsAndLocalizationParity`）与 `NastartTVTests`（83/0 失败）全通过；签名 `Nastart.app`（`e1d28936…`）与 `NastartTV.app`（`8415bc92…`）分别保留覆装 `iPad A16`（`29/29`）与 `Apple TV 4K`（`19/19`）并核验启动截屏；详情见 [Wave 3B 交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-W3B-UI-LOCALIZATION.md)。下一步待 `iPhone 13` 配对补装实测与 `iPhone 18` 归位进入 Phase 3（`T15`）。

2026-12-02 **Phase 2 Wave 3A（`T12`：`A-P1-09` Apple TV tvOS 播放对齐与 Plus 主题门禁）8 处 tvOS 改动已集成验证并部署至 `Apple TV 4K`（`iPad A16` / `iPhone 13` 维持 `00b44ffe…`，`iPhone 18` 外出未动）**：
- 已完成音频自签名元数据 TLS 锚定与 TOFU 校验、Plex 停止状态与音轨/字幕断点同步、`TVPlayerControlsModel` 轨道偏好恢复、`TVEmbyDetailView` 本地断点融合、能力门控 HDR/字幕面板，以及 tvOS Plus 主题门禁强制回落；`NastartTVTests` **83/83 通过（0 失败）**，签名 `NastartTV.app/NastartTV`（`71cf42a0…`）保留覆装 `Apple TV 4K` 并通过 19 项偏好一致性及 4K 启动截屏核验；详单见 [Wave 3A 交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-W3A-TVOS-PARITY.md)。下一阶段为 Wave 3B（`T13` + `T14`）。

2026-12-02 **Phase 2 Wave 2B（`T11`：`A-P1-07` + `A-P1-08` iOS/iPadOS 音视频播放器核心与交互收口）10 处文件改动已集成验证并部署至 `iPad A16` 与 `iPhone 13`（`Apple TV` 未动、`iPhone 18` 外出未动）**：
- `iPhone 17e` 模拟器定向 `56/56`（含新增 3 项）与 `PlaybackNextCoreTests` `505` 项（1 既跳过，0 失败）全部通过；签名包 `Nastart.app`（`00b44ffe…`）已保留数据覆装 `iPad A16`（PID `7487`，`29/29`）与 `iPhone 13`（PID `30711`，`38/38`）并完成 `iPhone 13` WDA AirPlay/菜单核验；下一步按 [全盘优化工作计划](MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md) 推进 Wave 3（`T12` / `T13` 尾项 / `T14`）。详情见 [Wave 2B 月度交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-W2B-PLAYBACK-ENGINE-PARITY.md)。

2026-12-02 **Phase 2 Wave 2A（`T09` + `T10` / `A-P1-06`：媒体库检索、分页、专辑展开与 Plex 续播时间戳对齐）12 处文件改动已集成验证并部署至家内三机（`iPhone 18` 外出未动）**：
- `NetworkMediaTests` `20/20`、`iPhone 17e` 模拟器 `NastartTests` `30/30` 全部通过；签名包 `Nastart.app`（`30386a29…`）与 `NastartTV.app`（`09f076ad…`）已保留数据覆装 `iPad A16`（`29/29`）、`Apple TV 4K`（`19/19`）、`iPhone 13`（`38/38`）并完成 `iPhone 13` WDA `AudioStationTrackCollectionView` 检索验证，详情见 [Wave 2A 月度交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-W2A-MEDIA-LIBRARIES.md)。

2026-12-02 **Phase 2 Wave 1（Batch S1/S2：`T07` 同步调度、`T08` SFTP 并发/越根/取消、`A-P0-04` 默认传输收紧）9 处文件改动已集成验证并部署至家内三机（`iPhone 18` 外出未动）**：实现 `CloudSyncStore` 绑定写路径防抖同步、同步中编辑追随重同步与 Plus 到期即时拦截，修复 `SFTPMediaResource.StreamWorker` 并发首读双开/漏句柄与中间符号链接逃逸、`SFTPNIOChannelStream` 即时任务取消，以及 `PlexStore` / `AudioStation` 缺省传输策略。`NetworkMediaTests` 96/96（0 失败；6 项 SMB 环境跳过）与 `iPhone 17e` 48/48 全过；新版 `ed78a716…`/`1ff37494…` 已保留覆装 **iPad A16**（PID `7357`）、**Apple TV 4K**（PID `6449`）与 **iPhone 13**（PID `30432`）并截屏确认拉起；产品额度型 Plus 门控待拍板，SMB 越根 blocker 继续独立追踪，后续接续 Wave 2（`T09`/`T10`/`T11`）。 [S1/S2 交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-S1-S2-CLOUDSYNC-SFTP-AND-SECURITY.md)

2026-12-02 **Phase 1（`B-01` / `A-P1-08` 真机实证）与 Phase 2 第一批核心修复已集成验证并部署至家内三机（`iPhone 18` 外出未动）**：修复 `AudioPlayerMoreMenu` iOS 16 嵌套菜单无法展开（`B-01`）与 `"audio.player.more_menu"` 标签错配（`A-P1-08`），合入 `T07` 核心排序与门控（先拉取 `syncNow` 再执行检测、校验 `entitlementStore.canUse(.iCloudSync)`、`CloudSyncStore` 全域成功后才更新 `lastSuccessfulSyncAt`）、`A-P0-02`（iOS/tvOS `Navidrome` 越界守卫）、`A-P0-04`（AudioStation 会话释放与 POST 表单登录、Jellyfin 登出清 `fallbackEndpoints`）、`A-P1-06`（Emby `disconnect()` 去锁）、`A-P1-09`（tvOS 队列完播退场）及 `A-P3-01`（`MediaServiceViews` 动态标题）。最终 `NetworkMediaTests` 11/11、`iPhone 17e` 46/46 与真机双端包 `e4ebda50…`/`8a2d5c9f…` 全过，完成 **iPad A16**（PID `7340`，29 键全等）、**Apple TV 4K**（PID `6423`，19 键全等）与 **iPhone 13**（PID `30383`，38 键全等）保留覆装，并在 **iPhone 13** 实机通过 `Audio Station → 周大侠` WDA 闭环验通 `B-01` 与 `A-P1-08`。后续接续 Phase 1 剩余验证（`T06` 60 秒/日历、Agent 配对码实测、多曲定时到点暂停、`P2 #7`）及 Phase 2 余项。 [本批交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-PHASE1-V1-AND-FIXES.md)

2026-12-02 **Phase 0（Batch U0）Debug Plus 调试解锁与「流光 / 栈列」三主题全端验真已完成并部署至家内三机（`iPhone 18` 随用户外出）**：制定全局分阶段路线 [MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md](MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md)；并在 `#if DEBUG` 下为 `EntitlementStore` 与 `TVPlusView` 补全页内「调试模式 · 模拟 Plus 会员」切换开关（Release 零编译），修复 `PlusView` 读 `plusStatus` 错位、`.commandCenter` 深色模式下指标轨白字白底缺陷与三主题卡片预览失真。`iPhone 17e` 模拟器 30/30 通过，iOS/tvOS Release 编译通过；签名版 `Nastart.app`（`76d7dd9d…`）与 `NastartTV.app`（`8935bfdc…`）已保留数据覆装 **iPad A16**（PID `7283`，28 键不变）、**Apple TV 4K**（PID `6383`，18 键不变）与 **iPhone 13**（PID `30334`，35 键不变；WDA 实拍验通 Debug Plus 与栈列/流光浅深色切换后恢复原配置）。下一步接续 Phase 1（吸收 UI 微调 + 在位三机功能复验闭环）。 [UI 与 U0 交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-CLAUDE-UI-AND-AGENT-OVERHAUL.md)

2026-12-02 **路线 A 第一轮全端 UI 重塑（Claude v0.1 规范）与 Agent 四步引导已完成开发、模拟器验证并已保留数据实装至全部四台真机**：动工前已打本地回退锚点 `checkpoint/pre-claude-ui-2026-12-02`（`c71da95`）。保留清流/流光/栈列三主题，完成暖米白/深黑单色色板与黑白反色胶囊体系、双档胶囊与 `24pt` 卡片、Agent 四步×三选一卡片×`show-config` 引导×6 格 OTP、启动台「一屏一主角」+ 半高 Sheet 收纳、「我的」三分组与第三方许可应用内查验、iPad 侧栏保活、3 行骨架屏/统一空态/浮动 `···` 浮卡、播放器控制条右端收拢以及 Apple TV 顶栏同高满 pill 胶囊与 `220pt` 分类大卡重塑。基于 `6e2e50f1` 签名打包 `Nastart.app`（`a08b47c8…`）与 `NastartTV.app`（`e51febf5…`）并已全部保留偏好覆装及无参拉起核验：**iPad A16**（`26.6`，PID `7261`，28 Nastart 键全等）、**iPhone 13**（`16.3.1`，PID `30288`，35/35 键全等且媒体组可见 Jellyfin）、**iPhone 18 Pro Max**（`27.0`，PID `47199`，37 键全等且 `connect.remembered.host` 原域名+端口不变）与 **Apple TV 4K**（`27.2`，PID `6369`，18/18 键全等），实屏截屏均已落地核对。待用户真机交互目视定版后接续 T07–T12、T14。 [UI 重塑交接](../archive/handoffs/2026-12/GEMINI-2026-12-02-CLAUDE-UI-AND-AGENT-OVERHAUL.md)

2026-12-02 **音频复播缺陷返工（iPhone 18 `5f5b679a` 会话释放后无响应）已完成源码修复与双端模拟器验证**：定位为有历史断点后再次点击推送子视图曲目或「播放全部」，`.confirmationDialog` 仍挂载于已被遮挡的父视图导致弹窗不出现且起播挂死，并一并修复 `NavidromeLibraryView` 同模式隐患及 `GreenfieldPlaybackPresenter.Coordinator` 在音频 `present`/`dismiss` 动画与弹窗收起竞态下的 `closePending` / 重试保护。`iPhone 17e` 模拟器 24/24 与 `iPad (A16)` 19/19（含 2 项新增复播回归）全过，待 Muse 重签在 iPhone 18 复验复播、断点续播与睡眠定时。 [P0-P3 优化交接](../archive/handoffs/2026-12/GEMINI-2026-12-01-UI-BASELINE-P0-P3-FIXES.md)

2026-12-02 **P2 #6 返工（iPhone 13 启动台 Jellyfin 位于「其他」区）已完成源码修复与模拟器回归**：对照 `caa3a787` 双机实拍确认 13 仅因历史 `serviceVisibilityOverrides` 显式隐藏造成 `9+34=43`，且管理页与抽屉纯字母排序将已手动隐藏 Web UI 埋没于无端点系统服务之后。已在 `LaunchpadDefaultVisibilityPolicy`、`LaunchpadServiceManagementView` 与 `OtherDiscoveredServicesDrawer` 置顶展示并标注「已手动隐藏」服务；`iPhone 17e` 定向 22/22 通过，转 Muse 重签并复验恢复至「媒体」分组。 [P0-P3 优化交接](../archive/handoffs/2026-12/GEMINI-2026-12-01-UI-BASELINE-P0-P3-FIXES.md)

2026-12-01 **UI 基线（`528e4eef`）P0–P3 十项优化已完成代码集成与双端模拟器回归**：定位 iPhone 13 `AudioStationLibraryView` 播放闪退为 `@EnvironmentObject AppPlaybackHost` 缺失导致 `SIGTRAP`，统一改为 `@Environment(\.appPlaybackHost)`（同步覆盖 `NavidromeLibraryView`）并在 `AppTabRootView` 补注 `.environmentObject`；完成「我的」第 7 行图标底板对齐、事项「Agent 配对/存储空间」标题与 Debug 换行优化、电影详情清洗片名优先、`NastartReadableWidth` iPad 自适应宽屏、域登录下 Jellyfin 纳入 Launchpad 兜底、「添加 NAS」My Servers 风格重组（保留原鉴权模型）、Audio Station 专辑过滤 `year == 0` 与 Jellyfin 搜索键盘避让。`NetworkMediaTests` 402 项（6 跳过，0 失败）、`iPhone 17e` 16/16 及 `iPad (A16)` 32/32 模拟器通过；源码交由 Muse 重签并开展真机验收。 [P0-P3 优化交接](../archive/handoffs/2026-12/GEMINI-2026-12-01-UI-BASELINE-P0-P3-FIXES.md)

2026-12-01 **T06 iPad 验收通过、`d92ac07a` iPhone 13 独有三项失败与日历/同日延后语义已完成返工修复**：`d92ac07a`/`529fffb2` 在 iPad A16（iPadOS 26.6）全过，而在 iPhone 13（iOS 16.3.1）上因 `ENABLE_DEBUG_DYLIB = YES` 下 `ios-deploy` 覆装未替换 `Nastart.debug.dylib`，导致实跑仍是 T05 旧码；同时核实 iPad `.popover` 压窄裁切 `UICalendarView` 周日列、同日目标「延后 1 天」被 `23:59:59` 钳制。Gemini 已改 `project.pbxproj` 显式设 `ENABLE_DEBUG_DYLIB = NO`、Debug 15 秒文案改 `Text(verbatim:)`、日历关闭装饰并实现 `sizeThatFits`（`>= 356pt`）、`snoozeTask` 同日目标延后至明天同时间且取消静音（预期），并让 `ReminderNotificationScheduler.reconcile` 先等待活跃 `schedulingTasks`。`TaskAutomationTests` 8/8 与 iOS 模拟器 228 项（1 既跳过，0 失败，含 `TaskNotificationTests` 11/11）通过；待 Muse 重签复验 13 与 iPad，下一步推进 T07。 [T06 返工交接](../archive/handoffs/2026-12/GEMINI-2026-12-01-AUDIT-T06-REWORK-FIXES.md) · [T06 13 验收](../archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T06-IPHONE13.md) · [T06 iPad 验收](../archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T06-IPAD.md)

2026-12-01 **T05 双机真机已通过（`e5b520b5`），T06（自动检测与通知调度，A-P1-03 / A-P1-05 事项部分 + 「访问位置」标题小修）已完成代码集成与离线回归**：Muse 在 iPhone 13 / iPad A16 确认 T05 主项通过（4 切网/119 暂无蜂窝窗；发现「添加 NAS」缺字面「访问位置」标题）。Gemini 在主工作区完成 T06：移除 `reload(from:)` `.unknown` 后立即跑 `runTaskAutoDetection(connectionStore: nil)`、`runLiveAutoDetection` 先刷新 DSM 且在断连/无网时不改动现有事项、LAN 会话补查 `primaryDomain`、打开 `certificateUntrusted` 链路、外网域名/证书故障合并同类服务告警、原周期内保留 Snooze、`ReminderCreateView` `< 48h` 证书置 `0` 天且保留有效提醒日、`TaskDetailView` 实时绑定静音并展示日内具体时间、`ReminderNotificationScheduler` 追踪 `reconcileTask` 并消除权限竞态及取消后迟到通知，并显式标明 Debug 15 秒通知与补齐「访问位置」标题。`TaskAutomationTests` 8/8 与 iOS 模拟器 227 项（1 既跳过，0 失败，含 `TaskNotificationTests` 10/10）全过；待 Muse 重签真机验收（B-03 / B-05），下一步代码推进 T07。 [T06 交接](../archive/handoffs/2026-12/GEMINI-2026-12-01-AUDIT-T06-AUTO-NOTIFICATIONS.md) · [T05 13 验收](../archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T05-IPHONE13.md) · [T05 iPad 验收](../archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T05-ENDPOINT-BROWSER-IPAD.md)

2026-12-01 Muse 已在 `2550c2e2` 上通过 T04 返工（iPhone 13 清理 `nastart-agent-spk-agent-1` 既存告警与 iPad 无新误报；Agent 配对仍待用户提供配对码）。**T05（A-P1-04 DSM/服务部分、A-P1-05 文件/设备部分）已合入主工作区**：完成 `ServiceEndpointOverrides` 多 NAS 作用域隔离与旧键迁移、覆盖端点健康探活、Tailscale/CGNAT/单标签主机及 `accessLocation` UI 选择、Wi-Fi→蜂窝清除失效 `lanAddress`、手动 `force: true` 刷新抢占与 `LaunchpadView` 去重探活、`code 119` 会话重建单次重试、25,000 条目录截断提示、`FileBrowserView` 误空/空子目录重刷/父路径搜索与外部打开修复，以及 `DeviceStatusView` 真实诊断与 `AgentStatusView` 15 分钟 `.stale` 定时器。模拟器 33/33 通过；待 Muse 重签真机验收 T05，代码侧下一批推进 T06。 [T05 交接](../archive/handoffs/2026-12/GEMINI-2026-12-01-AUDIT-T05-ENDPOINT-BROWSER.md) · [T04 13 验收](../archive/handoffs/2026-12/MUSE-2026-12-01-AUDIT-T04-REWORK-IPHONE13.md)

2026-12-01 T02 已合入，钥匙串原地更新，缺项新增，重复项重试更新，失败保留旧 key。NetworkMedia 分批执行 395 项，6 跳过、0 失败。Muse 用签名 Debug 包 `3176c582` 在 iPhone 13、iPad A16 验过重开读取。首次保存、替换及删除以隔离真实 Keychain 宿主测试通过，双机有真实 TMDB 凭据，本轮跳过写删。 [合入和签名交接](../archive/handoffs/2026-12/CODEX-2026-12-01-AUDIT-T02-INTEGRATION-SIGNED-DEBUG.md) · [双机回传与隔离证据](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-AUDIT-T01-T02-DEVICE-ACCEPTANCE.md)

2026-12-01 iPhone 13 包 `0761620a` 的 B-02 双页签读数及持久化已验，延时方向待录屏，SRT／ASS 和 PiP 等仍开放。B-03 日历与 60 秒窗口机制通过，60 秒横幅未抓到；15 秒 Debug 横幅实弹后进入提醒详情。其余附带观察已归 T04／T06／T11／T14，保留症状和待取证范围。 [Muse 验收](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-B02-B03-IPHONE13-ACCEPTANCE.md) · [总表](GLOBAL-AUDIT-AND-OPEN-ITEMS-CHECKLIST-2026-12-01.md)

2026-12-01 T01（A-P0-03）双机已验取消、下滑和连接失败后回填。iPhone 13 用受控错密码，iPad 为一次实际 2FA 失败。隔离宿主验证两种关闭记忆设置的 Keychain 删除与偏好提交回调顺序。成功提交后的实际表单与冷启回填未走查。T03 在同源工作树有独立候选，证书拒绝静默替换、WebDAV 信任锚及 DSM 自有会话回收的协议定向 24/24、iOS 宿主 2/2 通过。 [双机回传与隔离证据](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-AUDIT-T01-T02-DEVICE-ACCEPTANCE.md) · [T03 候选](../archive/handoffs/2026-12/CODEX-2026-12-01-AUDIT-T03-TRUST-START.md)

2026-12-01 `iPhone 13` 真机（`335e34cc`）实测通过 `PX-08`（`《功夫》` PGS 四档缩放实时生效）与横屏 `PX-09`（上移/下移 3 次无裁切），并修复 `.subtitles` 面板横屏超界与误触问题：拆分为「`轨道` | `样式与微调`」双页签，所有字号、垂直位置读数与延时数值读数在横屏 `276pt` 内免滚动全部可见（同步确认 `iPhone 13` 本机《功夫》延时无残留）。Xcode 26.6 47/47 通过；最新包 `0761620a…` / `ef820310…` 已保留覆盖并核对 `iPad A16`（27/27）、`iPhone 18 Pro Max`（35/35，`connect.remembered.host` 不变）与 `iPhone 13`（USB，34/34），待补测 `PX-10`、SRT/ASS 文本字幕、竖屏与 PiP。 [iOS 字幕调优交接](../archive/handoffs/2026-11/CODEX-2026-11-30-IOS-SUBTITLE-TUNING-PX08-09-10.md)

2026-11-30 关闭播放器第 5 件 **G1**（`iPhone 13` 改用 WDA 原生 `doubleTap` 竖屏坐标 `(195,633)` / `(195,211)` 实测媒体库《功夫》右 `+10s` 与左 `-10s` 及 HUD 均通过，确认原 `(633,195)` 系坐标系横竖越界，代码无需改动）；第 6 件 **S1** 当前 `iPhone 13` 已停在音频「更多」菜单待用户手指点按确认「> 睡眠定时」子菜单能否展开。

2026-11-30 完成 iOS / iPadOS 视频字幕大小缩放（`PX-08`）、垂直偏移（`PX-09`）与时间延迟微调（`PX-10`）落地，并清理长期存在的 1 项 `NonPlaybackPolicyTests` `MediaRangePolicy` 过期断言：`VideoPlayerInteractionPolicy` 提供全局字号/垂直位置（含跨线程 PiP 快照）与按视频保存的 `±0.5s` 延时；`SharedBuiltInPlayerView` `.subtitles` 面板支持实时调节与重置，`PlaybackSubtitleViewport`、`CJKSubtitleOverlayModel`、`GreenfieldKSPlayerRenderer`（seek/切轨保持）及 `GreenfieldPiPSubtitleCompositor` 同步生效。Xcode 26.6 回归 245 项执行（1 既跳过，0 失败）全过，已构建签名 `Nastart.app`（`335e34cc…` / `3f90e64c…`）；为避免与 Muse 正在进行的 `iPhone 13` 现场测试冲突，真机部署与验收待本轮后执行。 [iOS 字幕调优交接](../archive/handoffs/2026-11/CODEX-2026-11-30-IOS-SUBTITLE-TUNING-PX08-09-10.md)

2026-11-30 完成第 6 号 §B1 F1 跟进小修（新建提醒日历选定日期自动收起）：针对 `63417add` 在 `iPhone 13` 上 `.compact` `DatePicker` 选完日期后弹窗不收起、遮挡「提前提醒」步进器的体验问题，在 `TasksView.swift` 的 `ReminderCreateView` 中改用受控 `Button` + `.popover` 与基于 `UICalendarView` 的 `ReminderCalendarPopoverPicker` / `ReminderDateSelectionHelper`，仅在点选日历具体日期后自动写回并收起弹窗（`#available(iOS 16.4, *)` 保持 popover，兼容 iOS 16.3.1），未修改日期时间计算与 0 天 60 秒/15 秒调试通知逻辑。`LaunchpadAgentHealthTests` + `TaskNotificationTests` 14/14 通过；`Nastart.app`（`3e01ae3f…` / `c512829d…`）已覆盖 iPad A16（28/28）与 iPhone 13（USB，33/33），待 Muse 复验。 [F1 日历自动收起交接](../archive/handoffs/2026-11/CODEX-2026-11-30-F1-DATEPICKER-AUTO-COLLAPSE.md)

2026-11-30 完成第 6 号 §B1 F1（1 分钟/15 秒本地通知送达测试入口与点击通知直达「事项 → 待处理」）：放宽 `ReminderCreateView` 提前天数下限至 `0` 天（今日提醒 `60s` 试触）、新增 `#if DEBUG` 「测试本地通知（15 秒后送达）」入口并打通 `NastartAppDelegate` / `AppTabRootView` / `TasksView` 冷热态点击通知直达「待处理」分段。`LaunchpadAgentHealthTests` + `TaskNotificationTests` 13/13 通过；最新 `Nastart.app`（`63417add…`）已覆盖 iPad A16（28/28）与 iPhone 13（USB，33/33），待 Muse 实测真机通知弹出与点击跳转。 [F1 通知送达交接](../archive/handoffs/2026-11/CODEX-2026-11-30-F1-QUICK-NOTIFICATION-DELIVERY.md)

2026-11-30 统一并修正 DS918+ 三端存储占用百分比（§B3）：核查实机快照确认 iPhone 13 `4%` 源于 `AgentSnapshotMerger` 以容器 `disk_usage("/")`（`20.05 GB / 469.01 GB`）覆盖了 DSM 主卷、iPad 与 Apple TV `16%` 源于 `SYNO.Storage.CGI.Storage` 全卷求和（`4.6 TB / 28 TB`），且 Apple TV `TVTasksView` 存在 `0...100` 当 `0...1` 换算隐患。已在 `NetworkMedia` 新增 `DSMStorageMetrics` 统一选取 `volume_1`、修正 `DSMClient`/`TVDSMClient`/`AgentClient`/`TVNASViews`；`TaskAutomationTests` 4/4、iOS 定向 13/13 与 `NastartTVTests` 82/82 通过，iPad A16 更新 `6e9f6202…` 后实测刷新为 `375 GB / 7.0 TB`（`5.25%`），iPhone 13 与 Apple TV（`0f81e7a2…`）均已完成保留覆盖。 [存储指标统一交接](../archive/handoffs/2026-11/CODEX-2026-11-30-STORAGE-METRICS-UNIFICATION.md)

2026-11-30 已完成 §B3 Agent 连接翻转与 iPad 未配对明确化修复：定位到每 15 秒 DSM 心跳不断延后 `refreshForForeground` 同时未对 Agent 保活、`.stale` 被 `runTaskAutoDetection` 判作离线以及单次瞬态错误直接擦除 `lastSeenAt` 四重根因，且核实 `StoredAgentConnection` 属单端本地钥匙串不跨 CloudKit 同步。已在 `AgentClient` 与 `AppDataStore` 加入退避重试、HTTP 局域网备用地址、5 分钟保活、2 次瞬态失败防抖及实时巡检探活，并在 `TasksView` / `AgentStatusView` 区分「未配对」（直跳 `AgentSetupGuideView`）与「未连接 / 待刷新」。`LaunchpadAgentHealthTests` + `TaskNotificationTests` 12/12 与 `TaskAutomationTests` 3/3 通过；`Nastart.app`（`572cc654…`）已覆盖 iPad A16（28/28）与 iPhone 13（33/33）。 [Agent 稳定性与配对交接](../archive/handoffs/2026-11/CODEX-2026-11-30-AGENT-STATE-STABILITY-AND-PAIRING.md)

2026-11-30 修复第 6 号真机验收 §B2 F2（「延后 1 天再次提醒」错误将 `targetDate` 改写为明天而导致下次提醒倒退进过去的问题）：在 `TaskAutoSnapshotRecord` / `TaskItem` 新增 `nextReminderOverrideAt` 并修改 `AppDataStore.snoozeTask(_:days:now:)`，未来目标保持 `targetDate` 不变、仅推进下次提醒 `+N` 天，并补充 `testSnoozeOneDayKeepsTargetDateAndAdvancesNextReminderByOneDay`。`TaskAutomationTests` 3/3、`TaskNotificationTests` 3/3 与 `NastartTVTests` 82/82 通过；`Nastart.app`（`7b697d4e…`）已覆盖 iPad A16（28/28）与 iPhone 13（USB，33 键），`NastartTV.app`（`acffcf4f…`）已覆盖 Apple TV（18/18）。 [延后日期修复](../archive/handoffs/2026-11/CODEX-2026-11-30-SNOOZE-DATE-FIX.md)

2026-11-30 第 7 号大目标（Apple TV 功能对照）已完成核心代码集成与在位三台真机覆盖部署：`NetworkMedia` 抽出 `TVSubtitlePreferences`、`TVHDRPreferences` 与 `SidecarSubtitleMatcher`；Apple TV 新增原生 `TVEmbyView` 与 `TVAccountVault` 隔离并在服务发现和「连接管理」接入 Emby/Plex/Navidrome 入口；Jellyfin 补全收藏筛选与详情「收藏 / 标为已看」操作及方向焦点映射；播放器接入 DSM 文件同目录外挂旁路字幕（`10_000+`）、断点音字幕还原、遥控字幕字号/位置/`±0.5s` 微调及 KSPlayer/AVPlayer HDR 动态范围输出策略与「我的 → 播放器」全局设定。`NetworkMediaTests` 定向 29/29 与 `NastartTVTests` 82/82 通过；`NastartTV.app`（`d0fffd68…`）已装并拉起 Apple TV（18/18），`Nastart.app`（`639dbce8…`）已装并拉起 iPad A16（28/28）及 USB 安装 iPhone 13（33 键）；iPhone 18 Pro Max 外出待补装，真实 TV HDR/外挂字幕/Emby/Jellyfin 收藏实机验收由 Muse 接续。 [TV 功能对照交接](../archive/handoffs/2026-11/CODEX-2026-11-30-APPLE-TV-FUNCTION-PARITY.md)

2026-11-30 第 6 号大目标（事项与通知）已完成 iOS、iPadOS 与 tvOS 全端代码集成、单元测试与三机覆盖安装：`NetworkMedia` 新增 `TaskReminderPolicy`、`TaskAutoDetectionEngine`（证书/域名/Agent/存储 `85%/95%`/离线服务巡检与自动归档）及 `SyncedTaskWorkspacePayload`；iOS 重构 `ReminderNotificationScheduler`（`UNUserNotificationCenter` 授权/秒级调度/静音·完成·过期·删除清理 pending 与 delivered）并接入 `NastartAppDelegate` 前台横幅及点击跳转、`DSMDataSnapshot` 自动巡检与 `TasksView` 权限横幅/延后 1 天；Apple TV 新增 `NastartTasks` 同步（独立于激活服务同步契约）、`tv.tasks.local.v1` 迁移与 `TVDSMClient.statusSnapshot()` 巡检。`TaskAutomationTests` 3/3、`NetworkMediaTests`（跳过挂起的 redirect 用例）388 项（6 跳过，0 失败）、`NastartTVTests` 80/80 通过，`TaskNotificationTests` 2/2 与 `NonPlaybackPolicyTests` 198 项（1 既跳过，1 既有 `MediaRangePolicy` 失败）完成。`NastartTV.app`（`61bdcc14…`）已覆盖拉起 Apple TV（18/18），`Nastart.app`（`dbb6eb65…`）已覆盖拉起 iPad A16（28/28）及 USB 覆盖 iPhone 13（33 键）；iPhone 18 Pro Max 离线待补装，真机通知/自动巡检验收与第 7 号（Apple TV 功能对照）待接续。 [事项与通知交接](../archive/handoffs/2026-11/CODEX-2026-11-30-TASKS-AND-NOTIFICATIONS.md)

2026-11-30 第 5 号大目标（SFTP + FTP/FTPS 闭环）已完成 iOS、iPadOS 与 tvOS 全端代码落地、协议/加密握手回环单测及三台真机安装：为 FTPS 新增 `NetworkMediaTLSAnchorRegistry` 衔接 `CertificatePinStore` 并关闭 `FTPWire` TLS 会话复用（消除二次连接误报 `tlsUnverified`）；在 `NetworkMedia` 实现纯 Swift SFTP v3 客户端与 `SFTPMediaResource` 分片流式读取、在 `LibraryViews` 加入 SFTP 表单与 SSH SHA-256 TOFU 指纹弹窗，并在 iOS/tvOS 通过 `NIOSSHSFTPTransport` 与 `SFTPHostKeyStore` 注册启用。`NetworkMediaTests` 386 项（6 跳过，0 失败）、`NastartTVTests` 79/79 通过；`NastartTests` 全量 824 项中 `SFTPTransportTests` 4/4 通过（既有 `NonPlaybackPolicyTests` 1 项失败；并发下 `PlaybackNextCoreTests` 1 项失败但单独复跑通过）。`NastartTV.app`（`626df8e6…`）已覆盖拉起 Apple TV（19/19），`Nastart.app`（`8c5d3b51…`）已覆盖 iPad A16（29/29，已拉起）与 iPhone 18 Pro Max（33/33，锁屏未拉起）；iPhone 13 USB 因 `AMDeviceValidatePairing (0xe800000b)` 阻塞待解锁重信后补装 `8c5d3b51…`，真实 FTPS/SFTP 服务端实测待现场验收，下一步可推进第 6 号（事项与通知）。 [SFTP 与 FTPS 交接](../archive/handoffs/2026-11/CODEX-2026-11-30-SFTP-AND-FTP-CLOSURE.md)

2026-11-30 第 4 号大目标第 3 件（Plex）已完成 iOS、iPadOS 与 tvOS 全端代码落地、单测与四机部署：新增纯 Swift `PlexClient`（`plex.tv` PIN/OAuth 授权与服务器发现、直连令牌校验、影视分类与剧集下钻、继续观看、Direct Play / HLS 转码与 `/:/timeline` 上报），接入 iPhone/iPad `PlexLibraryView`（代理隐藏令牌与失败 HLS 回落）与 Apple TV `TVPlexView`（`plex.tv/link` PIN 码 + 二维码 + `TVPlaybackSourceAdapter.plex`）及全端服务入口与凭证隔离。`NetworkMediaTests` 380 项（6 跳过，0 失败）、`iPhone 17e` 52/52、`Apple TV 4K` 79/79 全过；`NastartTV`（`414acf45…`）已装并拉起 Apple TV（18/18），`Nastart`（`7649b9e4…`）已装 iPad A16（28/28，已拉起）、iPhone 18 Pro Max（32/32，已拉起）与 iPhone 13（33/33）。第 4 号大目标代码侧收口、真实服务实机连调待现场验收；下一步推进第 5 号大目标（SFTP + FTP/FTPS 闭环）。 [Plex 交接](../archive/handoffs/2026-11/CODEX-2026-11-30-OTHER-MEDIA-PIECE-03-PLEX.md)

2026-11-30 第 4 号大目标第 2 件（Navidrome / Subsonic 与完整音乐队列）已完成 iOS、iPadOS 与 tvOS 全端代码落地、单测与四机部署：在 `NetworkMedia` 实现纯 Swift `SubsonicClient` 与 `SubsonicMusicQueueStore` 并打通 `MediaServiceDiscovery` 音乐服务原生入口；扩展 `OrderedPlaybackQueue` 支持 `append` / `insertNext` / `move`（含 iOS `NowPlayingListView` 拖拽调序与 tvOS 遥控队列操作）；接入端点隔离 `KeychainStore` / `TVAccountVault` 及全端原生库/播放链路。`NetworkMediaTests` 378 项（6 跳过，0 失败）、`iPhone 17e` 48/48、`Apple TV 4K` 79/79 全过；`NastartTV`（`67e1fb42…`）已保留覆盖 Apple TV（18/18，已拉起），`Nastart`（`81ceed54…`）已覆盖 iPad A16（28/28，已拉起）、iPhone 18 Pro Max（32/32，已拉起）与 iPhone 13（33/33）。真实 Navidrome 服务实机播放与队列恢复待现场验收；第 4 号大目标后续可推进第 3 件（Plex）。 [Navidrome 交接](../archive/handoffs/2026-11/CODEX-2026-11-30-OTHER-MEDIA-PIECE-02-NAVIDROME-SUBSONIC.md)

2026-11-29 播放器基础功能第 6 件（全端睡眠定时）已完成代码接入与真机覆盖：在 `NetworkMedia` 实现共享 `PlaybackSleepTimer`（15/30/60 分钟倒计时与「播完当前后停止」，到期后暂停当前音视频、阻断队列自动前进并清理锁屏 `MPNowPlayingInfoCenter`），并接入 iPhone / iPad / Apple TV 音视频播放器控制界面。`NetworkMediaTests` 372 项（6 既跳过，0 失败）、`iPhone 17e` 51/51、`Apple TV 4K` 78/78 全过；最新 `NastartTV`（`f892a575…`）与 `Nastart`（`a476253f…`）已保留偏好覆盖 Apple TV（18/18，已拉起）、iPad A16（28/28，已拉起）、iPhone 18 Pro Max（31/31，已拉起）与 iPhone 13（32/32，锁屏待点开）。 [第 6 件交接](../archive/handoffs/2026-11/CODEX-2026-11-29-PLAYER-BASICS-PIECE-06-SLEEP-TIMER.md)

2026-11-29 NAS 服务自动嗅探与防遗漏展示已在 Agent、`NetworkMedia`、iPhone/iPad 与 Apple TV 全面落地：新增 `ServiceWebUIProber` 识别 Docker 白名单标签（含 Unraid 模板）、跳过纯基础设施镜像，并对未命中的可疑 Web 容器及反向代理端做无凭据只读 HTML `<title>` 探测与自动置顶，同时在各端启动台底部增加「其他已发现服务与容器」防遗漏抽屉及详情页脱敏适配指纹导出。Agent 35/35、`NetworkMediaTests` 369/369（6 既跳过）、`Apple TV 4K` 77/77 全过，`iPhone 17e` 245/246 通过（含所有嗅探/缩略图/音频测试，1 既跳过及 1 无关 `MediaRangePolicy` 失败）；已构建签名包并保留数据部署至 Apple TV（`c7ab0351…`，已拉起）、iPad A16（`98065b81…`，已拉起）、iPhone 18 Pro Max 与 iPhone 13（均已覆盖，锁屏待解锁拉起）。 [自动嗅探与防遗漏交接](../archive/handoffs/2026-11/CODEX-2026-11-29-SERVICE-AUTO-SNIFFING-AND-ANTI-OMISSION.md)

2026-11-29 Apple TV 端长按「文件信息」及同类窄 `.sheet` 弹窗全部改为宽屏 `.fullScreenCover` 并放宽 `TVInformationCard` 路径展示；同时跨端接入群晖 `Audio Station`（显式权限校验、音频直通原流 / 兼容转码设置、封面与歌词 JSON 解包），在 iPhone、iPad、Apple TV「存储与媒体」（与 Jellyfin 同级）和 Launchpad 均已上线入口。`NetworkMediaTests` 17/17、`iPhone 17e` 46/46、`Apple TV 4K` 76/76 通过，已覆盖安装并拉起四台真机（`NastartTV` `16be7fef…` PID `5090` / `Nastart` `183f8c3f…`）。下一步推进第 6 件（睡眠定时）。 [弹窗与 Audio Station 交接](../archive/handoffs/2026-11/CODEX-2026-11-29-TV-SHEETS-AND-AUDIO-STATION.md)

2026-11-29 Apple TV 端音频舞台完成 Spotify / DS audio 风格重构（专辑封面默认主页、封面/无边框选词跳播歌词/队列三态切换、全宽防挤压底栏），并跨端新增目录封面兜底与专辑取色氛围底图、iPhone 封面下实时歌词预览与 iPad 双栏歌词舞台；iOS 46/46 与 tvOS 76/76 单测通过，最新包 `NastartTV`（`051ee952…`，PID `5072`）与 `Nastart`（`b98fed2b…`）已保留数据安装并拉起至 Apple TV、iPad A16、iPhone 18 Pro Max 与 iPhone 13 四端。下一步推进第 6 件（睡眠定时）。 [Apple TV 与四端音频交接](../archive/handoffs/2026-11/CODEX-2026-11-29-TV-AUDIO-AND-PICTURE-ADAPTATION.md)

2026-11-29 播放器基础功能第 5 件（视频手势与画面比例）完成实现、四端真机保留安装与 iPhone 13 WDA 实机验收（包 `15daf88b…` / tvOS `2f4c7e40…`），修复并复验「填充→拉伸」切换，iPhone 18 与 Apple TV 偏好保持一致；已确认 Apple TV 端尚缺音频队列/歌词/断点与三档画面比例适配，下一步可按需先补 Apple TV 端适配或推进第 6 件（睡眠定时）。 [第 5 件实现](../archive/handoffs/2026-11/CODEX-2026-11-29-PLAYER-BASICS-PIECE-05-GESTURES-ASPECT.md)

2026-11-29 播放器基础功能第 4 件（音频断点续播）完成实现与 iPhone 13 / iPad A16 真机验收（包 `2a4b53cf…`），验证冷重启续播、队列独立断点、从头播放与 iPad 自然播完清零通过；同包已通过本机终端经 Wi-Fi 保留数据更新至 iPhone 18 Pro Max（`iOS 27.0`）并正常启动实见 `DS918+` 在线。下一步推进第 5 件（视频手势与画面比例）。 [第 4 件验收](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-29-PLAYER-BASICS-PIECE-04-ACCEPTANCE.md)

2026-11-29 播放器基础功能第 3 件完成 F3（迷你条遮挡 Tab Bar 及 `NavigationStack` 底部滚动）修复并在 iPhone 13 与 iPad A16 完成真机验收。iPhone 17e 42 项、iPad A16 8 项模拟器通过，真机包 `f2773938…` 验证跨 Tab、底部露白、播放控制、自然结束、控制中心与视频互斥通过（无封面实样与 Jellyfin 剧集留口）。可推进第 4 件（音频断点续播）。 [双机验收](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-29-PLAYER-BASICS-PIECE-03-ACCEPTANCE.md)

2026-11-29 iOS 迷你播放器已接应用级队列、曲目数据和播放会话。iPhone 17e 通过 41 项定向 XCTest，iPad A16 通过 7 项迷你播放器测试。待 Muse 验证真机锁屏命令、实际出声及 iPhone/iPad 底部布局。 [本批回执](../archive/handoffs/2026-11/CODEX-2026-11-29-PLAYER-BASICS-PIECE-03-MINI-PLAYER.md)

2026-11-29 Jellyfin F1 已确认两个目标 MKV 缺有效 EBML 头，服务端、网页和 Mac 原文件探测同败，正常 MKV 对照通过。现有下载和回收站未找到副本，快照未核，真机出画待片源恢复。 [本批取证](../archive/handoffs/2026-11/CODEX-2026-11-29-JELLYFIN-ANSWER-ME-1988-F1.md)

2026-11-28 播放器基础功能第 2 件已接三档循环、随机恢复原序和正在播放列表管理。iOS 模拟器主目标与 34 项定向单测、3 项隔离会话测试通过。CoreSimulator 交互受当前会话阻塞，签名覆盖与真实音视频待 Muse 核验。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-PLAYER-BASICS-PIECE-02-LOOP-SHUFFLE-QUEUE.md)

2026-11-28 播放器基础功能第 1 件的音频队列已由 Muse 在 iPhone 13 验证。锁屏未直接测试，KSPlayer 卡住、AVPlayer 未测、Jellyfin 剧集准备失败，iPad 未装。 [第 1 件真机验收](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-28-PLAYER-BASICS-PIECE-01-QUEUE-ACCEPTANCE.md)

2026-11-28 iOS 音频页简体展示、跳转、自动滚动和音质信息已实现。19/19 单测、iPhone 17e 与 iPad A16 各 1/1 XCUITest 通过。真实 NAS 样本和物理设备待签名包复验。 [本轮交接](../archive/handoffs/2026-11/CODEX-2026-11-28-AUDIO-PLAYER-OPTIMIZATION.md)

2026-11-28 iPad《晴天》共用切换入口随歌词入库出现。已改为独立于时长重绘的单次查询，真机原故障机制待日志闭环。 [本轮交接](../archive/handoffs/2026-11/CODEX-2026-11-28-IPAD-ONLINE-LYRICS.md)

2026-11-28 Muse 用有效 File Station 会话确认 `photo/Private/video/` 的 9 个 MP4 连续两轮 Thumb 均为 HTTP 404，JPG 正常。iOS 已接视频专用抽帧兜底，沿用播放器 File Station 原流 Range 代理与证书策略，10 秒生成预算及现有缓存。目标目录出图、二次打开、图片对照、失败回落和滚动待 Muse 真机验收。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-FILE-BROWSER-VIDEO-THUMBNAIL-LOCAL-FALLBACK.md)

2026-11-28 iOS 独立音频页按旁路 LRC、内嵌、Jellyfin、LRCLIB 选词，并显示标签和内嵌封面。LRCLIB 含时长对照、缓存和静默失败，缓存由现有清理入口管理。iOS Simulator arm64 编译链接、四个单测文件类型检查及 14 项 macOS XCTest 通过。终端覆盖、真实请求和播放页验收待 Muse。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-MUSIC-LYRICS.md)

2026-11-28 DSM 播放和预览下载 URL 已补字面 `+` 表单编码。缩略图新增 Debug 按需诊断，记录 HTTP 状态、类型、字节数与 DSM 错误码。18 项定向 XCTest 通过。Safari 直接 Thumb 请求曾返回 DSM 119，后续由 Muse 用有效会话复核出目标视频 404。两目录播放告警仍待采集。 [前批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-FILE-BROWSER-THUMBNAILS-FOLLOWUP.md)

2026-11-28 iOS 文件浏览器已接 File Station Thumb，视频和图片占用原 36 × 36 点图标位，异步读取内存和磁盘缓存。iOS arm64 编译链接、完整单元测试源码类型检查及 15 项本机定向 XCTest 通过。标准 iOS 测试运行受 CoreSimulator 连接问题阻塞，待 Muse 复跑完整 App 测试并验收 iPhone 13。 [初版交接](../archive/handoffs/2026-11/CODEX-2026-11-28-FILE-BROWSER-THUMBNAILS.md)

2026-11-28 DSM 文件夹路径含字面 `+` 时的 GET 编码已修复，统一作用于 DSM 查询串与 POST 表单。定向 XCTest 修前两项失败、修后五项通过。待 Muse 安装最新包回归 iPhone 13 原复现场景。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-DSM-FOLDER-PLUS-ENCODING.md)

2026-11-28 Agent 接入体验第 3 件已接一行安装、官网 SPK 与脚本构建、五品牌 App 向导。Docker 与 systemd 分支用隔离模拟验证，SPK 结构及 iOS Simulator arm64 源码编译链接通过。当前会话公网 DNS 与 Docker socket 受限，发布和两类干净 Linux 环境验收待续。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-AGENT-INSTALL-WIZARD.md)

2026-11-28 Agent 接入体验第 2 件已加入 iOS 扫码与局域网发现，发布器使用可选 Docker `discovery` 目标，保留既有 Agent 运行路径。22 项本地测试、18 个 QR 解析样本与当前 iOS 目标的 Simulator arm64 编译链接通过。当前会话的 Docker 和 CoreSimulator 受阻，待 Muse 验收真实 Bonjour 广播与 iPhone 13/18 配对。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-28-AGENT-DISCOVERY-QR.md)

2026-11-28 Agent 接入体验第 1 件经 Muse 用 0.5.1 镜像复验 Docker 全部 21 项。DSM SPK 已构建，NAS 侧待复验。 [验收记录](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-28-AGENT-SHOW-CONFIG-ACCEPTANCE.md)

2026-11-27 iPhone 18 Pro Max 已核实原有 USB 开发配对，Xcode 27 Device Hub 和 26.6 对该 iOS 27 设备均无网络勾选框。首轮拔线后设备不可用，CLI 查询超时。Mac Wi-Fi 原关闭 IPv6，已按用户授权启用仅本地链路，USB 重新识别，待再次拔线确认 Xcode 和 WDA 无线可达。 [本轮记录](../archive/handoffs/2026-11/CODEX-2026-11-27-IPHONE18-WIFI-DEBUG.md)

2026-11-26 iOS 已接 Emby 原生入口、独立 Keychain 会话、Views 与 Items 分页、原流优先及协商 HLS、续播和进度上报。Xcode 27.2 模拟器 arm64 产物通过编译链接，定向 XCTest 29 项通过。当前环境无可用本机 Emby 实例且回环与 CoreSimulator 受阻，首帧、API Key 进度写回和整个原生会话待隔离环境验收。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-26-OTHER-MEDIA-PIECE-01-EMBY.md)

2026-11-26 第 3 号大目标第 4 件新增 iOS Release 开发签名归档与导出脚本，版本规则从 `0.1.0/1` 起步。当前免费开发描述文件缺 iCloud capability，正常签名归档中止。无签名 Release 归档、诊断导出和签名结构校验通过，签名缺失三个 CloudKit entitlement，脚本已加入对应核验。两配置的模拟器对照覆盖冷启动、DSM 回环夹具、Agent 未连接、Plus 调试覆盖和同步页。正式 IPA、CloudKit 容器行为、真实商品、Jellyfin 与真机回归待验证。 [构建规则](../development/IOS-RELEASE-BUILD.md) · [本批证据](../archive/handoffs/2026-11/CODEX-2026-11-26-PLUS-RELEASE-PIECE-04-BUILD.md)

2026-11-26 第 3 号大目标第 3 件已交 iOS 致谢页与 90 条依赖记录。Xcode 27.2 Debug 及无签名 Release 构建、包资源离线核对、模拟器中英文导航与 GPL/LGPL 详情实点均通过。KSPlayer 与 FFmpegKit 当前按 GPL v3，MobileVLCKit 随附 LGPL v2.1，`fstatfs` 属于该 SDK 文件读取策略。App Store 分发取舍由用户决定，四个内嵌组件精确版本待供方确认，真机验收由 Muse 接续。 [许可审计](../development/THIRD-PARTY-LICENSES.md) · [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-26-PLUS-RELEASE-PIECE-03-LICENSES.md)

2026-11-26 第 3 号大目标第 2 件已交 iOS 主 App 隐私清单和官网链接。Xcode 27.2 的 Debug 模拟器与无签名 Release archive 构建通过，两包清单校验一致，模拟器 Safari 实点通过。因用户自填 HTTP 地址无法用固定域名单覆盖，ATS 保持现状。待 Muse 签名覆盖并验收。问卷待付费计划开通，诊断原值导出、SDK 文件系统 API 与 TMDB 查询口径列入提交前复核。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-26-PLUS-RELEASE-PIECE-02-PRIVACY.md)

2026-11-26 Agent 第 9-5 件 GitHub Pages 部署验收通过。首次运行的第二次尝试已上传，但部署步骤未找到产物。将三个官方 Pages 操作升级后，`main` 的 `2f83dfb2` 部署成功。用户已开启 Enforce HTTPS。默认地址和自定义域名的 HTTP、HTTPS 入口共 18 次原始路径请求均以自定义域名 HTTPS 200 结束，五页和 CSS 响应与仓库逐字节一致。验收时默认地址首跳仍命中旧的 HTTP 301，第二跳由自定义域名升级为 HTTPS。 [Actions 运行](https://github.com/changlwtju/Nastart/actions/runs/45739237533)

2026-11-26 Agent 第 9-4 件更新日志与路线图已完成。五页复用同一份 CSS，更新日志在 390px 与 1280px 下无溢出或外部资源请求，其余四页的更新日志入口实点返回 200。 [更新日志](../../website/changelog.html) · [交接范围](../handoffs/MUSE-TO-CODEX-AGENT-PIECE-09-04-CHANGELOG-2026-11-26.md)

2026-11-26 Agent 第 9-3 件新增支持页与 FAQ，复用官网样式和导航。浏览器验收通过两种宽度、三个支持入口、四个页脚链接及十题正文。播放入口指向 FAQ 内的 Jellyfin 相关链接。 [支持页](../../website/support.html) · [FAQ](../../website/faq.html) · [交接范围](../handoffs/MUSE-TO-CODEX-AGENT-PIECE-09-03-SUPPORT-FAQ-2026-11-26.md)

2026-11-26 Agent 第 9-2 件新增隐私政策页，生效日期为 2026-11-26。两种宽度的本地浏览器验收通过，页眉页脚、九项正文及支持页链接已核对。 [隐私政策](../../website/privacy.html) · [交接范围](../handoffs/MUSE-TO-CODEX-AGENT-PIECE-09-02-PRIVACY-PAGE-2026-11-26.md)

2026-11-26 Agent 第 9-1 件官网静态骨架与落地页已交付本地预览。390px 和 1280px 浏览器验收通过。首页与样式均返回 200，外部请求为零。后续四个页脚目标路径已核对，页面内容由 9-2～9-4 接续。 [落地页](../../website/index.html) · [交接范围](../handoffs/MUSE-TO-CODEX-AGENT-PIECE-09-01-WEBSITE-SKELETON-2026-11-26.md)

2026-11-25 Agent 第 8 件改用 DSM 官方 Docker Project Worker。DS918+ 与 Container Manager 24.0.2-1706 已手动安装并启动 `0.4.0-0008`，HTTPS 200、版本 0.4.0。Mac 完整生命周期及 23 项单测通过。iPhone 13 重新配对、握手指纹与启动台状态待验。 [验收记录](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-24-AGENT-PIECE-08-ACCEPTANCE.md)

2026-11-24 Agent 第 7 件完成 0.4.0 自签证书、启动时更新和默认 HTTPS。23 项 Python 测试及独立 Compose 验证通过。Docker Hub 发布镜像已核，待 Muse 独立复跑，使用 HTTPS 在 iPhone 13 重新配对并确认启动台状态。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-24-AGENT-PIECE-07-AUTO-CERT.md)

2026-11-24 Muse 已发布并验收 Agent 第 6 件 0.3.0 事件历史。真容器与代理停启事件均出现，重启 Agent 后 4 条历史逐条一致。 [验收记录](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-24-AGENT-PIECE-06-ACCEPTANCE.md)

2026-11-24 Muse 已发布并验收 Agent 第 5 件 0.2.0 Docker socket 过滤代理。独立 Compose 复跑通过容器清单、最小挂载和非白名单请求 403。 [验收记录](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-24-AGENT-PIECE-05-ACCEPTANCE.md)

2026-11-24 Muse 在 iPhone 13 和 iPad 完成 Agent 第 4 件真机验收，已连接、失败原因和重新配对符合验收。运行中下拉刷新未翻转状态的观察已留档。 [真机验收](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-24-AGENT-PIECE-04-ACCEPTANCE.md)

2026-11-23 Muse 已复跑 Agent 第 3 件 Docker Hub 镜像净拉取，核对摘要、三个 HTTP 200 和 healthy → unhealthy，版本 `0.1.0`。 [验收记录](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-23-AGENT-PIECE-03-ACCEPTANCE.md)

2026-11-23 Cloud 同步第 5 件完成本地双设备验收套件。Xcode 26.6 的 iOS 30 项、Xcode 27.2 的 tvOS 24 项通过。第 4 件已由 Muse 通过 iPhone 13 与 iPad 本地页面验收，第 5 件待复跑。 [第 5 件交接](../archive/handoffs/2026-11/CODEX-2026-11-23-CLOUD-SYNC-PIECE-05-TWO-DEVICE-HARNESS.md) · [第 4 件验收](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-22-CLOUD-SYNC-PIECE-04-ACCEPTANCE.md)

2026-11-22 Cloud 同步第 4 件已在 iOS 增加待同步、首次同步和可读失败提示。Xcode 26.6 iPhone 17e 模拟器构建和 26 项定向测试通过。第 3 件已由 Muse 复跑并通过电视本地真机验收，第 4 件待 Muse 接续。 [第 4 件交接](../archive/handoffs/2026-11/CODEX-2026-11-22-CLOUD-SYNC-PIECE-04-SYNC-STATUS-UI.md) · [第 3 件验收](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-22-CLOUD-SYNC-PIECE-03-ACCEPTANCE.md)

2026-11-22 Cloud 同步第 3 件已在 iOS 与 tvOS 共享服务记录、时间戳合并和 DSM 可见性键。电视已接旧键迁移与服务显示开关的 mock 同步。Xcode 26.6 的 iOS 18 项及 Xcode 27.2 的 tvOS 23 项通过，三组 DSM 键一致，Agent 单独生成卡片的键差异仍需后续处理。待 Muse 覆盖安装并验收电视本地行为。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-22-CLOUD-SYNC-PIECE-03-TV-SERVICES.md)

2026-11-22 iOS 已支持删除待处理和历史事项，删除时取消提醒并持久化 30 天 tombstone。任务同步在本地和远端取并集，清除同 ID 的旧副本。Xcode 26.6 模拟器 Debug 和无签名 iPhoneOS Release 构建通过，17 项定向测试通过，待 Muse 保留数据覆盖并验收。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-22-CLOUD-SYNC-PIECE-02-TASK-TOMBSTONE.md)

2026-11-21 Cloud Sync 第 1 件已接入 iOS 三域记录、独立合并与 v1 标记迁移。Xcode 26.6 的 iOS Debug 模拟器与无签名 iOS Release 构建通过，7 项 mock 和 2 项关联回归通过。待 Muse 按 Debug 包复验。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-21-CLOUD-SYNC-PIECE-01-RECORD-SPLIT.md)

2026-11-21 Muse 确认服务详情三主题信息卡均 1620 pt。另两处窄弹窗「管理显示」「存储与媒体 → 连接管理」已改为 tvOS 整页导航，Xcode 27.2 Build for Testing 通过，18 项离线测试通过。两页可见卡片宽度和返回待 Muse 真机复测。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-21-TV-MANAGEMENT-PAGES-WIDTH.md)

2026-11-21 Muse 真机确认 Jellyfin 通过、Docker homepage 返回通过（其他容器及列表路径仍待测）。按用户要求仅修电视服务详情宽度：显式按视口设宽，宽度探针定位唯一卡片。17:22 Xcode 27.2 Build for Testing 通过，宽度待 Muse 复测。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-21-TV-SERVICE-DETAIL-WIDTH.md)

2026-11-21 用户明确分工：Codex 基于 Muse 的反馈做源码修正和优化，完成代码审查、编译与相关离线测试，必要时使用模拟器。用户通过 Muse 负责安装更新和真机调试验收。电视三项修正已交代码，Xcode 27.2 标准构建和测试目标构建通过，Mac HTTP 测试 5 项通过。电视效果待 Muse 实测。 [代码交接](../archive/handoffs/2026-11/CODEX-2026-11-21-TV-THREE-ISSUES-FIX.md)

2026-11-21 16:56 Xcode 27.2 标准 App 构建及 Build for Testing 均已成功，产出 Apple TV 包和测试描述。当前命令会话签名信任校验失败，本批未安装，三项修后真机验收待续。 [构建记录](../../docs/archive/handoffs/2026-11/CODEX-2026-11-21-TV-THREE-ISSUES-FIX.md)

2026-11-21 电视三问题修正候选：补 Jellyfin 标准 token 头与认证诊断，调整容器导航/焦点及子页宽度。Xcode 27.2 工具链编译链接、UI 测试类型检查通过，5 项 Mac HTTP 夹具测试通过。标准签名包与三项修后电视真机验收仍未完成，当前设备查询超时。 [本轮修正及阻塞](../archive/handoffs/2026-11/CODEX-2026-11-21-TV-THREE-ISSUES-FIX.md)

2026-11-21 完成面向 Muse 的开发状态盘点，覆盖全模块、30 项开放需求、最新 Jellyfin 修改、四端均未安装本批修复及执行环境阻塞。Codex 后续主要负责代码优化、构建和相关回归，Muse 的环境与真机协助待实际接手。旧模块描述以最新日期证据校正。 [完整盘点与接续](../archive/handoffs/2026-11/CODEX-TO-MUSE-2026-11-21-DEVELOPMENT-AND-OPEN-ITEMS.md)

2026-11-21 当前执行策略与 Mac 的完整访问配置不一致，USB 服务存在且文件权限开放，但命令沙箱拒绝连接。安装阻塞已定位到执行环境，需客户端重新建立实际允许系统服务访问的会话后继续。签名身份是否真实缺失仍待届时复核。 [环境复核](../archive/handoffs/2026-11/CODEX-2026-11-21-JELLYFIN-PLAYBACK-AND-SESSION.md#执行环境原因复核)

2026-11-21 12:54 安装条件复核仍受当前执行权限阻塞。当前修复未部署到任何终端，资源登记已将较早安装与本次源码状态分开记录。需具备签名及设备服务访问能力的 Mac 会话接续完整构建和保留数据覆盖。 [接续记录](../archive/handoffs/2026-11/CODEX-2026-11-21-JELLYFIN-PLAYBACK-AND-SESSION.md#1254-安装接续复核)

2026-11-21 Jellyfin 平台修复已接入。移动端统一 Keychain 设备身份，记录登录、401、静默续登，并补 S19 有界重连、进度上报、详情书签和进度条输入。电视接入 Keychain 密码、静默续登和读库端点更新。双端 App 编译链接通过，31 项离线测试通过。标准整包与签名受当前会话限制，iPhone 18 安装及 Muse 真机验证待续。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-21-JELLYFIN-PLAYBACK-AND-SESSION.md)

2026-11-20 18:21 iPhone 13 桌面只读预检仍被会话策略拒绝发起审批，目标 Debug 构建身份已复核，完整签名和覆盖待续。 [桌面复测](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md#1821-桌面会话复测)

2026-11-20 18:12 将 iPhone 13 接续目标定为 Mac 桌面 Codex 本地项目。待用户选定手动审批模式后验证设备访问，尚未取得该模式下的真机结论。 [桌面接续](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md#1812-改用-mac-桌面客户端接续)

2026-11-20 18:02 对照同日上午 iPhone 13 触控与实播，已明确复用现装 Runner 的 USB XCTest 路线。当前桌面命令会话对 usbmuxd 和回环绑定返回 EPERM，已更新调试规范的排查顺序。 [历史对照](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md#1802-历史对照与当前复测)

2026-11-20 17:33 当前真机范围为 iPhone 13。Xcode USB 身份和容器备份已实测，WDA 工具新增 USB/端口预检和 Runner 实际路径核对。当前命令会话 USB 权限与最新 Debug 的系统签名复验受阻，最新包覆盖、实际触控与功能回归待续。 [单机链路记录](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-ONLY-DEBUG-CHAIN.md)

2026-11-20 16:58 iPad Xcode 27.2 原生 XCTest 已验证实际触控并收尾。iPad 的 WDA 启动成功，当前会话访问设备端口受限。iPhone 13 现装 Runner 签名有效，Xcode 26.6 的 WDA 和标准宿主 XCTest 均在启动前报 `Logic Testing Unavailable`，当前会话亦不能访问此前验证过的 USB 服务路线。Nastart 诊断版已在 Xcode 构建，尚未安装和实播。 [本轮设备记录](../archive/handoffs/2026-11/CODEX-2026-11-20-PLAYBACK-DEVICE-COMPARISON-AND-TV.md)

2026-11-20 新查明 iPhone 13/18 既有备份保存相同 Jellyfin 设备 ID（物理 UDID 不同）；13 当前仍相同。Jellyfin 按账号＋设备 ID 重登撤销旧会话，存在互踢缺陷。今天 13 保存公网会话读库 401，未提交密码；具体撤销操作待服务端日志。S19 设备文件续播有画面但缓冲，采样不完整，窗口已收尾。 [诊断与接续](../archive/handoffs/2026-11/CODEX-2026-11-20-JELLYFIN-DUPLICATE-DEVICE-ID.md)

2026-11-20 iPhone 13 USB WDA 恢复完成，现装兼容 Runner 的 ready、会话、截图及实际输入通过。签名/当前源包/安装回执均重新核对，未重装。收尾首次连接 BrokenPipe 后 fresh 复核 Runner 与转发退出、全部偏好相等；播放仍待。 [恢复记录](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-WDA-RESTORED.md)

2026-11-20 Xcode 原生 USB 已确认能识别 iPhone 13 并取图。发现旧 XCTest 配置引用过期 Runner，已准备指向续签包的副本。WDA 启动仍待具备 USB 和回环访问权限的执行会话。 [开发通道记录](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-USB-NATIVE-RECOVERY.md)

2026-11-20 HLS 离线诊断新增实际首段追踪，四个历史 trace 回放与原证据一致，160 项通过。iPhone 13 最近已装 WDA，当前会话仍无法访问 USB 开发服务。 [本轮交接](../archive/handoffs/2026-11/CODEX-2026-11-20-HLS-OBSERVED-SEGMENT-REPORT.md)

2026-11-20 iPhone 13 本地签名 Debug 的源码与包哈希已复核，USB 开发服务权限与系统签名复核受阻。离线 158 项通过。11-12 S19 蜂窝从头超时可定位到首段等头，设备文件黑屏窗有分段交付和内部首帧，实际出画仍待验证。 [预检与复盘](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-PLAYBACK-PREFLIGHT.md)

2026-11-20 iPhone 13 通过 Xcode 26.6 续签，USB 覆盖和正常首页通过。WDA 启动确认并已退出，更新签名窗口已释放，播放待续。 [安装记录](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-USB-APP-WDA-INSTALL.md)

2026-11-20 Mac 冷归档清理共回收 85.44 GiB。已核完本轮旧构建候选，Mac 收尾可用 74.23 GiB。 [空间清理](../archive/handoffs/2026-11/CODEX-2026-11-20-NAS-DEBUG-ARCHIVE-LOCAL-CLEANUP.md)

2026-11-20 Apple 芯片版 Xcode 26.6 安装通过，已恢复对 iOS 16.3.1 的 iPhone 13 USB 识别。待取得新描述文件后继续 App 部署。 [工具安装](../archive/handoffs/2026-11/CODEX-2026-11-20-XCODE-26.6-INSTALL.md)

2026-11-20 设备部署优先 iPhone 13；USB 可读，待同团队目标签名，用户已确认 iPhone 18 Pro Max 安装完成。 [iPhone 13 接续](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE13-APP-UPDATE-FOCUS.md)

2026-11-20 iPhone 18 Pro Max 已无线覆盖当前签名 Debug 和 WDA。补验 WDA ready 通过，App 首页待核。iPhone 13 USB 已复核，兼容 Xcode 下载待 Apple 协议。 [安装记录](../archive/handoffs/2026-11/CODEX-2026-11-20-IPHONE18-WIRELESS-APP-WDA-INSTALL.md)

2026-11-19 iPhone 18 Pro Max 回到局域网并通过无线数据备份预检，Xcode 签名目标仍不可用。iPhone 13 USB 已核，兼容签名工具待补。 [晚间接续](../archive/handoffs/2026-11/CODEX-2026-11-19-IPHONE13-IPHONE18-INSTALL-FOLLOWUP.md)

2026-11-19 iPad 已保留数据更新 Nastart 与 WDA，启动待开发者信任。iPhone 13 及 iPhone 18 Pro Max 待有效目标签名和对应连接条件。 [安装记录](../archive/handoffs/2026-11/CODEX-2026-11-19-APP-WDA-SIGNING-AND-INSTALL.md)

2026-11-14 iPhone 13 已恢复的公网会话在 4G 冷启动通过单窗读库，未再提交登录。蜂窝实播与长期会话稳定性保持开放。 [公网冷启动](../archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-PUBLIC-COLD-RESTORE.md)

2026-11-14 新签名包的内网会话覆盖对照通过。iPhone 13 4G 公网主入口首窗 401，次窗 `replacedRejected` 并完成读库。探测期间发生网络变化时的稳定性待核。 [4G 公网复核](../archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-PUBLIC-4G.md)

2026-11-14 同一 iPhone 13 有效内网会话通过保留覆盖前后对照。新版冷启动内网 200，公网作为主入口的 401 恢复仍待实机。 [覆盖对照](../archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-OVERLAY-VERIFIED.md)

2026-11-14 更新前真机已复现 Jellyfin 401，登录页预填改名后的用户名，服务端同时记录令牌无效。新的签名包已经验证，覆盖前后有效会话成对验收待用户重登旧包。 [覆盖前基线](../archive/handoffs/2026-11/CODEX-2026-11-14-IPHONE13-JELLYFIN-OVERLAY-BASELINE.md)

2026-11-14 Jellyfin 保存的公网会话初次读库 401 时，可用同服务器同账号的不同内网令牌安全恢复。7 项定向模拟器通过，待签名包和实机覆盖前后成对验证。 [认证与恢复](../archive/handoffs/2026-11/CODEX-2026-11-14-JELLYFIN-PUBLIC-401-RECOVERY.md)

2026-11-14 Jellyfin 服务端确认同窗令牌无效。源码核对同账号同设备登录会撤销旧令牌，Nastart 按地址保存会话。隔离夹具已复现过期公网条目挡住同服务器恢复，历史请求精确归属仍待。 [服务端日志关联](../archive/handoffs/2026-11/CODEX-2026-11-14-JELLYFIN-SERVER-401.md)

2026-11-14 iPhone 13 Jellyfin 内网保存会话间隔约 11 小时 12 分钟后冷启动读库通过，公网备用会话仍 401。旧内网 401 和公网诊断待服务端日志，实际听音及 W10 体验仍开放。 [隔夜读库](../archive/handoffs/2026-11/CODEX-2026-11-14-JELLYFIN-OVERNIGHT-SESSION.md)

2026-11-13 Jellyfin 冷启动 401 时内外网各自保存会话均被拒。重登后一次内网冷恢复成功，公网备用项仍 401。ISO 续播普通退出和释放已核，待查服务端拒绝原因与实际听音。 [认证与退出](../archive/handoffs/2026-11/CODEX-2026-11-13-JELLYFIN-SESSION-ISO-EXIT.md)

2026-11-13 同份《变形金刚》ISO 的 Jellyfin 与设备文件均有实播、跳转和字幕续播。两入口音轨及跳转落点不同。Jellyfin 后续冷启动又出现 401，待核会话恢复和续播普通退出，实际听音保持开放。 [双入口对照](../archive/handoffs/2026-11/CODEX-2026-11-13-TRANSFORMERS-ISO-JELLYFIN-COMPARISON.md)

2026-11-13 iPhone 13 内网 Jellyfin 401 后已重登，资源库加载完成，ISO 对照恢复可执行。 [重登记录](../archive/handoffs/2026-11/CODEX-2026-11-13-JELLYFIN-LAN-RELOGIN.md)

2026-11-13 《碟中谍5》冷续播保留音轨和中文字幕，内部首帧 7.045 秒。《变形金刚2》UDF ISO 主片实际出画、普通退出释放资源。Jellyfin 资源库 401，ISO 跨入口和实际音画输出待核。 [补测记录](../archive/handoffs/2026-11/CODEX-2026-11-13-ISO-JELLYFIN-MKV-RESUME.md)

2026-11-13 两组新样本已在 NAS 设备文件入口可读。首部《变形金刚》UDF ISO 完成主片、跳转、带字幕续播；《碟中谍5》MKV 已确认 DV P7 源及原片画面。ISO 续播内部首帧 7.320 秒，Jellyfin 对照、实际 Dolby 输出和听音继续开放。 [新样本首轮](../archive/handoffs/2026-11/CODEX-2026-11-13-ISO-MISSION-IMPOSSIBLE-SAMPLES.md)

2026-11-13 W10 渲染器已在候选预热前初始化字幕 URL。实际预热模拟器旧实现失败、修正后通过，六项定向测试全过。iPhone 13 真机手动候选对齐失败，独立降档提交时保留 PGS 9，手动切轨体验仍开放。iPhone 18 已保留数据更新至同包，用户正在下载《变形金刚》ISO。 [W10 字幕修正](../archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-W10-SUBTITLE-FIX.md) · [安装记录](../archive/handoffs/2026-11/CODEX-2026-11-13-IPHONE18-W10-SUBTITLE-INSTALL.md)

2026-11-13 W10 隔离模拟器证实预热播放器首次挂载的异步 URL 初始化可清空已选字幕，造成运行时误报关闭。同条件先初始化再选轨时保留轨 9。后续核渲染器初始化顺序、修后真机和现场听音，切轨耗时继续开放。 [字幕隔离验证](../archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-W10-SUBTITLE-SIM.md)

2026-11-13 W10 旧候选的 `engine_startup_timing` 定位到初始定位 16.716 秒和首视频包 31.173 秒。字幕在预热渲染器接入后变成关闭的触发点待核。两次原 Wi-Fi 对照均保留 PGS 9，均未发手动切轨。播放策略参数和代码保持原值。 [W10 复核](../archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-W10-FOLLOWUP.md)

2026-11-13 T5 的 W1–W10 换源协调行为已有真机证据。W10 选轨在受控限速下内部首帧 46.410 秒，候选首次预览前耗时 38.783 秒。后续独立降档从请求阶段已丢失字幕选择，原音字幕已在播放器内恢复并提交。切轨时延、降档字幕保持和实际听音仍开放，未改代码或参数。 [T5 回归结论](../archive/handoffs/2026-11/CODEX-2026-11-13-PLAYBACK-POLICY-T5-READBACK.md)

2026-11-12 18:17 iPhone 18 按用户要求 USB 保留数据覆盖最新 T5 Debug `6beee7cb…`，fresh bundle 回执和 28 项偏好相等。该机实际 DSM 会话及播放未验。 [安装记录](../archive/handoffs/2026-11/CODEX-2026-11-12-IPHONE18-T5-INSTALL.md)

2026-11-12 Greenfield 已接入换源状态机，两组模拟器 694 通过、2 跳过、1 个基线 Range 失败，预检输出逐行相同。iPad 同签名包回归 W6 重复换集、W8 跳转后重试，W1 有提交和首帧记录。 [T5](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T5.md)

2026-11-12 T4 按门槛完成，已有一次独立 `explore` 起播，试探系数保持 3.0。 [T4 与 T5 预检](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T4-T5-PREFLIGHT.md)

2026-11-12 V7 4G 覆盖 38.1 Mbps 影片的 fits 判定，音轨导致 HLS 12 Mbps，内部起播 15.897 s。V10 设备文件 S19 命中 verifiedJellyfinHLS 10 Mbps，实际显示未核。冷起播慢证据已交回，试探样本不足，未改参数。 [V7/V10](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-V7-V10.md)

2026-11-12 同包 iPhone 13 在 4G 验证 S19 续播 HLS、恢复分段下界后试探原片、自动降档实际提交、随后重开直接 HLS。HLS 两次跳转有引擎恢复诊断。复算 4 条、0 不符，试探样本仍不足调参。 [4G 续测](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-PLAY.md)

2026-11-12 iPhone 13 在 4G 下用现装签名 Debug 重登公网 Jellyfin，资源库首次与冷启动后均载入。本次只核鉴权恢复，播放准备和 T2 余项待测。原 Wi-Fi 已复核。 [重登记录](../archive/handoffs/2026-11/CODEX-2026-11-12-JELLYFIN-PUBLIC-RELOGIN.md)

2026-11-12 iPhone 13 同包的 4G 公网 Jellyfin 现有会话在资源库返回 401，5G 历史复测在播放准备返回 401。本轮未发起播放，复算输入无路线。原 Wi-Fi 与窗口收尾已核，待 App 内公网登录。 [4G 复核](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-AUTH.md)

2026-11-12 S19 的 iPad SMB 续播、前后 15 秒及普通退出有诊断和实图。尾块排队复现，最长卡顿的主要等待发生在连接读取。未调整 Reader 行为、播放模型或系数。留待同轨、同缓存复测。 [本轮续测](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T3-RESUME.md)

2026-11-12 iPad 同签名 Debug 的 S19 SMB 原画出画，Reader 线上 46.4 Mbps，两个首块分别约 98.0% 和 59.4% 时间在等待队列。设备文件无背压 HTTP 中位 68.5 Mbps，续播、跳转和轨道配平待补，未调整读取行为或试探系数。杜比视界 P7 源识别与实际显示验收分别跟踪，ISO 与较大 M2TS 有补样建议。 [T3](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T3.md) · [补样](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T3-PREFLIGHT.md)

2026-11-12 NAS 经用户确认恢复。iPhone 13 同包 5G 公网资源库和 S19 详情可达，续播的 `detailPreparation` 返回 HTTPS 401。判定 `lowerBoundTooFar` 复算一致，服务端档位和实际首帧未取得。S04 搜索无匹配。待恢复公网播放权限后补 T2，iPad 内网 SMB 读数可独立取证；试探系数保持 3。 [续测记录](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-RESUME.md)

2026-11-12 用户报告 NAS 疑似异常重启，播放验证暂停。iPhone 13 公网登录、S19 4/10 Mbps 选路已核，10 Mbps 从头窗 30 秒未出画，原 Wi-Fi 已恢复。iPhone 18 已于 06:38 通过 USB 保留数据装好签名 Debug `8025285b…`，28 项偏好全等，NAS 暂停期间未启动 App。 [T2](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2.md) · [18 更新](../archive/handoffs/2026-11/CODEX-2026-11-12-IPHONE18-LATEST-INSTALL.md)

2026-11-12 iPhone 13 重启后恢复 WDA，Wi-Fi 内网重新登录后资源库加载。5G 公网会话库请求 401，V3 无播放，原 Wi-Fi 已恢复。T3 待 iPad SMB 详情。 [T2](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2.md)

2026-11-12 T2 的 iPhone 13 WDA 切到 4G 与回原 Wi-Fi 已核。导航工具失败已留证，改用 XCTest 元素点击验证可进 Jellyfin。原 Wi-Fi 下现有资源库会话 HTTP 401，已找到用户授权的历史登录信息，复用 Runner 时 USB 与已配对 Wi-Fi 的 DVT 握手断开，尚未提交登录。V3–V8、V10 无播放样本。 [T2](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2.md)

2026-11-12 签名 Debug `8025285b…` 完成两机保留数据安装。iPad S19 内网起播、续播和从头均为原片，三次自然回退均协商 12 Mbps。续播内部首帧 3.363 s，之后至少 7.21 s 和 3.07 s 两段时钟停滞，本次回退候选普通退出时取消；初始起播和从头的回退已提交。当前路线规则符合，持续播放体验仍待复核。iPad 已收窗，下一项为 13 蜂窝。 [T0](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T0.md) · [T1](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T1.md)

2026-11-10 iPad 在 S19 原画 SMB 出画后缓冲约 9.57 秒，8 个完整采样秒仍收到约 28 MB SMB TCP 载荷。入站计数未证明解码消费，下一批对齐 Reader 等待、代理交付和播放推进。iPhone 18 已 USB 保留数据更新 `01a6ec56…` 并确认离线前台；所有本批窗口关闭，后续交用户转 Claude。 [接续](../archive/handoffs/2026-11/2026-11-10-0645-CODEX-TRANSITION-TO-CLAUDE.md)

2026-11-10 两台同签名 `01a6ec56…`。13 按用户授权重登，Jellyfin 资源库、S19 原画及冷启动恢复成立。iPad 补齐 SMB 在 346.993 秒同 AC3 / PGS 的出画证据，保留缓冲现象。已撤临时索引并关闭两台自有窗口。待同包、同供给条件下重复比较。 [本轮记录](../archive/handoffs/2026-11/CODEX-2026-11-10-IPHONE13-REAUTH-AND-SMB-TRACK.md)

2026-11-10 13 真机的 Jellyfin 域名库 401 和内网身份 401 均已分层确认，标准认证头补测仍被拒，最新签名包 `01a6ec56…` 已核。iPad `f6b9223f…` 两入口完成 S19 同起点、同轨实图，SMB 只确认同位置内部首帧，字幕菜单待补。已收回临时索引和设备窗口。 [本轮回归](../archive/handoffs/2026-11/CODEX-2026-11-10-JELLYFIN-RECOVERY-HTTP-STATUS.md)

2026-11-09 最新签名 Debug `b9a6e09b…` 保留数据装 13/iPad。Jellyfin 恢复不再用保存时间挡住同账号内网会话，保留端点、服务器和账号验证；3 项定向通过。13 资源库仍 401，内网认证接管未观察到，待补阶段诊断。iPad 普通 Jellyfin S19 原流实图和字幕、13 普通设备文件 S19 实图及前后跳转内部恢复均有新包证据。两台收尾，未扩大到外网、网络存储或蜂窝。 [最新回归](../archive/handoffs/2026-11/CODEX-2026-11-09-JELLYFIN-SAME-ACCOUNT-LAN-RECOVERY.md)

2026-11-09 当前签名 Debug `a827696b…` 已保留数据装 iPad/13。iPad 真机确认候选首段复用、12 Mbps HLS 实际接手和字幕呈现；关闭组也完成接手且略快，夹具限速路径有差异，保留默认关闭。13 正常设备文件原画从头出画、前后跳转恢复，保留一次可见缓冲；Jellyfin 库 HTTPS 401 在播放前，保留现场供同账号内网会话恢复排查。两机普通启动和自有窗口收尾均核。 [真机回归](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-CANDIDATE-SEGMENT-DEVICE.md)

2026-11-09 Apple TV 按用户要求暂停。Mac 有 tvOS 27.2 SDK 和首选开发镜像，仍无原生开发端点；保留现有配置。 [暂停前记录](../archive/handoffs/2026-11/CODEX-2026-11-09-APPLE-TV-DEVELOPER-MENU.md)

2026-11-09 iOS Debug 默认关闭的 HLS 候选首段重试复用在七项模拟器定向中通过，受控同窗上游首段 GET 6→1、内部对齐 2.516 秒；未做实际候选提交。下一步同源签名包在 13/iPad 对照，保留真机和生产验收。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-CANDIDATE-SEGMENT-RETRY.md)

2026-11-09 本机五组夹具分离原画断供与 HLS 候选准备；首段正文晚 2.4 秒时，即使清单已缓存，候选仍重复请求同段且在测试上限内未解码。源站模拟只共享首段且后续段供给正常时能解码并对齐；各段都慢时仅解码。下一步在 App 代理中验证复用和取消隔离。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-RANGE-AND-HLS-TIMING.md)

2026-11-09 13 独立图像证实 S19 设备文件有约 8.04 秒缓冲，未复现触控掉线。首个完整 32 MiB Range 首字节 23 ms、末字节 9.80 秒，稳定供给估计在缓冲后才出现。离线对照显示，只放宽门槛会在恢复与持续低速分歧前发出请求，未采纳。A16 iPad 同包从旧书签普通冷续播并出画。两机预读仍 0 字节，正式播放代码未改。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-INDEPENDENT-CAPTURE.md)

2026-11-09 18 最新签名 Debug 已保留数据更新，18/13 均核同包。S19 从头同走 Wi-Fi 内网共享原流；18 有实际画面、普通退出和两次跳转内部恢复。13 复测内部出帧后出现供给低于片源码率、降档请求和触控退出。优先用独立图像与供给日志核 13，并补 18 续播和多入口。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE18-13-S19-USB.md)

2026-11-09 合成 Matroska 的定位索引等待与目标视频正文等待已按会话区分。iPad 连接待恢复，真实黑屏归因与生产提速仍开放。正常包源码和策略未改。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-MATROSKA-CUES.md)

2026-11-09 原流合成五窗分开定位前索引等待与定位后正文不足；两种都可阻止时钟推进，减轻故障后均起播。报告单列未推进退场，正式播放器策略未改。下一步用 Matroska Cues 和 iPad 真片日志核对，S19 首窗黑屏仍未定位。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-PLAYER-RANGE.md)

2026-11-09 iPhone 13 已补 S19 Jellyfin 深位置冷续播：同一签名包 `807b3c7e…`，沿原有会话在 1709.641 秒实际出画。26.313 秒短断点重开未出现，服务端阈值尚未实测。该结果无需重新登录或改播放策略。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-MATCHED-SMB-AND-RANGE.md)

2026-11-09 iPad S19 SMB 补齐 346.993 秒、AC3 2 和 PGS 9 的原流出画证据。受控 Range 夹具已能分别模拟小尾段首字节等待和大尾段正文限速。当前只验证合成 HTTP 供给，需用可解码样本再复现播放器黑屏。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-MATCHED-SMB-AND-RANGE.md)

2026-11-09 A16 iPad `807b3c7e…` 用 Debug 定点 346.993 秒验证三入口原流。设备文件黑屏本次未复现，同一尾部 Range 的首次黑屏窗比此次更晚发出，且 URLSession 正文阶段更长。新增计划起点和无推进退场诊断。SMB 轨道与前两路不同，下一步用同一临时库先保存轨道，并用可控供给拆解等待。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-S19-FIXED-START.md)

2026-11-09 iPad `fe63a311…` 同片 Jellyfin 已补原流续播、从头、跳转和引擎选轨。续播实际 350.541 秒，内部首帧 3.073 秒，实图及 PGS 显示已核。离线工具校验实际引擎起点，145 项播放脚本通过。设备文件黑屏根因、三入口同落点配对、音轨实际听感和字幕切换时延保持待验。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-S19-JELLYFIN-CONTROLS.md)

2026-11-09 A16 iPad 在 `fe63a311…` 同片实测三入口内网原流。SMB 共享 Reader 验证 128.8 GB S19 续播、重播、跳转和引擎选轨。设备文件首窗保存 346.993 秒，重开约 16 秒仍无视频帧提交。邻近复测实际起点 353.666 秒，2.80 秒内部首帧并有画面字幕，同一尾部 Range 完成交付约 1.04 秒，首窗约 7.46 秒。下一步固定实际起点，再按阶段和缓存状态做配对。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-S19-THREE-ENTRY.md)

2026-11-09 13 已完成同包内网 SMB 与 Wi-Fi WebDAV 的直接 Reader 起播、前进 15 秒和退出；WebDAV 的实际对端未独立测量。三入口配对校验已准备，S19 同条件对照、长时与弱网仍待。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-READER-SMB-WEBDAV.md)

2026-11-09 iOS 网络存储使用共享代理的 Reader 上游，省去正常路径的包内 HTTP 桥接。合成解码、Range/撤销、四路上限、短读和跨窗已核；原 HTTP 和 tvOS 桥接保留。签名 Debug `fe63a311…` 已保留数据安装 A16 iPad、13。iPad 用同一个 13.0 GB MKV 验证 SMB、FTP 直连原流起播、前进 15 秒及普通退出；13 的 Jellyfin 登录保留、原流出画，短窗有一次缓冲。WebDAV、13 Reader、弱网和长时仍待。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-NETWORK-READER-PROXY.md)

2026-11-09 共用选路后的首个 Range 响应接手完成 iOS Debug 显式接入。20 项本机定向通过；最新签名包 `a444e8d9…` 已保留数据覆盖 iPad 和 13。同一 128.8 GB 样本，iPad 设备文件与 13 Jellyfin 分别交付 14,147 / 34,441 字节，两机首段都未重复；各一对内部首帧数据不足以默认开启。准备槽超时、撤销与后续版本核对已验证；桥接移除、弱网、显示首帧和交替重复保持开放。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-ORIGINAL-RESPONSE-HANDOFF.md)

2026-11-09 10:02 iPad 显式并行首段预读未物化，正常包及源码已恢复。当前共有准备阶段距首次原流请求约 45–50 ms，尚不能证明独立预读能及时完成。下一阶段优先验证首个 Range 响应共用，继续保留 Jellyfin 版本标识和 13 传输限制的实际证据。 [iPad 对照](../archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-ASYNC-PREFIX-AB.md)

2026-11-09 09:55 13/Pad 的实际原流版本标识核对完成。两机 Jellyfin 没有 ETag，设备文件有强 ETag，其中 iPad 满足当前传输入口。预读未启用。短窗均使用最新保留安装的签名 Debug。下一步核 iPad 条件续读、实际消费与准备重叠。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-ORIGINAL-VALIDATOR-AUDIT.md)

2026-11-09 09:37 共享原流代理的显式首段预读完成本机验证，KSPlayer 实际消费，版本错配回退和撤销测试通过。默认仍为 0 字节；源端强版本标识、与准备重叠的读取时序、网络媒体库 Reader 接入与真机时延均待验证。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-ORIGINAL-PREFIX-PROOF.md)

2026-11-09 09:25 iPhone 13 受控 HLS 实验两次均提交，6.5 秒候选对齐少等 3.892 秒，但目标码率与触发原因不同，从起始播放意图至提交均约 40.9 秒，切换后各一次缓冲。正常签名包及源码已恢复，13 的 Jellyfin 默认启动加载成功。当前优先验证可被实际取流消费的代理预读，HLS 清单段和自然网络窗口仍待。 [当轮记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-HLS-COLD-LEAD-AB.md)

2026-11-09 08:49 iPhone13 `542e9d2f…` 同片片头/AC3/关字幕完成两轮 App 进程限速。两轮均从原流自动切到 12 Mbps HLS，清单 13.74/12.16 秒，首次提前 11 秒后解码至对齐仍等 5.04/7.38 秒。正常退出并收尾，未测实际显示首帧或听音。下一窗只改变首次提前量并配对观察；默认内网自然降档和预读仍待。 [回归记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-HLS-COLD-LEAD-REPEATS.md)

2026-11-09 08:36 13 签名包 `542e9d2f…` 的 S19 内网默认原流窗未自然降档。独立 Debug 12 Mbps HLS 窗完成 AC3 和字幕关闭替换，确认第二候选采用首窗渲染准备耗时加 150 ms，内部对齐 11.60 / 7.70 秒，两窗条件有差异。普通退出与自有设备窗口收尾已核。自然降档配对、显示/听音及预读待续。 [回归记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-HLS-REPLACEMENT-REGRESSION.md)

2026-11-09 08:20 iPhone 13 在 `542e9d2f…` 上经用户授权断开旧会话后重新登录 Jellyfin，冷启动后载入三类资源库。恢复当前测试入口，长期会话持久性仍待观察。[回归记录](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-JELLYFIN-RESUME.md)

2026-11-09 13 和 iPad 已保留数据装 `542e9d2f…`，账号恢复 6 项和前一计时包 7 项定向通过。iPad 已有 Jellyfin 会话正常加载并完成 S19 原流回归，13 选中正确账号后目录 401 仍在，文件原流补测成功。HLS 候选在 manifest 完成后开始测量可用于下次预先定位的渲染耗时，保留全程截止与对齐条件。组合包 HLS 实测、13 认证拒绝原因、公共 Reader 与预读继续待办。18 已 USB 装 `cef05828…`。[回归与分段证据](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE13-JELLYFIN-RESUME.md)

2026-11-09 [同环境输入与大文件回归](../archive/handoffs/2026-11/CODEX-2026-11-09-SHARED-NETWORK-PLAYBACK.md)：iOS共用prepare读取既有NWPath观察器，保留来源私网和estimatedBitrate输入；五项定向过。正常892228ff已保留安装13/Pad。Pad同一128.8GB S19在JF/文件/SMB实际出画，续播/从头/跳转/轨道选择有有限证据；13文件补验、JF401待重登。内部速度不作显示/听音或配对收益，仍有缓冲；原索引全等恢复、设备窗口收尾。公共Reader、物化预读、同落点供给分析及WAN/弱蜂窝/长时仍开放，30项/114格保持。

2026-11-09 [iPhone 18 解锁后无线复查](../archive/handoffs/2026-11/CODEX-2026-11-09-IPHONE18-UNLOCKED-WIFI-UPDATE.md)。无线认证和目标签名核对通过，App 备份在 IPv4/IPv6 均断开，安装查询服务同样失败。Install 尚未发送。用户解锁动作已完成，继续定位设备服务层连接。

2026-11-08 [S19 中段对照](../archive/handoffs/2026-11/CODEX-2026-11-08-S19-DEEP-SEEK-AB.md)。13 同落点试验更高缓冲门槛，首次恢复 5.606→9.715 秒，两轮恢复后均再次缓冲。候选撤回，回退包保留覆盖。iPad 在不同中段位置 2.714 秒恢复且后续约 27 秒未再次缓冲。供给诊断优先检查正文传输阶段，稳定性仍开放。

2026-11-08 22:45 Apple TV 已通过 PIN 认证，CoreDevice 配对回执随即显示 `Disconnected`，原生开发服务仍无匹配设备。AirPlay 和 RemotePairing 双栈可达，Mac 已列出 tvOS DDI。仍需捕获配对后注册和隧道申请阶段。[22:45 现场](../archive/handoffs/2026-11/CODEX-2026-11-08-APPLE-TV-2245-PAIRING.md)。

2026-11-08 [S19 iPad 内网对照](../archive/handoffs/2026-11/CODEX-2026-11-08-S19-IPAD-LAN-COMPARISON.md)。A16 iPad 已装同源签名 Debug `3ac44312…`，设备文件、SMB、FTP 同片 Wi-Fi 原流出画并正常退出。设备文件开头 200 秒，Pad 记录 0 次缓冲，13 历史窗 1 次。SMB 短窗 0 次，FTP 短窗 1 次，临时索引已清。NAS 同窗负载和声音/HDR 输出仍未验，未关闭矩阵整格。

2026-11-08 晚间：[《指环王：护戒使者》样本接续](../archive/handoffs/2026-11/CODEX-2026-11-08-LORD-OF-THE-RINGS-PLAYBACK.md)。签名 Debug `3ac44312…` 已在 13 保留数据覆盖并启动。128.8 GB 样本 Wi-Fi 设备文件原流出画，源 Dolby Vision Profile 7；深定位后再次缓冲，十分钟原流观察有 9 次缓冲。当前 Jellyfin 库返回 401；音频输出、HDR/DV 显示和 NAS 负载配对待验证。iPad A16 已重新连接，本轮未更新或回归。

2026-11-08 Apple TV 升级至 tvOS 27.2（24K122）。16:18 两次配对发生 DeviceKit 5000/-1，日志及 16:21 复核均确认手动配对端口 55747 拒连，同一主机 AirPlay 可达。此前两次配对成功后报开发隧道 1005。当前未恢复真机安装条件。[升级后日志](../archive/handoffs/2026-11/CODEX-2026-11-08-APPLE-TV-27-2-DEVICE-HUB-LOGS.md)。

历史复核补充，同一台 AppleTV14,1/tvOS18.2 于 10 月 18 日配对后曾出现 1005，10 月 24 日已可安装，10 月 29 日仍可通过局域网覆盖安装。历史连接恢复的触发动作未确认。[Apple TV 准备与历史记录](../development/APPLE-TV-PREPARATION.md)。

2026-11-08 [共享代理第一步](../archive/handoffs/2026-11/CODEX-2026-11-08-NETWORK-SOURCES-SHARED-PROXY-PHASE1.md)已接入。最终6项隔离测试通过，正常97b3保留安装13。LAN FTP 5.47GB MKV《赌侠》实际播放和前进15秒恢复，206、同trace桥接交付、预读0均有证据。普通退出未验证，原生收窗。A16 Pad未连接，最新包未装。第二步、预读及声字幕/帧时间/长时仍待，0新增整格P。

2026-11-08 [Jellyfin恢复及TV连接](../archive/handoffs/2026-11/CODEX-2026-11-08-JELLYFIN-LOGIN-AND-APPLE-TV-CONNECTION.md)。13同源bb4d保留安装，用户重登后资源库/搜索/详情恢复，《赌侠》原流短时实际画面由两种截图证实。续播、seek、声音、字幕、普通退出及全程帧时间待验，预读仍0。客厅TV认证配对成功，重启后开发连接仍不可用。30项/114格无新增验收。

2026-11-08 最终包补核（[同批记录](../archive/handoffs/2026-11/CODEX-2026-11-08-RANGE-PREREQUISITE-AND-DEVICE-BASELINE.md)）：8+5+1方法分批通过，异常交换12次，继承夹具失败与修正均保留。测试文件补改后的正常重构建哈希不同，最终bb4d已在13/Pad再次fresh保留安装、默认正常首页实看并收窗，安装时全偏好同/最终仅诊断变；最新包0播放。627c FTP图和失败只是上一候选基线，不当bb4d最新回归；代理第一/二步与可消费预读仍待，30项/114格不关闭。

2026-11-08 [Range前置与两机基线](../archive/handoffs/2026-11/CODEX-2026-11-08-RANGE-PREREQUISITE-AND-DEVICE-BASELINE.md)：后缀/非法/溢出与有限响应边界已修，8项定向过、正常Debug/iOS Release编译过；追加5项4过1失败，继承夹具时长不足，保留失败并仅改测试载荷后5/5通过。正常627c包/31核签/profile11-15有效，两机fresh保留安装及安装时全偏好同。13 FTP实际片头图、JF401/控制未验；Pad首页/存储和两库2292、手动入口未完成，无播放。两机App/Runner/自有采集已停；18/TV未操作。第一/二代理与真实预读、整批Claude接受审查仍待，30项/114格不关闭。下方4744/09:08到期及0设备结论只属于此前接收批次。

2026-11-08 [Claude阶段总接续](../archive/handoffs/2026-11/2026-11-08-0130-CLAUDE-TRANSITION-TO-CODEX.md)已由Codex[接收核对](../archive/handoffs/2026-11/CODEX-2026-11-08-TRANSITION-INTAKE.md)。Claude额度将耗尽按用户/交接记录，后续Codex接手全部待办，原Claude第一步与两机对照分工覆盖为Codex。309状态路径/两个未跟踪包保留，341选定输入冻结；本机4744完整dylib/main及签名过、22个SMB导入独立绑定正确，profile到11-08 09:08:19+08。三机安装为交付报告，当前现场身份/全源对应/续签待处理。NAS恢复、真实FTP/SMB13流程、UI/播放优化及默认关闭TMDB已接收，整批接受审查与真实TMDB/声音/帧时间/长时等仍待，30项/114格保持。

2026-11-08 [共享代理只读审查](../archive/handoffs/2026-11/CODEX-2026-11-08-SHARED-PROXY-PLAN-REVIEW.md)完成，第一步有条件接受。后缀Range改读头部由当前枚举原样Swift探针复现，先修共享边界，再接路由lease/取消、稳定trace/扩展名、有界4连接及桥接测量边界。Claude第一步/13-Pad顺序对照，Codex Range前置/第二步公共代理及预读。0字节已定位默认Observing IO空preload，现有测试/架构明确，真实共享字节预读仍为功能缺口。用户报告三机4744前缀，待fresh全身份/包/签名，11-07交付与旧共享状态分开。28输入/真实index同，0产品修改/真机/NAS/全量构建，30项/114格保持。

2026-11-04 [目录逐级返回集成](../archive/handoffs/2026-11/CODEX-2026-11-04-FOLDER-PICKER-INTEGRATION.md)：cc29674上接精确Claude单文件f8ce99ba，另1293a0dc为显式DEBUG内存夹具。接受已有连接名称仅首层，子页沿用；最终六配置/Release31排除/签名包过，13/Pad最新包保留安装及26/19全部偏好同，两台Runner经用户授权已有效重签/部署。iPad7次实际pop、busy保持、取消/修改路径/回表单/名称传递通过；13子目录后超时，三项交互未验收，退出机制未知，用户当前不便手动，停止重复。各窗App/Runner0/偏好同/自有连接清，NAS暂停、18未动、30项/114格不变。旧禁侧滑/Runner签名缺失说明仅属历史。

2026-11-04 [18解锁后补核](../archive/handoffs/2026-11/CODEX-2026-11-04-IPHONE18-UNLOCKED-STARTUP.md)：447/签名/当前无线身份/安装容器同昨晚已验包，无需重装；两窗原生启动/同PID激活有返回而实图仍为其它App，前台未验、机制未证，停止重复调参。27项/全部偏好同，App0/连接隧道清/资源释放；昨晚安装成功结论保留，NAS继续暂停、30项/114格不变。

2026-11-03 [18无线最新包更新](../archive/handoffs/2026-11/CODEX-2026-11-03-IPHONE18-WIRELESS-UPDATE.md)：按本次新授权，fresh Wi-Fi身份、同源447与签名/目标覆盖过，Complete/fresh lookup、27项及全部偏好同；离线启动图为锁屏，App已停、前台核对待解锁。不普通恢复NAS，不改域名/端口/Keychain/网络，无新源码或播放验收；用户预计本周修复NAS，确认实际恢复前保持暂停，之后再按逐机最新包/实际端点/矩阵联调。

2026-11-03 [二次UI集成与最终包](../archive/handoffs/2026-11/CODEX-2026-11-03-CLAUDE-UI-INTEGRATION-2.md)：基线3a4e68b接受4文件，另收紧手机窄屏返回入口（原图未证实截断）；README已证早于本批。最终源六配置/Release排除过，13/Pad均已保留数据覆盖，26/19项及全部偏好同，5/7个安全静态窗实看并停止App。iPad约720pt/inline及hero820pt接受；文件夹显式逐级返回、系统侧滑pop禁用为已记录取舍，compact自定义箭头保留无障碍标签。有效Runner缺失使真机点击/旋转/手势待验，真实NAS仍暂停；30项/114格无新关闭。旧包/首候选问题均留证，未推送。

2026-11-03 [Claude UI 批次集成](../archive/handoffs/2026-11/CODEX-2026-11-03-CLAUDE-UI-INTEGRATION.md)：447 基线中 419 同／28 变、无新增缺失；核旧字节及归属后接受，未额外改产品。六配置通过、305 包测试限时重试通过（首轮 teardown 卡住留证）、宿主 202 通过／1 端点门槛跳过／0 失败，两端 Release 27 调试标记排除。新正常签名包 30 二进制／IPA 核验通过；本轮 0 真机操作，13/Pad 待 fresh 身份、保留数据安装与独占离线回归。审查分支分开历史源码检查点和精确 28 增量，主 HEAD/index/其它 dirty 保持、未推送。根场景不是网络沙箱，NAS 暂停、18 hands off、30 项／114 格状态保持。

2026-11-02 [Claude本地Code接续](../archive/handoffs/2026-11/CODEX-2026-11-02-CLAUDE-LOCAL-CODE-SETUP.md)：用户指定本电脑／Nastart新会话及首条消息已完成并核实提交，当前显示运行中。未操作权限／信任／设置或已有会话，未启动产品App／真机／Runner；只增加协作入口，没有新产品实现／构建／验收结论，30项与114格保持。

2026-11-02 [本机合成WebDAV](../archive/handoffs/2026-11/CODEX-2026-11-02-LOCAL-FAKE-WEBDAV.md)准备完毕：仅127.0.0.1:8089、匿名／只读，50部／92空视频、45海报／45movie.nfo，故意缺失各10%。Pillow生成600×900并验图，25curl／写拒绝／启停重启通过；未验证App导入或播放，空MKV不作可播放MP4。无App代码／真机／NAS／LAN扫描，447输入／index同；当前需求和114格保持，本机例外不解除NAS暂停。

2026-11-02 [已保存／更改密码行](../archive/handoffs/2026-11/CODEX-2026-11-02-SAVED-PASSWORD-INTEGRATION.md)仅LibraryViews接入，fd15→b0d；本批六配置、14包单测／Release排除通过。手机模拟器两个字号默认不显示预填框，更改空框自动弹键盘、取消恢复，F1保持12→1；未加延迟或其它产品改动。447输入／index同，App停／实例留；缓存绝对路径首败与安装容器UUID断言失败保留，偏好前后空且同，完整数据迁移未独立核实。0真机／NAS，无新签名正常包／真实保存验收，需求与114格保持。

2026-11-02 [密码U/S/F对照](../archive/handoffs/2026-11/CODEX-2026-11-02-PASSWORD-USF-CONTROL.md)：同F1包／iOS27／standard／无trace，原生UIKit与bare SwiftUI各2次均12→1，U无delegate／binding仍复现，支持将A定位系统安全输入路径；未测内部先清空时序、未修显隐失焦。447输入／index／安装哈希同，0构建／新实例／真机／NAS，App停、原实例留，余约4GiB；需求状态与114格不关闭。

2026-11-02 [主目录六配置／13项补验](../archive/handoffs/2026-11/CODEX-2026-11-02-BATCH78-SIX-BUILDS-HOSTED13.md)已过：六配置exit0，13/13宿主测试，iOS／TV Release各13调试标记0、Debug正对照成立；447输入／index不变，无新产品修改。专用空模拟器清、原Claude实例保留；先报告后只清本批已完成iOS中间文件，末项首次进程门禁阻止记录保留、fresh补跑成功。签名正常包／真机／真实设置与分享／缓存取消／密码原因仍待，NAS暂停、30项／114格保持。

2026-11-02 [第八批app-hosted测试](../archive/handoffs/2026-11/2026-11-02-BATCH8-HOSTED-TEST-SAFETY-AND-RESULT.md)：审查独立目录的真实宿主启动/凭据门槛后，用新建无配置模拟器执行用户指定RUN_TESTS=1。Debug/Release、Release排除过，外观5＋清理4共9/9通过；RESULT漏列明细以原日志/xcresult补核。212输入不变、实例/宿主清理，非正式集成、真机或生产UI验收。第七/八批实际交付已出现，后续先核基线/补丁；NAS暂停、18 hands off、TV/移动新包阻塞及114格无新P保持。

2026-11-02补充[真机安装与远控手册](../development/PHYSICAL-DEVICE-REMOTE-CONTROL.md)，集中说明四设备实际USB/Wi-Fi安装、原生进程/截图、WDA/XCTest、TV遥控、版本/端口/签名恢复与收尾。已接入Claude接续与工具导航；仅本机资料/文档整理，无新增产品改动、设备/NAS操作或矩阵通过，当前阻塞和下一开发批不变。详见[本批记录](../archive/handoffs/2026-11/2026-11-02-PHYSICAL-DEVICE-REMOTE-CONTROL-DOCUMENTATION.md)。

2026-11-02 当前汇总入口：[全面开发盘点](APP-DEVELOPMENT-OVERVIEW-2026-11-02.md)涵盖模块完成/待开发/优化、实际架构与源码、测试/设备/发布风险。用户最新澄清：双方按剩余额度、任务连续性与资源动态分配批次，不固定长期主导方；Codex当前继续集成/共享状态及默认设备远控。见[接续单](../development/CLAUDE-PRIMARY-DEVELOPMENT-HANDOFF.md)及[可直接转发指令](../development/CLAUDE-NEXT-DEVELOPMENT-PROMPT.md)。额度未知不推测，Goal限制不当会员余额；本轮仅文档/登记更新，未发Claude消息/操作权限、未改产品/新增真机或播放验证。以下带日期段落保留各批历史，旧固定主导说法及“第五批排队/TV第二轮运行中/手机包仍最新”不再是当前结论。

TV第二轮07:25结束，四项原生遥控XCTest全过、实例/自有进程清理已复核，真实账号/NAS与TV真机仍未验。第五批6/6纯类型回归已过，但当前移动全配置/新正常包待；13/Pad现装56d9/26b8是前源。第六批审查已交付，密码两类现象未修。总账当前30项开放（14进行中、11待开始、5待验收），114格无新P；盘点核446输入与第二轮冻结哈希一致，没有新产品源码/真机/NAS验证。共享状态/登记已按实际完成释放TV构建/模拟器窗口；NAS暂停、18 hands off保留。

2026-11-02 [第五批集成](../archive/handoffs/2026-11/2026-11-02-CLAUDE-BATCH5-INTEGRATION.md)：四文件精确补丁/释放后接入，实际类型修前3过/1host反例、修后6过，真实事务/完整构建/新正常包待；13/Pad先前56d9/26b8已是前源，latest=false。[TV XCTest](../archive/handoffs/2026-11/2026-11-02-TV-DISCONNECT-XCTEST.md)首轮真实弹框但4焦点断言误定位留失败，原生AX指导仅修测试，第二轮build-for-testing过/运行中；第六批只读审查已交，无新密码运行或修复，NAS/18/114格保持。


2026-11-02 [当前真机正常包](../archive/handoffs/2026-11/2026-11-02-CURRENT-NORMAL-DEVICE-UPDATE.md)：13/Pad精确关联残留App后保留安装56d9/26b8，26/19项及全部偏好同，各2静态窗/13检查器补验已停；用户授权直接远程退出目标App，未部署WDA/改账号。并行[TV确认复用](../archive/handoffs/2026-11/2026-11-02-TV-NATIVE-DISCONNECT-CONFIRMATIONS.md)2TV文件/移动415未变、三TV配置过，CUA无实际弹框留失败/实例清，下一XCUIRemote；非确认/焦点/真实事务或完整读屏验收，NAS/18/114格边界保持。

2026-11-02 [装饰图字号接续](../archive/handoffs/2026-11/2026-11-02-THEME-ARTWORK-SIZING.md)：仅Mine固定装饰示意字号，真实文字仍缩放；1改/445同、移动三配置过，同包phone中文/Pad英文辅助字号实际窗口确认三卡图不裁切、说明状态仍大字和预览往返，实例清/哨兵同。正常Debug已冻结/核签30 Mach-O及29库、IPA与446当前输入通过，未装真机。Claude第五批native AX为权限弹窗阻塞/消息排队，尚未开始；已一次告用户自行处理，未操作权限，四文件独占仍有效，NAS/18边界保持。

2026-11-02 [第三批集成进行中](../archive/handoffs/2026-11/2026-11-02-CLAUDE-BATCH3-INTEGRATION.md)：初六配置/4参数测试过但标准Plus徽标视觉失败保留，fixedSize后三移动配置过。最终同包phone/Pad共4启动窗已核三卡中英文字状态、辅助字号纵排、预览往返及Pad旋转，DEBUG显式跳转实际位移成立；实例清/哨兵同/0新增键。wheel/drag0位移、装饰图大字裁切及完整VoiceOver/性能仍开放，未新正常签名包/真机安装。第五批四文件独立实现已发，尚无交付；NAS/18/TV/Runner限制及114格保持。

2026-11-02 [密码选区诊断/自动接续](../archive/handoffs/2026-11/2026-11-02-PASSWORD-SELECTION-DIAGNOSTICS.md)：只改DEBUG诊断，1改/445同、六配置过/Release无marker。31事件/5输入/9sourceToken，空选区/组合布尔量可见；原首次覆盖发生在显隐前，无trace同样复现，未修密码。双窗结束无默认trace、哨兵同/自建实例清，0真机/NAS；尚无本批正常签名新包，旧设备包不当最新。用户明确Goal自动接续和仅向现有Claude对话发任务，已启用/实际发第三批且0535交付落盘，下一审查接入，114格不变。

2026-11-02 [横屏补验与第三批](../archive/handoffs/2026-11/2026-11-02-IPAD-LANDSCAPE-AND-CLAUDE-BATCH3.md)：无产品修改/新构建，446输入不变；A16/iOS27自建模拟器3窗补Mine横屏独立动作、诊断实际滚动/空态禁用/横竖状态保持及英文标准标签，实例清/合成偏好同，非真机/完整VoiceOver/帧时间验收。Claude第三批新目录a03d6a10/446同源，仅MineView画廊D源码写入，未授编译/运行/设备，尚未观察实施。真机Runner/TV/NAS/18限制保持，旧预检5类失败及114格无新P。

2026-11-02 自动化工具依赖补核：旧iPad WDA profile已于10月25日过期且不含新A16，未安装/启动/重签；旋转/触摸仍待有效驱动窗口。该问题不影响当前正常App有效签名及已成功的四窗隔离启动，不能混为App安装阻塞。

2026-11-02 [Claude第二批集成](../archive/handoffs/2026-11/2026-11-02-CLAUDE-BATCH2-INTEGRATION.md)：只接TVNASViews三处确认动作前清旧错误，1改/445同、415移动输入不变；TV三配置过。逐字提取正式动作的内存隔离回归：旧3过6失败、当前9过0失败，未实例化真实TVAppState/凭据/NAS。原生确认/取消/遥控和真实断开未验，第二批写入/构建槽释放。Pad最新包和四窗证据此前已完，18/TV物理签名/NAS限制保持、旧预检5类失败/114格无新P。

2026-11-02 [iPad接续核包](../archive/handoffs/2026-11/2026-11-02-IPAD-MINE-COMPONENTS-RECHECK.md)：用户退出确认后fresh身份/签名重核，残留进程与已装bundle精确关联后备份并停；首次门禁/目录名检查失败保留，01:39当前a03b/6a58保留安装成功。中英标准/大字4竖屏组件窗实看，摘要时间完整可见，19非诊断及全部原偏好同、测试全停；旋转/交互/完整读屏未验，NAS暂停、Claude设备权限未授、114格无新P。

2026-11-02 [Claude第二批同源分配](../archive/handoffs/2026-11/2026-11-02-CLAUDE-BATCH2-WORKSPACE-HANDOFF.md)：新独立Git目录2a2f0023含446当前接受输入，原HEAD/index不变，第一批目录保留；只授TVNASViews三处确认断开旧错误反馈，编译/模拟器/设备/NAS未授。仅完成分配/登记、未观察实施或交付，不把静态缺陷/任务分配记为已修，114格及既有需求状态保持。

2026-11-02 [Claude首批集成与Mine/诊断](../archive/handoffs/2026-11/2026-11-02-CLAUDE-BATCH1-INTEGRATION-AND-MINE-UI.md)：一个Mine补丁接入，Codex补正式组件DEBUG安全宿主；446输入4改/442同、b946源、六配置/4解析测试过。单个模拟器四窗核说明弹窗/同行独立动作/大字纵排/空态禁用；普通滚动零位移失败保留，原生AX滚动有实际位移，DEBUG页脚遮挡及完整读屏开放。13新正常a03b/6a58保留安装和两窗静态图、全部原偏好同/测试停；未知进程门禁未阻止安装的调度失误已告知并归档，后续失败即停。iPad fresh A16/26.6但未知进程使新包安装在派发前阻止，待用户状态；Claude首批写入/编译槽已释放，下批需新同源基线，未授设备。NAS/18/TV限制保持、旧预检5类失败/既有需求及114格无新P。

2026-11-01 [Claude首批实施交接](../archive/handoffs/2026-11/2026-11-01-CLAUDE-BATCH1-WORKSPACE-HANDOFF.md)：已读20:28审查/20:40确认，登记改为已确认；独立Git目录含446同源输入，本地快照b621d938、原HEAD/index保持。MineView及中英本地化三完整文件授Claude，独有依赖/DerivedData与一个编译槽就绪，尚未观察实施/构建；当前离线预览不含目标正式组件，真机/模拟器运行未授，NAS暂停。报告C固定字号描述与当前源码不符已纠正，A源码成立/B-C呈现待验；TV新窗发现列表为空并已退出、物理目标缺，114格及需求验收保持。

2026-11-01 [iPad接入与分端](../archive/handoffs/2026-11/2026-11-01-IPAD-REJOIN-AND-COLLABORATION.md)：fresh A16/26.6 wired，最新8dbd/dd0b保留安装/19偏好同；旧DVT/CLI失败与Security保留，用户信任后隔离竖屏大字Form实看，测试停/全原值同。Codex主13/TV，Pad预留Claude工作区/窗口交接后用；18今晚hands off，NAS暂停，446源不改、114格无新P。

2026-11-01 [双工具分工/TV历史](../archive/handoffs/2026-11/2026-11-01-AGENT-COLLABORATION-AND-TV-HISTORY.md)：按用户请求落盘协作/Claude入口/资源登记，Codex管集成真机、Claude首批离线只读审查；未启动Claude或实施worktree。TV现能发现并曾开验证码，最新框已消失、提交未确认/连接未验，签名profile缺口独立保留；历史CoreDevice/RSD链已核，Xcode26.6因13兼容链暂留。产品源446输入同，NAS暂停、114格无新P。

2026-11-01 [TV发现分层](../archive/handoffs/2026-11/2026-11-01-APPLETV-DEVICE-HUB-DISCOVERY.md)：用户Device Hub截图不可用；fresh开发清单已无前批目标，仅同名AirPlay不当认证，电视配对发现入口新动作待回报。独立签名缺profile保留，未操作App/Runner/NAS或13；源码无改，114格与既有需求不变。

2026-11-01 [TV临时加入与13大字](../archive/handoffs/2026-11/2026-11-01-APPLETV-REJOIN-AND-IPHONE13-LARGE-TEXT.md)：用户已打开TV，fresh客厅18.2开发连接仍不可用/RSD未发现，正常签名构建缺profile、旧profile过期；未装旧包/未开始TV最新回归，Xcode动作仅问一次待。13同源8dbd/dd0b保留安装/26偏好同，中英文大字Form实看/测试PID全停/全偏好同；NAS仍暂停、0播放，114格无新P。

2026-11-01 [正式导出隔离宿主](../archive/handoffs/2026-11/2026-11-01-EXPORT-NATIVE-HOST.md)：正式Form/State/ShareLink共用、生产懒投影/设置键及schema保持；26导出＋4隔离测试/六配置＋移动核签过。自建模拟器一条000→001→分享→取消回001实际成立且实例清；13当前8dbd/dd0b保留数据安装/26偏好同、iOS16离线Form实看后停。NAS仍暂停、普通入口未验，真实完成/账户绑定/13缓存取消等开放；预检5类旧失败/114格无新P。

2026-11-01 [唯一真机13/离线隐私](../archive/handoffs/2026-11/2026-11-01-IPHONE13-OFFLINE-PRIVACY.md)：用户明确USB13唯一、NAS仍暂停、TV暂不开；bf7源446输入、正常aa25/8e4d保留数据安装/26偏好同。离线隐私/共用清理弹窗实看，但原生Cancel无实际关闭、交互未通过；WDA本地签名过期未改，原失败保留。App已停、全偏好含诊断同；普通启动会恢复NAS故未验，真实分享/清理/播放仍开放，114格无新P。

2026-11-01 [导出裸地址边界](../archive/handoffs/2026-11/2026-11-01-EXPORT-BARE-ADDRESS-BOUNDARIES.md)：修结构裸地址路径/query残留、带点文件误截、URL开头吞文及标签绕过；5新＋18旧共23方法过，旧同组18/5。446输入2改/444同、最终六配置过；预检仍与基线同5类失败。0新模拟器/图/真机/NAS/真实导出，18前批安装包不含本改动；原生宿主/分享/取消/严格匿名仍开放，114格无新P。

2026-11-01 [iPhone18最新包安装](../archive/handoffs/2026-11/2026-11-01-IPHONE18-LATEST-INSTALL.md)：按用户单独请求，446当前输入重建正常Debug、30核签/29库，配对Wi-Fi保留数据Install Complete/lookup及27偏好安装/启动后相同。7304/379e实际启动台已核；初启动错误和仅PID未前台证据保留，激活后成功、0重装。首页NAS恢复中/未连接，域名会话/播放未验；其他设备/NAS任务仍暂停，114格无新P。

2026-11-01 [完整导出函数/偏好校验](../archive/handoffs/2026-11/2026-11-01-DATA-EXPORT-PAYLOAD-AND-PREFERENCES.md)：正式页接纯生成器，未选不读，三枚举校验偏好/未知提醒kind省略且不回写。10完整生成＋8文字回归过，旧同组16/2；8选择/27合法偏好/完整v1黄金JSON已核。446输入2改/444同、最终六配置过；分享Form源码同，0新模拟器/真机/NAS/真实数据。真实绑定/分享/读屏与严格匿名、Pad/签名阻塞保持，114格无新P。

2026-11-01 [诊断入库前脱敏](../archive/handoffs/2026-11/2026-11-01-DIAGNOSTIC-PRIVACY-AND-PERSISTENCE.md)：record按敏感键整值保护，显示/导出共享文本规则，表达式一次编译；旧缓存原文不改，原entry/保存批次/清除逻辑保持。18项隔离store/entry/导出过、旧源12/6，130报告工具例过；中英文说明各1值改、UI待验。446输入/4既有文件/其余442同，最终六配置过；0新模拟器/真机/NAS/真实日志，签名/Pad阻塞和严格匿名/完整payload待验，114格无新P。

2026-11-01 [导出文本脱敏](../archive/handoffs/2026-11/2026-11-01-EXPORT-TEXT-PRIVACY-REGRESSION.md)：正式三处自由文本接导出专用函数，完整引号秘密/内嵌URL/末尾孤立反斜杠补防护；日志格式与schema/分享动作保持。8项隔离纯函数XCTest过，旧函数2过6失败，候选/框架失败保留；446输入/3既有文件/其余443同，最终六配置过，0新模拟器/图/真机/NAS/真实导出。严格匿名、完整payload/真实分享/读屏仍待，签名/Pad阻塞保持，114格无新P。

2026-11-01 [预览页脚与TV服务](../archive/handoffs/2026-11/2026-11-01-PREVIEW-FOOTER-AND-TV-SERVICE-REGRESSION.md)：移动Debug标记入滚动内容；TV补焦点后最终三主题/字号遥控例过，大字240点位移/6图实看。Pad采图超时；宿主context单审后正式连接行改“当前 NAS 登录配置”，真实会话/文案UI待验。446输入/3既有文件/其余443同，最终六配置/UI构建过，5实例清；签名旧阻塞，0真机/NAS/播放，114格无新P。

2026-11-01 [离线设置补验](../archive/handoffs/2026-11/2026-11-01-OFFLINE-SETTINGS-RECOVERY-AND-PRIVACY-PREVIEW-THEME.md)：空间恢复后最终六项模拟器/无签名编译过；普通手机签名缺profile、TV旧签名阻塞，未生成新签名候选。只修两处Debug子页背景；手机/Pad补验目录、外观、凭据/导出，Pad同步大字竖横屏可见。TV工具两次超时，Pad英文页脚预览标记遮挡待修；四任务实例全清，0真机/NAS/播放，114格无新P。

2026-11-01 [播放器服务清单共用行](../archive/handoffs/2026-11/2026-11-01-SHARED-PLAYER-SERVICE-INVENTORY-ROWS.md)：四服务顺序/图标/状态及未接原生说明共用，清单与授权分开，模型/发现/播放不改。446输入/5既有源资源/其余441同，两语言各加10键、原值保持。初始措辞六配置过后改为清单显示在线，最终仅TV模拟器过；移动模拟器触2GiB保留线主动终止，余配置未重建，无新候选。旧签名包明确不匹配当前源；空间约3.55GiB已阻止采图，0模拟器/图/真机/NAS/播放，UI未验，114格无新P。

2026-11-01 [三端共用卡片选项](../archive/handoffs/2026-11/2026-11-01-SHARED-APPEARANCE-CARD-OPTIONS.md)：外观三个Toggle共用名称/暖色图标与原Binding，TV保留平台项，settings外观目的地挂内存预览。首轮焦点图标对比不足留存排除，修正后1唯一原生遥控例过、2最终图已看。446输入/6既有源资源测试/其余440同，最终六配置与UI构建过；两语言各仅2值修改/键集保持。2自建TV实例全清，移动未达6GiB门槛未开，30核签候选未装、TV正常签名旧阻塞；0真机/NAS/真实偏好操作/播放，114格无新P。

2026-11-01 [电视连接卡片遥控回归](../archive/handoffs/2026-11/2026-11-01-TV-CONNECTION-REMOTE-REGRESSION.md)：仅既有TVLaunchTests新增1原生遥控例，NAS/JF合成状态切换、左右焦点往返与脱敏显示实际断言过，2附件实看；正式产品代码不改。446输入/1既有测试文件/其余445同，UI构建及六配置核对过；1自建实例全清/hash哨兵保持，移动未达6GiB门槛未开，30核签候选未装、TV正常签名旧阻塞。旧电脑按键无变化记录保留，实体遥控器/真实连接/读屏仍未验，0真机/NAS/播放，114格无新P。

2026-11-01 [共用连接地址展示](../archive/handoffs/2026-11/2026-11-01-SHARED-CONNECTION-ADDRESS-DISPLAY.md)：提取TV既有地址脱敏为NetworkConnectionAddress，移动备用媒体入口、共用服务详情及TV原包装共用，真实URL/授权/请求/导航/播放保持。446输入/5既有改动含测试/其余441同，15测试（新增2）及最终六配置过；首轮移动可选字符串编译失败留存、仅补占位后重建。移动30核签候选未装、TV正常签名旧阻塞，0新模拟器/图/真机/NAS/真实凭据/播放，旧TV切换及移动UI未验，114格无新P。

2026-11-01 [电视连接状态与地址展示](../archive/handoffs/2026-11/2026-11-01-TV-CONNECTION-STATUS-AND-ADDRESS-PRESENTATION.md)：NAS保存配置不再显示已登录，两卡复用既有地址脱敏，Docker说明对齐现有默认；真实登录/退出/服务过滤/播放保持。446输入/4既有改动/其余442同，六配置编译、4参数测试与纯函数合成反例过，首次检查脚本可见性失败保留。TV仅1静态窗已看，切换按键无变化未验；1自建实例全清。移动低于启动预算、30核签候选未装，TV正常签名旧阻塞；0真机/NAS/真实凭据/播放，114格无新P。

2026-10-31 [凭据状态与导出选择行](../archive/handoffs/2026-10/2026-10-31-CREDENTIAL-STATUS-AND-EXPORT-SELECTION-ROWS.md)：正式手机/Pad与预览共用保存状态/三选项行，状态改为已保存/未读取到，不等同NAS连接；暖色图标、大字纵排、零选择提示接入，真实读取/清除/导出生成保持。446输入/4既有改动/其余442同，最终六配置编译过，移动30核签候选未装、TV正常签名旧阻塞；0模拟器/新图/真机/NAS/凭据读取/清理/导出/播放，UI待预算达标后验，未重跑旧单元，114格无新P。

2026-10-31 [清理范围与导出说明](../archive/handoffs/2026-10/2026-10-31-PRIVACY-CLEANUP-SCOPE-AND-EXPORT-COPY.md)：手机/Pad正式页及预览共用清理确认，说明网页数据/临时下载及重新登录影响；导出移除完全匿名的错误保证，动作/脱敏实现保持。446输入/6既有改动/其余440同，最终六配置编译与4参数测试过，2合成自由文本反例核实、非完整导出测试；移动30核签候选未装，TV正常签名旧阻塞；预算不足0模拟器/新图，0真机/NAS/清理/导出/播放，114格无新P。

2026-10-31 [同步范围与可用状态](../archive/handoffs/2026-10/2026-10-31-SHARED-SYNC-SCOPE-AND-AVAILABILITY.md)：正式移动与TV页共用三类资料说明；TV仍明确暂不可同步，移除开发签名术语，原云操作/账号/存储/播放保持。446输入/7既有改动/其余439同，六配置编译及4参数测试过，移动30核签候选未装；手机标准与TV标准/大字共3静态窗已看，Pad低于6GiB启动门槛未开；2实例清，TV正常签名旧阻塞，0真机/NAS/播放，114格无新P。

2026-10-31 [文件夹反馈与遥控](../archive/handoffs/2026-10/2026-10-31-FOLDER-EDITOR-FEEDBACK-AND-REMOTE.md)：离线预览清除旧反馈；TV两新增方向/Select用例过；手机/Pad反馈后半段均因2GiB运行保留线中断，保失败边界。446输入/2既有改动/其余444同，六配置编译、移动30核签候选未装，TV正常签名旧阻塞；3实例清，0真机/NAS/播放，114格无新P。

2026-10-31 [密码事件诊断](../archive/handoffs/2026-10/2026-10-31-PASSWORD-INPUT-EVENT-DIAGNOSIS.md)：原表单控件替换和旧桥接编辑状态不一致已取得事件证据；定向试改手机窗通过、Pad大字号覆盖初值失败，整项撤回。最终只保Debug显式诊断，产品行为未修；446输入/其余444同、六配置编译、移动30核签候选未装，TV正常签名旧阻塞保持；5密码实例清，0真机/NAS/播放，114格无新P。 接续同包fresh手机补folder-edit交互：原/等价路径保存禁用、合成浏览/非法路径错误更正/取消再重提可达，非真实浏览或事务；本批合计6实例已清。

2026-10-31 [表单交互与密码反例](../archive/handoffs/2026-10/2026-10-31-CONNECTION-FORM-INTERACTION-AND-PASSWORD-REGRESSION.md)：手机/Pad补字段语义、非法端口更正与夹具取消的实际观察；TV仅共用操作区静态图、动作未验。密码显隐键盘丢失、试改后覆盖输入仍未修，两个方案均撤回。 445输入全恢复/0正式改动，5任务实例清、0真机/NAS/播放；既有移动签名候选保持，TV签名仍阻塞。

2026-10-31 [共用WebDAV字段语义](../archive/handoffs/2026-10/2026-10-31-SHARED-WEBDAV-FIELD-ACCESSIBILITY.md)：共用WebDAV添加/编辑补6个明确读屏名称及3填写提示；只语义元数据，无新UI/VoiceOver实际回归。 445输入/1既有文件/其余444同，六配置编译过，移动30核签候选未装；TV正常签名仍阻塞、只无签名编译，0新模拟器/真机/NAS/播放，114格无新P。

2026-10-31 [原生事件与返回记忆](../archive/handoffs/2026-10/2026-10-31-NATIVE-FOCUS-EVENT-ORDER-AND-MEMORY.md)：事件证实原生先移动/源回调后到及确认目标漏记忆；两处定向修正后关闭诊断6唯一UI与fresh2例过，真实返回/图片仍待验。 445输入/5既有+1新，41单元/6唯一UI+fresh2重复例过，失败留存；6实例清，移动核签候选未装；TV无签名编译过、正常签名阻塞，0真机/NAS/播放，114格无新P。

2026-10-31 [弹层返回与焦点反例](../archive/handoffs/2026-10/2026-10-31-DETAIL-PRESENTATION-RETURN-AND-FOCUS-REGRESSION.md)：补sheet/fullScreen合成返回测试，同时复现上批动态焦点反例；2轮3/1及2/2，实验撤回，稳定恢复仍未解决。 444输入/3个Debug测试文件，正常构建核签过但非UI通过包，2实例清，0真机/NAS/播放，114格无新P。

2026-10-31 [动态详情与长列表](../archive/handoffs/2026-10/2026-10-31-DYNAMIC-DETAIL-FOCUS-AND-LONG-ROWS.md)：动态文件失效/人物重排恢复已由独立会话与实时控制器统一；长列表末项实测可达，正式资料/图片与播放返回待验。 39单元/4最终唯一UI过，前4轮失败保留；444输入、双端各配置构建/核签候选过未装，5任务实例清，0真机/NAS/播放，114格无新P。

2026-10-31 [网络详情文件焦点](../archive/handoffs/2026-10/2026-10-31-NETWORK-DETAIL-FILE-FOCUS.md)：网络详情TV正式接共用焦点Scope和文件选择图；原播放/资料读取同。前两轮各5过1失败已保留，人物入口与更新后落焦修正后最终6UI过。 442输入/7既有+1新，29单元/6唯一UI及双端各配置构建/核签候选过未装；3实例清，0真机/NAS/播放，114格无新P。

2026-10-31 [TV顶部操作焦点](../archive/handoffs/2026-10/2026-10-31-TV-DETAIL-ACTION-FOCUS.md)：TV详情顶部retry/简介移除后规范化默认动作并按需恢复，动作左右明确次序；网络多文件区域接共享图仍待。 7既有源/测试、441输入，24单元/4UI（5新单元/1新UI）及双端各配置构建/核签候选过未装；1实例清，0真机/NAS/播放，114格无新P。

2026-10-31 [TV详情重试焦点](../archive/handoffs/2026-10/2026-10-31-TV-DETAIL-RETRY-FOCUS.md)：TV详情相关重试纳入共用纯焦点图，补上下/记忆/消失fallback与滚动落焦；3模拟器方向键及Select用例过，正式client页面仍待验。 5既有+2新源/测试、441输入，19单元/3唯一UI用例、双端各配置构建/核签候选过未装；2实例清，0真机/NAS/播放，114格无新P。

2026-10-31 [演职状态一致性](../archive/handoffs/2026-10/2026-10-31-CREDITS-STATE-PARITY.md)：Jellyfin三端复用网络库已有演职资料分类/提示，区分读取中/缺失/失败，有姓名缺图不报缺资料；TV相关失败重试也统一。 8既有源/资源、439输入，12既有测试/双端各配置构建/核签候选过未装；13静态窗/3实例清，0真机/NAS/播放，114格无新P。

2026-10-31 [搜索归属与详情提示](../archive/handoffs/2026-10/2026-10-31-SEARCH-REQUEST-OWNERSHIP.md)：移动搜索复用公开MediaReadState代次，当前词/取消/ticket三重校验，补同词重试；TV详情失败接Notice并局部暗色及统一按钮。 6既有源/测试、439输入，9既有+3新回归/双端各配置构建/核签候选过未装；9静态窗/3实例清，0真机/NAS/播放，114格无新P。

2026-10-31 [缓存内容展示](../archive/handoffs/2026-10/2026-10-31-CACHED-CONTENT-PRESENTATION.md)：移动媒体集/剧集实际接懒加载共用Content容器，加载/失败保留已有内容；首次失败与空/搜索无结果区分，剧集专属文案补齐，原请求/恢复同。 6既有源/资源、439输入，4参数测试/双模拟器及签名Debug/核签候选过未装；14静态窗/3实例清，Release未重跑，0真机/NAS/播放，114格无新P。

2026-10-30 [共用首页失败提示](../archive/handoffs/2026-10/2026-10-30-SHARED-HOME-LOAD-PRESENTATION.md)：移动/TV Jellyfin首页主失败实际接LoadFailure，按可见内容选EmptyState/Notice；TV两架子部分失败接Notice，原refresh/reload/任务同。 7既有源/资源、439输入，4参数测试/双端模拟器与签名Debug/核签候选过未装；9静态窗/3实例清，Release未重跑，0真机/NAS/播放，114格无新P。

2026-10-30 [标题与滚动核对](../archive/handoffs/2026-10/2026-10-30-WALL-NAVIGATION-TITLE.md)：正式网络墙与Debug样例去除叠加空标题，iOS保库名/TV保原标题；三端各1窗过；手机大字滚动输入未取得实际位移，可达性仍待核。 2既有源/439输入，双端模拟器及签名Debug/核签候选过未装；Release/参数测试未重跑，4自建实例清，0真机/NAS/播放。

2026-10-30 [共用加载失败提示](../archive/handoffs/2026-10/2026-10-30-SHARED-MEDIA-LOAD-FAILURE.md)：TV首次失败用共用EmptyState，有海报的失败在网格后接公开MediaLibraryNotice；网络三端提示实际复用Notice，保原message/id/恢复动作。 5既有源/439输入，4参数测试/双端各配置构建/核签候选过未装；空间恢复后同包补验，本批15静态窗：12过/3未过（TV5/手机3/Pad4），4实例清；首次预算阻塞与失败均保留，0真机/NAS/播放，114格无新P。

2026-10-30 [共用媒体空态](../archive/handoffs/2026-10/2026-10-30-SHARED-MEDIA-EMPTY-PRESENTATION.md)：公开MediaLibraryEmptyState已接移动JF空态/媒体集失败、TV库/搜索/账号空态和网络墙；图标/字号/留白同源，源条件/本地化/动作及请求不变。 6既有源/439输入，4既有参数测试/双端各配置构建/核签候选过未装；初15窗预算阻塞留档，空间恢复后TV5静态窗通过/1实例清、手机Pad10窗仍待，0真机/NAS/播放，114格无新P。

2026-10-30 [分类与空态](../archive/handoffs/2026-10/2026-10-30-WALL-CATEGORY-AND-EMPTY-SELECTION.md)：海报墙分类高亮/搜索/可见作品共用MediaWallSelection；失效分类回退、默认分类保留，空库/无结果/附加视频隐藏分别提示，清除搜索复用原动作。 439输入、9新+18既有共27测试及双端各配置构建/核签候选过未装；三端12窗磁盘预算阻塞，0实例/图/真机/NAS/播放，114格无新P。

2026-10-30 [首页/墙读取恢复](../archive/handoffs/2026-10/2026-10-30-SHARED-HOME-WALL-READ-RECOVERY.md)：海报墙实际接首页本机读取内容和按钮；两错分开、加载无重试、成功收起，原网格保留。新重读独立页面任务，原焦点/版本补扫任务字节同。 437输入、7既有测试/双端各配置构建/核签候选过未装；三端24静态窗均预算阻塞、0实例，尚无本批新图，实际交互未验，0真机/NAS/播放，114格无新P。

2026-10-30 [首页本机读取恢复](../archive/handoffs/2026-10/2026-10-30-HOME-LOCAL-READ-RECOVERY.md)：首页新增独立本机读取进度/失败/未完成及重试，操作错误不再遮盖本机错误，原库保留；重试沿页面.task调用原refresh。 437输入、7既有测试/双端各配置构建/核签候选过未装；TV7静态窗、1实例清，移动14窗磁盘预算阻塞，0真机/NAS/播放，114格无新P。

2026-10-30 [本机读取状态](../archive/handoffs/2026-10/2026-10-30-LOCAL-LIBRARY-READ-STATES.md)：本机库不存在时不再仅转圈：按读取中/失败/未完成/入口变更提示；正式refresh加入请求归属，旧读取错误不覆盖重试。 7测试/双端各配置构建及核签候选过、未装；TV6静态窗，2实例清，移动12窗磁盘预算未达，0真机/NAS/播放，114格无新P。

2026-10-30 [首页/墙共用状态](../archive/handoffs/2026-10/2026-10-30-SHARED-HOME-AND-WALL-STATUS.md)：ActivityContent/NoticeContent实际接首页Section和海报墙主题卡片；TV字号不再依赖父容器。墙菜单先核当前库再核canCancel能力，内联取消ID独立，模型/网格/搜索/导航/焦点回调/播放保持。4既有源、4参数测试/串行双端各配置构建过，核签候选未装；仅TV6静态窗，1实例清，移动12窗因磁盘预算未验，实际菜单/取消/返回仍待。0真机/NAS/播放，114格无新P。

2026-10-30 [首页整理状态](../archive/handoffs/2026-10/2026-10-30-LIBRARY-SCAN-STATUS-PRESENTATION.md)：正式三端首页共用进度/更新/操作提示，置于内容前部，文件数含义明确；只读canCancelScan控制真实扫描入口，所有model方法/导航/源/存储/播放保持，savedMedia同body一次。3既有源、4参数测试/双端各配置构建过，核签候选未装；手机5+TV3静态窗过、2实例清，Pad磁盘预算阻塞，实际取消/返回未验。海报墙仍旧状态实现、下一需接共享内容；0真机/NAS/播放，114格无新P。

2026-10-30 [连接详情分组](../archive/handoffs/2026-10/2026-10-30-SHARED-CONNECTION-DETAIL-GROUPS.md)：正式三端共用设置与媒体文件夹分区，添加与关联目录同组、空态保留添加，路径修改说明准确；关联列表同body一次过滤。原sheet/回调/凭据/目录/播放保持。3既有源、4参数测试及双端各配置构建过，核签候选未装；最终三端9静态窗核过（8自动+1人工OCR复核）、6自建实例清；初Debug大字标识重叠失败保留排除，改背景重采；离线包无损整理释放1.44GiB后补完移动端。真实交互/映射未验，0真机/NAS/播放，114格无新P。


2026-10-30 [已有连接状态](../archive/handoffs/2026-10/2026-10-30-EXISTING-CONNECTION-PREPARATION.md)：正式三端接共用准备/错误/重试/返回页；返回文案覆盖多宿主，本地同步准备按取消/attempt检查后提交路径与source，原凭据/目录回调/播放保持。3既有源、4参数测试及双端各配置构建过，候选核签未装；仅TV最终3窗（2自动+1人工解决OCR漏字），初3排除/超时保留，2自建实例清。手机/Pad受磁盘预算阻塞，真实交互未验；0真机/NAS/播放，114格无新P。

2026-10-30 [添加媒体文件夹](../archive/handoffs/2026-10/2026-10-30-SHARED-SOURCE-ADD-CHOICES.md)：正式三端共用已有/新增连接和协议状态；已有WebDAV复用连接管理行，新增明确HTTP/HTTPS。SMB/FTP静态“暂未开放”且TV无前进箭头；来源同body取一次，连接专用模式不取。原选择/凭据/事务/播放保持。3既有源、4参数测试、9最终静态窗与双端各配置构建过，核签候选未装；首Debug提示重叠失败排除，5自建实例清，0真机/NAS/播放，114格无新P。实际交互未验。

2026-10-30 [连接管理分组](../archive/handoffs/2026-10/2026-10-30-SHARED-CONNECTION-INVENTORY.md)：正式三端共用有条件的存储/文件夹/服务分组，空服务不占位，旧来源说明对应真实目的地；全局/连接详情共用来源+路径行和语义文字色，NAS名需匹配账号/地址。来源列表同body只取一次，原事务/播放保持。3既有源、4参数测试、9最终静态窗与双端各配置构建过；初版排除，9自建实例清，核签候选未装，0真机/NAS/播放，114格无新P。真实映射/交互未验。

2026-10-30 [文件夹选择状态](../archive/handoffs/2026-10/2026-10-30-SHARED-FOLDER-PICKER-STATES.md)：正式三端共用路径/子目录/读错/选错/加载及忙碌展示，空根不可选文案修正；冻结选择路径，同步阻父页取消/名称修改和TV返回，过期读取成功/失败受Request与取消检查。3既有源、14既有测试、13静态窗及双端各配置构建过，30/27核签候选未装；实际目录/交互未验，0真机/NAS/播放，114格无新P。下一连接管理分组/缺服务空态。

2026-10-30 [本机资料表单](../archive/handoffs/2026-10/2026-10-30-SHARED-LOCAL-CORRECTION-FORM.md)：正式三端与离线场景共用字段/本机操作/保留原资料，宽屏固定字段并排、大字上下排；错误独立、改草稿清旧错误，更新中禁用重复动作/返回。原校验/存储事务与播放保持。3既有源、4参数+10既有纠错测试、12静态窗及双端各配置构建过；候选未装，0真机/NAS/播放，114格无新P，真实交互/持久化未验。下一步文件夹选择页。

2026-10-30 [已有播放限制说明](../archive/handoffs/2026-10/2026-10-30-SHARED-PLAYBACK-LIMITATION-NOTICES.md)：网络详情单文件和多文件行共用ISO/来源/格式说明，先看原canPlay，仅加UI原因；原按钮/选择/路线及JF/设备文件保持。4既有源、4参数测试、9静态窗及双端各配置构建过，候选未装；0真机/NAS/播放，114格无新P。真实来源能力与播放仍待，下一步本机资料修改表单。

2026-10-30 [共用文件字段](../archive/handoffs/2026-10/2026-10-30-SHARED-FILE-INFORMATION.md)：移动JF/网络与TV JF接共用字段/格式化；大字上下排、空值不占位，网络扩展名/目录/来源分层，TV只读可选字段和新折叠焦点逻辑接入。7既有源、4离线参数测试、只读模型3例/方向函数9分支、6静态窗与双端各配置构建过；候选未装，0真机/NAS/播放，114格无新P。真实遥控/展开/字段读取及单文件不可播放说明仍待。

2026-10-30 [多文件选择区](../archive/handoffs/2026-10/2026-10-30-SHARED-MULTI-FILE-SELECTION.md)：网络详情三端共用可见分段/原盘选择区和文件行，原文件名/已知格式容量/不可播放说明分层，技术资料继续折叠；原选择动作/能力/归并/播放保持。4既有源、22既有测试、6静态窗及双端各配置构建过，核签候选未装；0真机/NAS/播放，114格无新P，真实点击/长列表及主片/续播仍未验。

2026-10-30 [电视季网格](../archive/handoffs/2026-10/2026-10-30-TV-SEASON-POSTER-GRID.md)：网络季页改用TV Jellyfin的共用网格/16:9卡片/焦点边框及同一密度设置，移动仍共用剧集行；2既有源、24既有测试、5静态窗和双端各配置构建通过，候选未装。0真机/NAS/播放，方向/真实图片与多文件选择仍未验，114格无新P。

2026-10-30 [剧集行/简介共用](../archive/handoffs/2026-10/2026-10-30-SHARED-EPISODE-ROWS-AND-SYNOPSIS.md)：移动JF与三端网络季页接MediaEpisodeRow；空白简介收起、iOS大字完整显示/不留无效展开，TV正文跟宿主颜色。文件数量明确“视频文件”，不算唯一集数或多版本归并。7既有源/435输入同、22既有测试及双模拟器Debug/签名Debug/无签名Release过；10有效静态窗，首手机同名图覆盖排除并仅补1窗，4自建实例清。30/27核签候选未装，0NAS/真机/播放，114格无新P。TV JF剧集仍网格/真实图片与交互未验。

2026-10-30 [文件夹编辑与等价路径](../archive/handoffs/2026-10/2026-10-30-FOLDER-EDITOR-CONTEXT-AND-NOOP.md)：三端实际共用当前库/原路径/新路径/错误/忙碌/操作表单；等价路径在凭据/扫描前返回，未改路径不重建。5既有源/435输入同，22测试及12静态窗过；双模拟器Debug/签名Debug/无签名Release与30/27核签候选过未装。大字OCR图标干扰失败保留，只补未过窗，4自建实例全清。0NAS/真机/播放，114格无新P，真实目录和完整交互仍待。

2026-10-30 [演职资料状态与请求隔离](../archive/handoffs/2026-10/2026-10-30-MEDIA-DETAIL-READ-STATES.md)：三端网络库分读取中/成功空/失败，已有姓名继续显示；NFO与人物补读用身份+每次Ticket隔离陈旧成功/失败/取消。4既有+2新增文件/435输入同，26测试及9静态组件窗过，双模拟器Debug/签名Debug/无签名Release编译过；30/27核签候选未装。编辑事务仅核既有临时存储测试，0NAS/真机/播放，114格无新P；真实图片/横滑/焦点仍待。

2026-10-29 [人物横向共用与TV焦点](../archive/handoffs/2026-10/2026-10-29-SHARED-PEOPLE-SCROLLER-AND-TV-FOCUS.md)：正式三端多来源共用横向容器，TV网络人物补只读焦点/共用暖色边框；TV Jellyfin原方向状态保持。5源/433输入、6测试及双端Debug/Release编译过；仅3静态基线成立，手机横滑无确认位移、TV交互超时清理，均未判交互PASS。3自建实例全清，候选核签未装；0NAS/真机/播放，114格无新P。

2026-10-29 [人物卡与离线返回](../archive/handoffs/2026-10/2026-10-29-SHARED-CAST-CARDS-AND-OFFLINE-RETURN.md)：人物卡大字160宽/完整姓名角色，TV最多2行、空角色不伪造；三端Jellyfin/网络人物位共用占位图，图片任务/URL及播放源码保持。6既有源/433输入同、6既有测试/双模拟器Debug/签名Debug/无签名Release过；10组件窗（4手机/3Pad/3TV）文字/背景及抽图核过。独立同包手机进详情返回静态区域相同，非真实来源/动画闪动验收；初导航超时/截图148保留，短流程复查完整，4自建实例全清。30/27核签候选未装，0NAS/真机/播放，114格无新P；下一横滑/TV焦点/缺资料。

2026-10-29 [媒体头图与标题自适应](../archive/handoffs/2026-10/2026-10-29-ADAPTIVE-MEDIA-HERO-AND-POSTER-TITLES.md)：共用iOS Hero随内容增高、辅助字号上下排，Heading大字完整换行；海报大字不限行，TV标准标题预留两行对齐。4既有源/433输入同、6既有测试、双模拟器Debug r2/签名Debug/无签名Release过；12组件窗（4手机/5Pad含真实旋转横屏2/3TV）文字/连续背景及关键图核过，非真实图片/头像/完整交互验收。初版接口编译失败保留并修正，3自建实例全清；30/27核签候选未装。0NAS/真机/播放，114格无新P；下一人物区/缺资料与返回。

2026-10-29 [隐私摘要与确认提示](../archive/handoffs/2026-10/2026-10-29-SHARED-PRIVACY-SUMMARY-AND-RESET-PROMPT.md)：三端正式隐私页共用四项数据保存范围和暖色/大字正文；TV连接配置/管理保留，iCloud未接入如实说明。移动重置信任先alert确认，原clearAll/缓存/钥匙串删除实现不改。7既有文件/433输入同，4参数测试/资源检查与移动模拟器r2/TV模拟器r3/签名Debug/无签名Release过；12最终隔离窗（5手机含英文/4Pad/3TV）文字/背景及关键实图已核，确认框显式取消/重置可见，但未点按钮或执行清除。首版无取消浮层及TV构建目录锁失败保留，提示已修正/编译顺序重跑过，4自建实例全清；30/27核签候选未装。0NAS/真机/播放，114格无新P；下一媒体缺资料/横屏大字。

2026-10-29 [Plus共用概览](../archive/handoffs/2026-10/2026-10-29-SHARED-PLUS-OVERVIEW-AND-ACCESSIBLE-CARDS.md)：正式手机/Pad/TV共用状态、开放说明与四功能卡片，移除尚不能购买的月年价格选择及死分支，原权益判断/Debug active不改；TV明确会员与iCloud未接入。标准字号同排等高双列、辅助字号单列，宿主延续主题。7既有文件/433输入同，4参数测试/资源检查及双模拟器Debug r2/签名Debug/无签名Release过；12最终隔离窗（5手机含英文/4Pad/3TV）文字/背景与抽图已核，非真实会员或完整导航验收。首轮大字仍双列失败保留并修正，6自建实例全清；30/27签名候选未装。0NAS/真机/播放，114格无新P，真实隐私页不变，下一继续。

2026-10-29 [共用帮助与正文精修](../archive/handoffs/2026-10/2026-10-29-SHARED-HELP-TOPICS-AND-ARTICLE-POLISH.md)：正式手机/Pad新增使用指南，三端共用连接/媒体/隐私专题及正文，TV另有遥控器专题并保留两列卡片/返回；移动中英文补齐，正文改primary/支持大字。7既有源/433输入同、4场景测试/资源检查与双模拟器Debug/签名Debug/无签名Release过；12最终隔离窗（5手机含英文/4Pad/3TV）文字及背景稳定过、关键图已看，非完整帮助/交互验收。首版截图及中断清理保留，全部自建实例已清；30/27核签候选未装。0NAS/真机/播放，114格无新P；Plus/真实隐私操作未迁移，下一继续。

2026-10-29 [WebDAV表单精修](../archive/handoffs/2026-10/2026-10-29-WEBDAV-FORM-POLISH-AND-OFFLINE-PREVIEW.md)：正式添加/编辑复用同一表单和主次操作，新增密码显隐、辅助字号上下排、顶部错误/忙碌提示，iOS主题导航/按钮内边距对齐；原HTTP/HTTPS/端口/路径解析和连接事务不变。4既有源/433输入，24既有模块测试与双模拟器Debug/签名Debug/无签名Release过，24最终隔离窗经文字及相邻背景采样核对、关键实图已看；非完整交互/真机验收。白屏/冲淡颜色及主动中断原样保留，全部自建实例清理；30/27核签候选未装。0NAS/真机/播放，114格无新P；下一设置子页与媒体细节，仍6.1。

2026-10-29 [设置入口与默认项共用](../archive/handoffs/2026-10/2026-10-29-SHARED-SETTINGS-CATALOG-AND-DETAIL-ROWS.md)：正式Mine/TV设置直接用同一6项清单及暖色标签；播放器默认两行共用，iOS保留本地化、大字上下排，TV仍原卡片/真实目的页。6既有源/433输入、4场景测试与双模拟器Debug/签名Debug/无签名Release过，25最终离线预览窗文字过/抽图实看，非完整设置与遥控验收。原并发白屏和明确磁盘满分别保留，清12个未安装中间包、5个任务实例，最终两候选已重新冻结未安装。0NAS/真机/播放/新114格P；下一设置子页与连接表单，仍6.1。

2026-10-29 [离线媒体场景](../archive/handoffs/2026-10/2026-10-29-OFFLINE-MEDIA-UI-SCENES.md)：三端共用Debug合成数据与真实媒体组件，@main先选隔离根再创建普通账号/同步；4模块过、双模拟器Debug/签名Debug/无签名Release编译过，433输入同，30最终模拟器窗页文字核对成立、抽图已看，失败原样保留。30/27签名候选未装真机，0NAS/真实播放/114格新P；只覆盖媒体组件/状态，四Tab/完整设置/大字/交互仍待。用户进一步限定未来数日打磨细节，全部真机/NAS等恢复后；按[场景规范](../testing/OFFLINE_MEDIA_UI_SCENARIOS.md)继续，仍6.1。

2026-10-29 [NAS独立优化审查](../archive/handoffs/2026-10/2026-10-29-NAS-INDEPENDENT-AUDIT-AND-FIRST-FIXES.md)：用户授权NAS修复期间集中三端UI/竞品及本地可验证工作，形成[执行清单](NAS_INDEPENDENT_WORK_PLAN.md)，不另建编号。确认并修正手机旧MobileVLCKit说明，双端读共用视频引擎摘要；TV设置顺序对齐移动。五份既有输入变化、430冻结同，1既有引擎测试/双普通Debug/30与27签名过，候选未装；0NAS/设备控制/蜂窝/新114格P，未改实际播放路线。完整三端视觉/本地协议等仍待，不把计划当交付；本批未重建Release。下一优先无NAS真实组件场景、主题/设置及媒体页核对，NAS网络性能继续暂停。

2026-10-29 [离线整合恢复／共用跳转执行](../archive/handoffs/2026-10/2026-10-29-SHARED-SEEK-COMMAND-EXECUTION.md)：用户将NAS处置留到回家，重新授权离线App统一；NAS访问/真机安装调试仍暂停。PlaybackSeekCommandExecutor实际接移动AV/KS与TV AV/KS，同一主线程准入/清待完成/读最新意图/时钟更新；受控旧TV暂停被autoPlay覆盖红测保留并转绿，原生遥控最新意图亦覆盖。430输入/双签名Debug及无签名Release编译过，32共用/61TV全过，移动33过1PiP模拟器跳过；30/27 Mach-O核签候选未安装。0NAS/设备/蜂窝/新性能窗，114格无新P；原生renderer/预热和服务端协商仍适配，未改库核心/性能参数，仍6.1，旧凭据/SID不自动复用。下方事件“开发暂停”为此前中断状态，仅离线开发现已恢复。

2026-10-29恢复方案补充：用户正在比较仅清数据保留DSM、重装DSM及是否重做引导，方案未定；数据格式化不清系统分区，源电脑经共享加密与NAS系统受侵均未判明，未执行NAS操作或任何清盘。

2026-10-29 [NAS勒索事件／开发暂停](../archive/handoffs/2026-10/2026-10-29-NAS-INCIDENT-AND-DEVELOPMENT-PAUSE.md)：用户报告NAS文件加密并提供勒索说明照片；实际变种、入口、范围未知。人在单位，可请家人断网，倾向直接关机后回家干净重建并可接受数据损失；关机/隔离尚未确认，助手0NAS操作。当前项目1438文件和本地Git6127blob对已知凭据三种表示均0命中，但私有明文JSON及此前HTTP/聊天风险确实存在，不能排除或归因；两份已核文件权限收紧0600、内容/证据保留。开发暂停：中断的共用seek执行器只32模块测试过，TV红测旧源复现失败留存，绿色接入/当前源码构建未做；最后已验包仍428旧候选，不能代当前源码。0新真机/蜂窝/性能P，旧凭据/SID不得自动复用，后续NAS操作须用户重新授权。

2026-10-29 08时[共用seek与换源边界](../archive/handoffs/2026-10/2026-10-29-SHARED-SEEK-AND-HANDOFF-BOUNDARIES.md)：Container Manager仍修复，本批继续离线；PlaybackSeekState实际接移动AV/KS和TVAV/KS，统一待完成目标/边界/迟到回调/失效，TV片尾对齐手机既有0.1秒余量；PlaybackHandoffBoundary共用seek/PiP规则，TV候选等待中新时间线会弃旧保原。428输入/双端签名Debug与无签名Release编译过，26共用/55TV全过，移动34项33过1因模拟器PiP跳过。签名包已冻结未安装，0真机/NAS/蜂窝/性能窗，不增114格P；原生命令执行、完整换源适配与最新播放意图竞态继续待核，未动库核心或性能参数，仍6.1。

2026-10-29 07时[共用会话资源批](../archive/handoffs/2026-10/2026-10-29-SHARED-PLAYBACK-SESSION-LIFETIME.md)：用户报告Container Manager修复，暂停NAS/真机，优先离线整合。新增同一个PlaybackSessionLifetime接移动Greenfield模型及TV共用宿主，统一初始/替换交付、退出失效与串行释放；移除两套无引用TV旧会话。移动原换源执行移出DEBUG，fallback结束使用实际安装计划。426输入/双签名Debug及无签名Release编译过，18共用/54TV/15移动定向分别过；首移动测试UUID断言失败原样保留后修正夹具复验。双包已冻结签名、未安装，仍保留前批设备包。0设备操作/0NAS探针或登录/0蜂窝/0性能窗口，不增114格P；原生renderer控制及部分换源适配仍需收敛，未宣称全部同源或大文件优化完成，继续6.1。

2026-10-29 [电视未连接页面与无线更新](../archive/handoffs/2026-10/2026-10-29-TV-DISCONNECTED-PAGES-AND-WIRELESS-UPDATE.md)：TV“我的／连接管理／设备”统一主题卡片和资源／维护分组，未登录DSM仍可进网络媒体库，复用既有展示与播放器。仅TVNASViews变化，424冻结一致、签名Debug及无签名Release编译过；06:53最新TV保留数据安装、15偏好同，四个实际页面及普通首页已核。18按新授权06:45无线覆盖最新移动包、27偏好同，仅安装不启动，实际DSM域名会话未复验。TV遥控现已恢复；内网DSM首需两步验证，用户验证码提交后通用连接失败，未登录、根因未明，无认证探针200仍不代表认证成功。工具/自有Runner收尾、普通首页已核。0播放/0蜂窝/0NAS媒体写、不增114格P；旧播放失败及完整renderer收敛继续开放，仍由6.1执行。

2026-10-29 [统一接入批](../archive/handoffs/2026-10/2026-10-28-UNIFIED-PLAYBACK-INTEGRATION.md)：TV三入口共用宿主并直接引用移动规划/协调/续播/KS原值配置；移动正式视频入口已去DEBUG分叉。双端签名Debug及无签名Release编译通过，31项NetworkMedia、52项TV、9项移动定向测试通过；初始夹具/驱动失败保留。424输入最新包已保留数据装13/Pad、普通首页与原偏好同。13约128.8GB WebDAV有真实画面、暂停/继续/返回，但约1MB/s及转圈仍在，不作性能通过。TV仍首版423包，遥控系统中断/未重登DSM，已一次请求重启；18离家零操作。Pad第二窗亦有实际画面，随后DTX断开，独立停流/普通首页已核，控制/退出未验；完整跨平台renderer生命周期及各机各入口/Release实测仍待，继续6.1接入验证，之后才Astra核心优化。

2026-10-28[来源接线与证据复核](../archive/handoffs/2026-10/2026-10-28-PLAYBACK-SOURCE-CONTEXT-PRECHECK.md)：6.1修正存储与媒体→JF只传当前地址的问题，改交同一服务完整候选；普通Debug/13定向测试过，13保留数据更新/普通启动，JF入口有界等待未就绪，0播放/0切网，切网原失败待验。旧两窗目标字幕实际在约12秒提交；菜单失败/提前恢复不等功能失效，原失败保留。两条测试残留字幕书签已定向恢复、覆盖及普通启动后再核；419输入本批单行来源接线变化，核心未改、无新114格P，继续6.1。


2026-10-28[有限优选结论](../archive/handoffs/2026-10/2026-10-28-PLAYBACK-ROUTE-SELECTION.md)：6.1 Sol基于13当前普通Debug的S19约128.8GB Wi-Fi/4G及38.6GB H264/M2TS有限证据，选定设备文件/Jellyfin现有Greenfield共用核心，KS原流优先＋必要AV/HLS兼容，供各来源/三端统一；不宣称入口全面最快。18个窗口含失败/截止，音轨物理响应、字幕异步切换、同点续播及三端/Release仍有缺项。第二次NAS重启等待997秒后单次HEAD有响应，13再次同包覆盖/普通启动，JF代表格式入口未就绪不作播放失败；21:00自有媒体停止、原Wi-Fi实连/图标、工具设置恢复/会话清理已核。419源码零漂移、统一尚未实现、114格不增P；用户随后明确当前保持6.1，先收窄证据/改动/验收，仅关键核心优化任务就绪时再提示切Astra6（详见同批交接末节）。


2026-10-28[真机优选首窗](../archive/handoffs/2026-10/2026-10-28-PLAYBACK-ROUTE-SELECTION.md)：用户限定大体积/代表格式、有限优选由6.1 Sol执行；13最新普通包fresh覆盖/偏好同，S19已实测KS原流→自动12Mbps AV/HLS，不能按纯原流排名。首seek工具404、0有效seek/主动停止均保留。18:50用户报NAS死机，已停自有App/恢复设置/删自有会话，未切蜂窝；等约十分钟重启后先核服务，不密集重连。未改播放实现、无优胜/新114格P。

2026-10-28[播放链路统一准备](../archive/handoffs/2026-10/2026-10-28-PLAYBACK-UNIFICATION-PREPARATION.md)：核六条实际路线及历史对照限制，419源码零漂移；现有26项准备/取消/WebDAV边界测试独立重建通过，首次skip-build缺二进制失败保留。未改播放实现、未新装包或开始真机/蜂窝窗口，无性能优胜或新114格P。准备材料完成；下一继续由6.1 Sol执行真机配对与结果优选，选定基础后的核心优化才提示切Astra6。

> 2026-10-28 本轮优先级：先依播放标准比较已有设备文件/Jellyfin/WebDAV实现，择优统一完整播放链并作为后续入口基础，再集中优化ISO、首帧/seek及超大文件蜂窝缓冲。既有Greenfield KS主线约定继续作为核对起点，不再逐入口另建链。419源码未改，13最新普通包有限Wi-Fi/4G优选及收尾已完成，18离家不操作。弱蜂窝须单列，结束立即停流量并恢复原Wi-Fi。

> 2026-10-28 唯一链路约束：优选后的实现作为Jellyfin、设备文件、WebDAV及后续FTP/SMB的唯一播放基础，三端尽量共用核心与组件。来源只保留认证、文件定位及服务端协商差异；不按入口分别维护会话、引擎选择/切换、seek、换轨、停止释放和诊断。优选仍由6.1 Sol完成，之后核心优化才切Astra6。

> 模型使用偏好（2026-10-28，用户再次明确）：GPT-6.1 Sol负责包括真机播放对照、结果分析及播放链路优选在内的全部工作；只有优选完成后的最核心播放链路修改和优化使用GPT-6 Astra，届时才提示用户实际切换。两者均标准速度、高推理；不把偏好记录冒充应用设置已生效。

2026-10-28[独立连接与原子编辑](../archive/handoffs/2026-10/2026-10-28-SAVED-CONNECTIONS-AND-ATOMIC-EDITING.md)：连接独立保存/旧库关联迁移、添加与编辑共用HTTP/HTTPS等表单、关联目录分区和全部关联库事务已接；旧库/原凭据保留。全215测试过/419输入双普通Debug，13/Pad/TV保留数据安装，三端编辑预填/取消与目录草稿取消过；13新包真实1文件A→B保存、墙更新及清临时库后完整迁移基线同。首诊断BrokenPipe/旧分隔符清理失败保留，独立清理及复验通过；连接改名原生输入超时未提交/原索引同，地址账号和多库提交仍待。原库149/3408/3408完整资料除新增connectionID外同，TV配置迁移变化单列/其他偏好同。用户已带走18，本轮零发现/安装/控制。0播放/NAS源写、30项14/5/11与114格不变。
2026-10-28[竞品连接参考与目录浏览](../archive/handoffs/2026-10/2026-10-28-STORAGE-REFERENCE-AND-FOLDER-BROWSER.md)：实际观察13 Infuse新增WebDAV表单/高级项、已有FTP目录及收藏重命名草稿取消；爆米花仅更新提示/TV仅清单，不夸大参考。三端共用添加来源选择、已有WebDAV登录复用、连接管理媒体文件夹入口及浏览选择路径草稿；独立连接/地址账号编辑仍未做。35定向0失败、418输入双普通Debug，13/Pad/TV保留数据更新及新流程草稿→取消/末首页实图过。TV前三驱动失败保留，fresh索引纠正旧movie预期后过；当前3408配置覆盖前已存在，不恢复旧149。13/Pad索引同旧批，TV同fresh3408基线，三机偏好同。18本批两次无线发现失败未安装，最后确认上一详情包。0播放/0目录提交/0NAS写，30项14/5/11及114格不变；FTP/SMB/全会话/Pad退出继续开放。

2026-10-28[详情信息区共用](../archive/handoffs/2026-10/2026-10-28-DETAIL-INFORMATION-LAYOUT.md)：MediaDetailInformation实际接移动/TV Jellyfin与网络库，统一演职→制作→推荐→来源/文件的顺序、制作文本和分区间距；TV演职标题共用Section，原遥控焦点保留。36资料回归过/418输入双普通Debug，四机保留数据更新，18仅无线安装。13/Pad/TV两入口同片实图已核，TV演员焦点往返成立；父级标记覆盖子级的中间失败已修正并保留，Pad另补视口实图，不以AX可见冒充屏幕可见。三机完整索引/原偏好同，0播放/0源文件写/无新114格P。用户再次要求完整参考Infuse/爆米花的连接与文件夹添加修改流程，下一优先落实该项，不能把此前有限首页观察算完成。

2026-10-28[共用准备执行与取消清理](../archive/handoffs/2026-10/2026-10-28-SHARED-PREPARATION-COORDINATOR.md)：PlaybackPreparationCoordinator实际接WebDAV双端/TV Jellyfin，统一初始执行、重复准入、当前性检查、迟到结果释放和当前错误；取消后的释放在独立未取消Task中执行且等待完成。65定向0失败、418输入双普通Debug，四机保留数据更新，18仅无线安装。13 WebDAV/TV两来源有限实播与正常返回已核，TV焦点Select暂停继续成立；Pad仅最新首页，旧416在播控制栏观察失败/主动停止保留，普通退出仍待。三机完整索引与原偏好同，无NAS写/114格新P；完整生命周期/FTP/SMB仍开放。

2026-10-28[共用播放准备](../archive/handoffs/2026-10/2026-10-28-SHARED-PLAYBACK-PREPARATION.md)：新增PlaybackPreparationGate并实际接WebDAV双端/TV Jellyfin，统一初始重复请求/取消迟到交付准入，源取消/释放仍由宿主负责。44＋14无重叠共58测试过，416输入双普通Debug/四机保留数据安装，18仅无线不启动；13 WebDAV与TV两来源同片名就绪后有限播放/正常退出已核。Pad3/10实帧成立但正常退出仍待，AX/驱动失败及主动停止均保留，最终首页/工具清理已核。三机149/3408/149索引完整JSON及原偏好同，无NAS写/114格新P；完整会话及FTP/SMB仍开放。

2026-10-28[真实目录切换](../archive/handoffs/2026-10/2026-10-28-NATIVE-FOLDER-SIBLING-VALIDATION.md)：414普通包13临时库实际从《哈尔的移动城堡》目录改到《碟中谍3》，新UUID/同名/1文件及海报更新实看，移除临时库后原149索引完整JSON同/26偏好同。TV两失败保留，实际单目录临时库成功但更多超时，已清理/原149索引同，真实保存仍待；v2目录仅编码字节差/JSON同，其余偏好同。0视频/0NAS写/114格不增P；后续共享准备候选源码正在构建，不拿414图作新版回归。

2026-10-28[端点凭据与人物图片](../archive/handoffs/2026-10/2026-10-28-ENDPOINT-SCOPED-CREDITS.md)：修复多地址已有登录凭据不同而误拒补图，精确编号/每端点自身凭据。13/Pad/TV同片真实人物照均已实看，缺图仍占位；Pad/TV保留原生等待后编辑预填→取消回墙通过，旧误导航/超时保留。Pad3,408/TV149索引完整JSON同、原偏好同。414输入/双普通Debug/39定向0失败，四机保留数据安装，18仅无线安装不控制。0播放/0 NAS写，不增114格P，UX-08/09仍进行中，完整播放会话/FTP/SMB继续开放。

2026-10-27[修改文件夹与共用操作](../archive/handoffs/2026-10/2026-10-27-LIBRARY-FOLDER-EDIT-AND-SHARED-ACTIONS.md)：414输入/双普通Debug/39定向0失败；WebDAV默认海报墙、移除独有列表、Jellyfin与网络库共用更多/刷新，新增完整路径先扫描后事务替换。13真实错误保149→原路径验证约160秒成功/绝对源文件集合相同；Pad/TV菜单与预填编辑实图成立，但取消未验、即时AX失败保留。四机最新包保留数据安装，18按用户使用中限制只安装不启动。TV头像样本9真实/1占位，13指定影片仍占位需定位，不能关闭头像项。无NAS写/新播放P，完整会话/FTP/SMB仍开放。

2026-10-27[人物图片中间批](../archive/handoffs/2026-10/2026-10-27-SHARED-CREDITS-AND-COMPACT-CONTROLS.md)：46定向/413输入双普通Debug，TV真实网络片10演员照实看，借已登录Jellyfin精确影片编号匹配，不跟NFO外链。TV/18覆盖且18普通启动图已核，13/Pad未装413包；下一文件夹修改/同端菜单统一，竞品只读观察中。用户18正在使用，只同步包/不主动操作；Pad/13 fresh USB已可读。

2026-10-27[返回图片保留与无线更新](../archive/handoffs/2026-10/2026-10-27-ARTWORK-RETURN-STABILITY-AND-IPHONE18-UPDATE.md)：共用网络图片解码LRU/同索引资料保留、27定向过，411输入双普通Debug，TV/13/18已覆盖；18普通启动实图已核，Pad不可连接。TV有限播放返回成立但无完整瞬时闪烁证据；13外部前台中断/0播放，头像尚未接。播放会话与NAS只读规则不变，114格不增P；用户新截图的工具栏收拢/头像继续。

2026-10-27[三端网络库精简与原盘资料补读](../archive/handoffs/2026-10/2026-10-27-COMPACT-LIBRARY-AND-CONSISTENT-CREDITS.md)：按用户新反馈，三端共用网络墙移除居中重复名、顶部统计和分类数量黄框，详情统一演职区/导演角色及制作文本，文件信息共用Disclosure默认折叠，移动Jellyfin同组件/去重复片名。修复BDMV详情遗漏影片目录NFO，复用扫描实际规则且读前后核版本/根范围/身份；19资料＋39分类图片只读定向回归过，双普通Debug/409输入。TV9c9012f…20:45:37、移动d5cfec4…13 USB20:45:55保留数据更新，TV普通片/原盘和13实图及文件信息展开已核；原盘缺本地封面仍未解决。Pad不可连接、18通话现场等待空闲回复，无最新包验收；播放会话迁移未实施，本轮0播放命令，不增114格P，30项14/5/11保持。

2026-10-27[共用媒体展示、离线资料与设备更新](../archive/handoffs/2026-10/2026-10-27-SHARED-MEDIA-PRESENTATION-AND-WIRELESS-UPDATE.md)：实际抽出共用海报卡/网格/标题工具栏、详情hero/资料/简介/操作/人物组件并接入原Jellyfin与网络入口；TV共用播放控制呈现/KS仅渲染，完整会话链尚未统一。NFO丰富资料15定向、图片11＋4分别过；双普通Debug/409输入，最终包身份及逐机安装/阻塞见归档。TV/13真实WebDAV电影详情实图与有限播放/正常退出成立；13同片Jellyfin对照发现子页主题丢失，最终20:12主题修正版已TV/13覆盖并实看；最终完整索引/15、26偏好同、409输入零漂移，普通首页实看/自有会话恢复删除/原Runner保留。Pad/18当前未装最终包。原索引及偏好保持，旧编译/入口/Pad菜单与自动隐藏失败保留，听音/精确源帧/全格式/Release未验。UX-08/09进行中，30项14/5/11、114格无新增整格P。

2026-10-27[音轨区分与iPad暂停跳转](../archive/handoffs/2026-10/2026-10-27-DISTINCT-AUDIO-TRACKS-AND-IPAD-PAUSED-SEEK.md)：TV与移动触控面板补音轨序号/源标题/当前选择，原ID及选择动作保持；TV/iPad真实WebDAV三轨切换恢复与普通退出实图成立。Pad另窗暂停18→33→18、保持暂停/实画变化、恢复播放及同PID退出有限成立，精确源帧/听音未验。399输入/双普通Debug；TV b2b3ea7…/27签名17:32:02覆盖，Pad最终cdd82a1…/30签名17:40:22覆盖，13未发现/18未动。原索引149/3408完整同、最近覆盖前偏好15/19同，会话恢复删除/TV自有Runner停/Pad原Runner保留；最终普通首页实看。30项14/5/11、114格不增P。

2026-10-27[TV音轨/字幕与源帧参照](../archive/handoffs/2026-10/2026-10-27-TV-WEBDAV-TRACK-MENUS-AND-FRAME-REFERENCE.md)：共享KS菜单补中文名称/当前值/稳定标识，字幕Off改关闭字幕。TV新普通Debug d7b97f0…/8cea50f…/399输入/27签名，16:52:12 fresh保留数据覆盖；真实保存WebDAV无搜索窗音轨5.1→立体声→恢复、字幕关→恢复、倍速菜单收起及两Menu同PID回详情有限成立，实图已看；听音/字幕完整性/精确seek未验。10MiB参照截止/165部分帧及低相关错配保留失败，未据此认定seek缺陷或通过。原149索引/15偏好同、会话设置恢复/Runner停；首收尾Home失败保留，后普通启动台实看。移动35f3bf8…仅构建/30签名未安装，Pad/13仍2deb、18离家未动。30项14/5/11、114格不增P。

2026-10-27[TV截图干扰与真实返回对照](../archive/handoffs/2026-10/2026-10-27-TV-WEBDAV-SCREENSHOT-INTERFERENCE.md)：同一普通Debug包/真实WebDAV文件/无搜索路径，XCUIScreen A正常一次Menu返回→DVT截图B三次不返回→XCUIScreen C含暂停继续后一次正常返回，均核同正PID/实际图。支持截图方式相关的调试干扰，具体系统消费Menu机制未证，不把所有旧失败洗成工具问题。正式播放路线未改，仅DEBUG准备页替换夹具；TV d8e9df5…/27库fresh覆盖，最终普通启动台实看、149索引/15偏好同、自有会话/Runner/夹具清理，Pad/13/18未动。114格不增P、30项14/5/11保持。 后续同包XCUIScreen seek窗已见00:10→00:34→00:24及对应不同画面，控制层打开/隐藏后两次Menu正常回详情。读时钟包含自然播放和动作/取图开销，未匹配源帧，不当精确±15秒或性能验收。

2026-10-27[TV嵌套与本地返回对照](../archive/handoffs/2026-10/2026-10-27-TV-NESTED-AND-LOCAL-EXIT-CONTROLS.md)：仅扩展显式DEBUG隔离场景，14种条件/16窗一次Menu同正PID返回，含嵌套/全屏/合成隐藏/本机H264及视图建层；不能复现真实WebDAV，正式退出未修。首驱动异步误判/多发键两失败保留，已改等待dismiss与正AUT PID门槛。最终TV普通Debug df96adf…/27库15:23:50 fresh保留数据覆盖，15:32普通启动台/原149索引/15偏好同，自有会话/Runner/本机夹具已清；Pad/13/18未动。114格不增P、30项14/5/11保持。

2026-10-27[TV WebDAV返回事件观察](../archive/handoffs/2026-10/2026-10-27-TV-WEBDAV-EXIT-EVENT-OBSERVATION.md)：实际事件日志中3次Menu未进入内外返回处理器；原生keyWindow/焦点存在，PlayPause后焦点到TVSlide。移动handler至最终方向处理后的候选无改善，临时观察及候选全部撤回，399源码与开工前同。最终普通Debug TVf14dbc7… fresh覆盖/普通首页，原149索引/15偏好同、自有Runner/会话/缓存清理；手机/Pad/18未动。TV退出未修，不增114格P；用户无TMDB产品建议为先稳定只读库/播放器，离线NFO/图兼容、在线补全商用许可单列。

2026-10-27[WebDAV承载与控制](../archive/handoffs/2026-10/2026-10-27-WEBDAV-PLAYBACK-HOST-AND-CONTROLS.md)：DVT两栈定位海报墙主线程重复分类，改actor按完整库快照后台投影/复用，移动接统一UIKit全屏承载及来源owner生命期。131模块测试/399输入/双普通Debug，移动2deb713…、TV984d999…。Pad真实NAS不同原生帧、显现控制/同PID普通返回，13缓冲后出图/同PID普通返回有限成立。TV3/10/30出帧但Menu/完成焦点失败，FocusState候选无改善已撤回；最终TV包按内层状态流程3次Menu仍未退出、原生主动停。18离家hands off；114格无新P、30项14/5/11。

2026-10-27[WebDAV直接播放首切片](../archive/handoffs/2026-10/2026-10-27-WEBDAV-DIRECT-PLAYBACK.md)：索引精确单文件/版本/选根绑定，最多1MiB有限GET、Basic/Digest无跳转、本机随机URL桥与三端详情播放入口已接；多文件明确选成员，ISO/File Station索引/FTP/SMB未接新入口。399输入/129测试/双普通Debug，移动4d82d6…、TV00ec0f…，Pad/13/TV12:19–12:21 fresh覆盖/正常首页，19/26/15非诊断偏好同。Pad自有MP4首3/10/30画面、第二窗普通退出成立；真实NAS S01 MKV独立DVT3.71/10.66/30.69秒不同画面已看，但WDA source超时、普通退出未验，由原生finally主动停App。保留首控制/表单/旧环境回调/测试超时失败；不称崩溃或完整播放通过。临时库/服务/自有会话清理，原索引Pad3,408、13/TV149同，原偏好与WDA设置恢复。13/TV未做新源实播、18hands off；114格无新P，30项14/5/11，下一先真实NAS关闭/控制响应，再跨端seek/轨道等，FTP/SMB继续。

2026-10-27[TV真实季集与Pad空系列](../archive/handoffs/2026-10/2026-10-27-TV-SERIES-AND-EMPTY-CATALOG-NATIVE.md)：沿393输入/113已过测试的普通Debug原包，本批App源码零变化；TV10:43、Pad10:56逐机fresh签名/源码/身份后保留数据覆盖，15/19安装偏好同、空参数环境正常启动。TV复用真实WebDAV保存18文件/两季→剧海报→季→单集及本机标题编辑/恢复成立，原149库最终完整同。Pad单集只读夹具改电影后原季/剧为空、恢复又回三层，原3,408库完整同；无视频GET/写请求，临时库/夹具/自有会话与TV Runner已收尾。TV首次编辑click超时/系统待机前台保留，App进程仍在、既有今日报告0份，原因未定；Pad首清理导航失败后现场稳定再移除，失败保留。TV仅catalog字节差而JSON同/密度5保持，Pad最终19偏好同；13本批未调，18hands off。无独立库播放/FTP/SMB交付，30项14/5/11、114格无新P。

2026-10-27[海报同端布局与季集](../archive/handoffs/2026-10/2026-10-27-POSTER-LAYOUT-PARITY-AND-SEASONS.md)：Jellyfin集/搜索与网络库共用实际窗口布局，手机3列、Pad竖4横5/上限960、TV沿既有密度5（支持3/4/5），标题/画布/间距对齐，TV按需搜索不自动弹键盘。113测试/393输入/双普通Debug，移动fa4c98…、TV831f47…，三机fresh覆盖/普通启动及配对截图；13真实18文件两季→单集详情已过，临时库已移除。TV季集保存/上层导航控制未验，保留失败不盲调。最终原索引Pad3,408、13/TV各149完整同；TV仅catalog Data字节差但JSON同，密度/其他偏好同。18离家hands off，无独立库播放/FTP/SMB交付或114格新P，30项14/5/11保持。

2026-10-27[分类与剧集层级](../archive/handoffs/2026-10/2026-10-27-MEDIA-CATEGORIES-AND-SERIES-HIERARCHY.md)：电影/电视剧/动漫/待分类、剧名→季→集、选根内tvshow.nfo/总海报与单集-thumb分离、本机类型/季集纠正展示已接；TV同页选目录显式焦点修复。最终111模块测试/391输入/双普通Debug，移动fa423b…、TVa62980…，Pad/13/TV fresh覆盖及空启动/19、26、14偏好同。Pad真实3,408文件/178作品/59剧目录/56总海报路径/2,308图片路径，三层和样本图片实看；13/TV实际认证/指定子目录149文件完成，最终保存库分别8/6张可见海报。2,308仅索引，不是全部图已看。TV/13剧集层级、本机纠错原生专项及全主题仍待；无NAS写/独立库播放/FTP或SMB交付，18离家hands off；30项14/5/11、114格不增P。

2026-10-27[海报升级与逻辑影片](../archive/handoffs/2026-10/2026-10-27-POSTER-UPGRADE-AND-LOGICAL-MOVIES.md)：Pad自有夹具复现旧库自动补图0/手动2，修根页push取消；新增原盘/保守CD分段及附加视频展示投影、选根内电影目录已有NFO/图片继承，物理文件保留。100测试/388输入/双普通Debug过，移动280b18…、TVb53fe5…；Pad/13/TV fresh覆盖及普通启动、19/26/14偏好同，18离家仍4e包hands off。留存149文件离线投影112主卡＋1附加、2原盘含22/16流，真实NAS封面未验收。Pad新包夹具实看4图/5主卡＋1附加、8文件列表全保留；旧schema自动升2/6物理图片引用，不再手动整理，源同/0媒体写/库移除/停服。三机无已保存WebDAV，真实NAS需连接信息，13/TV针对性回归继续；30项14/5/11与114格保持。

2026-10-27[离线海报与控制审计](../archive/handoffs/2026-10/2026-10-27-OFFLINE-ARTWORK-AND-CONTROL-AUDIT.md)：用户确认无TMDB授权、先离线，已装tinyMediaManager；18本机149视频/90 NFO/59文件名已只读核。新增本地封面选择/有界GET/缓存与三端网格首片，93测试/双普通Debug过，386输入移动4e1661…/TV649b58…；Pad/13/TV已盖，18首超时后最高优先级07:00无线Complete/lookup/27偏好同、NAS首页实看。用户随后报告海报全部占位及分段/附加/光盘内部视频误作多片，均待修、未验收海报功能。13真watchdog属旧a34包、与覆盖重叠，不能全当调试退出或归新页；WDA会话也可能影响App生命周期。已获其余设备独占调试授权，18带去上班后hands off，只调Pad/13/TV。30项14/5/11、114格无新P。

2026-10-27接续：[iPad退出方向与FTP字面路径](../archive/handoffs/2026-10/2026-10-27-IPAD-EXIT-ORIENTATION-FTP-PATH.md)已落盘。修正Pad退出统一强制竖屏，97da…普通包S01前后LANDSCAPE/1180×820与3/10秒不同实帧、普通退出成立；最终包方向源码同，仅追加FTPPath字面UTF-8/字节身份/边界/恢复校验，未接FTP传输/凭据/库/UI。6新增/完整81测试过，中间编译/测试边界错误及一次全套超时保留。381输入、移动a34a6a…/TV935d2e…双普通Debug签名，Pad/13/TV fresh覆盖和正常首页、19/26/14偏好同；18仅Wi-Fi亦最终Complete/lookup及27偏好同，当前锁屏，已一次请求解锁、最新包启动待验。13旧WebDAV布局仅离线复核无新盲调，FTP端点/凭据/目录适配、SMB严格范围、独立库播放及在线海报仍开放；30项14/5/11、114格不变。

2026-10-27认证分类修复：WebDAV的Basic/Digest无凭据/重试被拒时，取消挑战前保留HTTP401，修正Foundation返回URL取消（实见-999）造成的误导。真实目录/NFO两新增测试先4断言失败，修复后75项0失败；双普通Debug并逐机覆盖，18实际无线安装/lookup/正常首页与27偏好保持成立。仅只读目录/NFO错误语义改变，凭据origin/证书/跳转和AV/KS播放链不变，S01有限播放证据仍标前包、不新增114格P。详[iPad接回批](../archive/handoffs/2026-10/2026-10-27-IPAD-RECONNECTED-WIRELESS-IPHONE18.md)。

2026-10-27 [iPad接回批](../archive/handoffs/2026-10/2026-10-27-IPAD-RECONNECTED-WIRELESS-IPHONE18.md)：当前3f9d61…普通包已fresh覆盖Pad15,7/26.6，19安装偏好同；新WebDAV合成来源选根/NFO/纠错/恢复/移除有限成立，0视频/写，首工具超时保留。S01/Jellyfin directPlay/localRangeProxy/KSPlayer续播3/10/30画面推进、第二窗普通退出已核；首窗控制效果未确认被70秒守卫停止，非产品崩溃/普通退出，仍不新增114格P或关闭全音字幕/帧时间。18当前无线身份及容器探测过，后续新包走无线，本批无新构建/重复安装。

2026-10-26续[跨端卡片、Docker与WebDAV批](../archive/handoffs/2026-10/2026-10-26-CROSS-PLATFORM-CARD-RULES-WEBDAV.md)：用户最后明确TV Docker双列等大卡、奇数末张靠左、独立底色细边界/暖色焦点、分组折叠；三端共用54条服务图标和分类规则，TV默认全部Docker/套件仅设备入口。固定资源6/维护3/设置6等分，Plus并入三端设置，手机原生指标和Plus含顶部介绍卡改宿主表面，Jellyfin按内容宽度完整两张书架。379输入/普通Debug双平台构建、73测试0失败；13/18/TV最终包逐机fresh覆盖，18USB安装及正常首页成立；Pad用户已断开，最终包未安装。13暗色/TV双列、折叠与方向有限回归通过，不能继承早包全通过。WebDAV分HTTP/HTTPS/地址/端口/路径与错误分类已接，iOS完整域名HTTP被ATS阻止的配置缺陷已修；Mac无账号密码PROPFIND401不代表手机认证成功。13新表单只读目录207后仍未跳转、用户域名无凭据UI错误未成功采集，完整新增/NFO/纠错仍开放，禁止继续盲调布局。无视频/蜂窝或远端写；在线provider/海报/独立库播放、FTP生产与SMB严格选根保持未交付，30项14/5/11及114格保持。

2026-10-26续[FTP NFO/MLST与索引事务](../archive/handoffs/2026-10/2026-10-26-FTP-NFO-MLST-AND-INDEX-TRANSACTION.md)：同会话目录/前MLST/指定≤64KiB NFO/后MLST核路径、大小/修改/Unique，完整长度/EOF/226及后版本成立才发布；复制未改Store经私有桥证明异常保旧库四项，稳定无效XML沿原策略回退文件名。49 NFO窗＋43列表回归/14 ASan、双平台原型编译过，140服务窗收尾；非原子快照/范围，也非生产FTP配置/来源/递归/App。375应用输入/包0漂移，无新安装，18:13现场18不可连/USB未见。下一生产协议/路径/凭据模型与目录扫描，session reuse/SMB范围FAIL等兼容缺口单列，30项14/5/11和114格不变。

2026-10-26续[显式FTPS升级](../archive/handoffs/2026-10/2026-10-26-FTPS-EXPLICIT-STARTTLS-FRAMER.md)：稳定Network framer先有界220/AUTH TLS/234、再动态TLS与信任门槛，显式控制/数据TLS和实际peer/MLSD已走通。43最终场景含8 ASan、共用server SSLContext补3窗/双平台动态编译过，49服务窗收尾；session reuse仍未建立、强制要求522拒绝，不能算真实NAS互通。尚无MLST/NFO/目录源/索引/App；375应用输入/包0漂移，无新安装，17:42现场18不可连/USB未见。下一复用兼容及版本/事务，SMB原子范围FAIL与严格协商缺口保持，30项14/5/11及114格不变。

2026-10-26续[FTP MLSD条目](../archive/handoffs/2026-10/2026-10-26-FTP-MLSD-BOUNDED-ENTRY-PARSER.md)：EOF/226后有界解析file/dir及可选版本，原样中文/空格/百分号，重复/未知链接/晚坏行整批拒绝；补非ASCII facts先折叠误接受反例。50契约＋9网络窗含8 ASan操作、双平台动态原型编译成立，18服务收尾；仍无显式数据升级/session reuse、MLST/NFO/目录源/索引/App。375应用输入/包0漂移，无新安装，17:31现场18不可连/USB未见；SMB严格范围FAIL与协商状态缺口保持，30项14/5/11及114格不变。

2026-10-26续[FTP/隐式FTPS被动数据](../archive/handoffs/2026-10/2026-10-26-FTPS-PASSIVE-PEER-AND-DATA-TLS.md)：Network实际控制peer固定数据IP/EPSV优先及受限PASV，数据TLS按原host独立校验并要求同控制叶，EOF/226/32KiB边界/取消截止成立。42最终场景含6 ASan、双平台动态原型编译过，134服务窗收尾；capture无peer与waiting拖截止失败留档，旧Control源码恢复一致。只新后端隐式/明确plain，显式数据升级/session reuse/条目/NFO/索引/生产App未接；375应用输入/包0漂移，无新安装，17:18现场18不可连/USB未见。下一条目语义和显式升级/版本事务，SMB严格范围仍FAIL，30项14/5/11与114格不变。

2026-10-26独立续[FTPS/FTP控制TLS](../archive/handoffs/2026-10/2026-10-26-FTPS-FTP-CONTROL-TLS-AND-CANCELLATION.md)：系统StreamTask显式/隐式真实TLSv1.3、严格证书/主机及TLS后凭据、有界多行/无降级/单次授权/取消与截止，28最终场景/选5 ASan（实际6窗）、双平台动态原型编译成立；44自有服务停，系统信任/用户NAS不改。尚无目录/数据TLS/库/播放/App适配，SMB严格选根失败继续保留。375应用输入/包0漂移，无新安装，16:34现场18不可连且USB未见；下一对端绑定/EPSV/数据TLS/MLSD与版本事务，30项14/5/11和114格不变。

2026-10-26续[SMB目录保留/并发范围](../archive/handoffs/2026-10/2026-10-26-SMB-PATH-PINS-AND-CONTAINMENT-FAILURE.md)：实际祖先替换导致旧版/候选一读取范围外NFO并提交；候选二保留祖先句柄/移除SHARE_DELETE及目录读后核对仅保住旧索引，本地强制替换仍4 READ越选根。13最终窗12范围成立/1失败，4 ASan及双平台候选编译，未接App；模拟共享规则不是真实NAS锁证据。27自有服务停，375输入/包0漂移，14:29现场18不可连/USB未见。SMB严格范围保持未验收，需要真实服务器/原子策略，不改NAS来绕过；独立推进FTPS/FTP传输，30项14/5/11和114格不变。

2026-10-26接续[SMB祖先句柄/选根反例](../archive/handoffs/2026-10/2026-10-26-SMB-ROOT-LIFETIME-BOUNDARY.md)：旧实现3窗替换越所选根仍提交，私有保留祖先/仅READ共享/逆序关闭候选18普通＋8 ASan断言通过；独立原生所有者替换仍读入并提交根外NFO，1 ASan功能断言失败完整保留，原子选根仍FAIL、未接App。30自有服务全停/0视频写请求，双平台原型编译过、375输入/冻结包0漂移；15:01现场18不可连/USB未见。发现夹具2.0.2未在2.1提案内仍被接受，下一严格协商/转换状态及真实SMB3，不能将局部共享锁模型当真实服务器作用域证明。30项14/5/11与114格保持。

2026-10-26自动续[SMB可变区/内存所有权](../archive/handoffs/2026-10/2026-10-26-SMB-VARIABLE-SPAN-AND-PAYLOAD-OWNERSHIP.md)：READ/CREATE短帧大声明旧deadline及目录越界ASan double-free已实证，私有补command内分配/READ请求容量/精确结构、CREATE偏移及目录free清所有者。24最终窗/8 ASan、双平台原型编译过；旧库保持、27自有服务停。仍非完整解析/SMB3/路径并发验收；未接App或安装，375输入/包0漂移，14:00现场18不可连/USB未见，30项14/5/11与114格保持。下一并发选根/真实SMB3/其余分配及分发生产接入。

2026-10-26自动接续SMB：[NFO版本/旧索引事务](../archive/handoffs/2026-10/2026-10-26-SMB-NFO-VERSION-AND-INDEX-TRANSACTION.md)已在仓库外比较目录/CREATE/同FileId CLOSE属性，版本未知或变化及关闭/取消/截止失败不发布暂存；未改Store副本通过私有桥验证旧库磁盘/内存/重载/可选持久目录保持，第二NFO失败不提交第一份。29最终场景27原断言通过＋2工具预期复核；34主/补充原4断言失败及早期夹具问题全保留。ASan实际6窗无失效访问报告、双平台原型编译过，非原子快照/并发选根/真实SMB3证明。46自有服务全停，未改App/安装，375输入/包0漂移；13:48现场18仍不可连且USB未见。下一并发路径/其余解析分配→真实SMB3/许可嵌入→生产接入，FTP系列/新增客户端未接，30项14/5/11与114格保持。

2026-10-26自动接续SMB：[认证前候选回退](../archive/handoffs/2026-10/2026-10-26-SMB-PREAUTH-ADDRESS-FALLBACK.md)已在原型接总预算/短候选预算、地址去重和C首次SESSION_SETUP阶段回报；只有认证前不可用才换候选，认证/权限/取消/总截止停止。20候选＋3 DNS集成、ASan6窗17任务/双平台隔离编译成立，源不变/peer关闭、自有服务停；非并行Happy Eyeballs或真实NAS兼容。未接App/新安装，375输入/包0漂移，18 CoreDevice不可连且USB未见；下一NFO读后版本/旧索引事务及其余完整边界、SMB3/真实服务和许可嵌入，30项14/5/11与114格保持。

2026-10-26 SMB继续：[原生DNS与数字连接隔离](../archive/handoffs/2026-10/2026-10-26-SMB-NATIVE-DNS-AND-NUMERIC-CONNECTION.md)已将名称查询从新C入口分离，保留UNC原名/数字传输与指定族解析；35主要窗口含两族真实只读、未答DNS取消/截止前0协商、8地址收录/9拒绝，ASan9窗20任务、双平台隔离编译成立。36查询引用/6 LocalOnly发布引用均释放，自有服务停、源不变；初编译/链接和UNC审计工具失败保留。未接App/新安装，375输入及冻结包0漂移，18主机清单仍不可连。下一多地址连接回退、NFO版本与真实SMB3等；本机daemon初始化内部/IDNA/接口权限与部分DNS快照边界未测，不当通用DNS完全验收。30项14/5/11、114格不变。

2026-10-26 SMB继续：[认证错误/接收边界隔离](../archive/handoffs/2026-10/2026-10-26-SMB-AUTH-ERROR-AND-RECEIVE-BOUNDS.md)定位旧4秒为畸形夹具ERROR长度及Swift终态被后续EBADF覆盖；规范认证拒绝现3.6ms、畸形立即拒绝，静默保留deadline。补256KiB帧/复合包/ERROR长度与原NTSTATUS分类，继承缺签拒绝；18服务＋5前缀、ASan17窗28连接（并发6取消6完成/晚取消对照）通过限定范围，源不变/无失效访问报告。双平台原型编译过，全部自有夹具已停，375应用输入和11:09冻结包不变，无新App构建/安装/真机回归；18主机清单仍不可连。下一先隔离同步DNS，再核其余内存/IPv6/多地址、原子选根/NFO版本、SMB3及真实服务/分发许可；不当SMB已接App，30项14/5/11与114格不变。

2026-10-26自动接续SMB：[raw分页/NFO隔离](../archive/handoffs/2026-10/2026-10-26-SMB-RAW-DIRECTORY-NFO-ISOLATION.md)123项/2数据页/50001字节NFO，最终目录/READ取消约20.387/5.724ms、300ms截止实际310.208ms且peer关闭；源树内容/名称/mtime/结构保持、0视频/写请求。原固定C设置sign要求仍接受缺签响应，私有socket.c局部补拒绝后正常/缺签/错签对照与双平台arm64动态编译通过，未签名/嵌入/接App。认证错误两窗仍4秒deadline，已停同条件重试；DNS/并发路径变化/回调竞态/整包内存上限/SMB3加密及实际服务器待核。应用375输入和11:09已装包未变，本子批0设备/NAS操作，30项14/5/11与114格不变。

2026-10-26媒体服务批完成：[共享识别与已有登录入口](../archive/handoffs/2026-10/2026-10-26-MEDIA-SERVICE-DISCOVERY-AND-ENTRY.md)已接产品身份/可达/已有授权/原生能力、无凭据有界探测与同主题服务区；Jellyfin严格核产品，URL/已批准证书保持。TV独立已存来源缺口已修，67包测试/双普通Debug，最终11:09包已11:10–11:11逐机保留数据装13/Pad/客厅TV；三端真实库免重复密码、NAS选目录及普通首页通过。375输入/二进制0漂移，最初偏好保持、空索引、自有会话/TVRunner/设置清理已核；TV点击超时只移焦点的失败保留，原生Select实证后才计进入。18不可达未装。新增服务仅身份/状态，原生授权/浏览/播放及SMB/FTP系列仍缺；下一扩仓库外SMB目录/认证/取消，再按隔离服务接入。30项14进行中/5待验收/11待开始、114格不变，本批未改AV/KS链。

2026-10-26统一来源原生批：[首切片](../archive/handoffs/2026-10/2026-10-26-NAS-SESSION-SOURCE-HUB-NATIVE.md)已接共享File Station会话只读源、账号/端点绑定、NAS选根/已有WebDAV连接复用及主工程主题。51逻辑/真实loopback测试、双普通Debug通过；最终08:36三机保留数据安装/普通首页、NAS会话列共享目录与Basic认证一次后建第二库通过，13最终真实叶目录1视频/1 NFO。TV按钮重叠已修并新包回归；Pad系统保存密码阻塞/旧导出断言/误滑与TV采集到期后请求拒绝保留。371输入/二进制0漂移，三机自有库清空、偏好一致、自有服务/采集收尾。FTP/SMB/新增媒体服务尚未交付，下一共享发现/身份/授权/能力模型；30项（14进行中/5待验收/11待开始）/114格保持，18不可达未装本批。

2026-10-26统一来源补充：已核当前NAS发现/套件归类/Jellyfin令牌恢复/独立WebDAV表单的实际边界，形成[统一来源方案](../architecture/UNIFIED_SOURCE_DISCOVERY_AND_ACCESS.md)和无联网交互预览。新增FTP/FTPS兼容（SFTP独立）、NAS会话选根/已存连接复用、同主题来源界面及Emby/Plex/音乐服务逐项适配；用户NAS没装这些新增服务，不要求安装。此轮无App源码/构建/真机或NAS操作，原07:15包身份及42项逻辑属于上批；UX-08扩范围，新增UX-09待开始，共30项（13进行中/5待验收/12待开始）、114格不变。下一实现优先NAS上下文/File Station与主题接线，不把原型算已交付。

2026-10-26纠错批：[本机资料纠错及SMB预检](../archive/handoffs/2026-10/2026-10-26-LOCAL-CORRECTIONS-AND-SMB-PREFLIGHT.md)已接三端独立覆盖、恢复、版本变化待复核/旧表单保护，TV v2持久目录分预算保留覆盖。42逻辑、双普通Debug构建；最终07:16三机保留数据更新，4视频/2 NFO、整行编辑/保存/恢复/移除通过，胶囊裁切/Pad空白点击候选失败已留档。初版另有取消草稿/重启及Pad版本复核证据；当前18不可连接未更新。SMB仓库外固定依赖双平台动态构建成立，SDK取消反例仍等约2.75秒；接续raw协商取消/截止原型已约5ms/521ms并实际关连接、双平台编译过，目录/NFO/DNS/认证/竞态未验。未加Nastart依赖/改NAS，在线授权仍缺。TV扫描取消、完整刮削/海报/播放/增量/同步继续开放，29项与114格保持。

2026-10-26资料批收尾：后续[接入决策](../architecture/READ_ONLY_NETWORK_MEDIA_LIBRARY.md)已核TMDB项目授权/来源标注、AMSMB2动态产品及SDK对象编码password风险；未加入依赖、采用服务或复制密钥。下一切片先共享本地纠错独立覆盖，在线真实请求待本项目授权；SMB先隔离核实际C依赖/许可、只读/越根/取消及动态签名。此后仅文档修改，03:53应用包与三机安装身份不变；不是SMB/在线刮削完成。29需求和114格保持。

2026-10-26后续：[已有NFO识别与电视存储修复](../archive/handoffs/2026-10/2026-10-26-LOCAL-NFO-METADATA-AND-TV-STORAGE.md)已接共享片名/年份/季集/NFO只读GET及来源展示。32测试/双工程普通Debug通过；电视真实Cocoa513写失败已改Caches＋小型持久连接目录，三机最终包已逐机覆盖，均建库4视频/2 NFO及本机移除；13/Pad取消旧库逐字节不变，13 NFO403与恢复/重启成立。TV取消两轮脚本失败保留/停止重复，不能判P。Pad旧安装协调器已解除、原因未知；18离线未装本批。原偏好保持、三机NAS首页/自有采集收尾已核。SMB/在线provider/海报/独立库播放/增量/同步未交付，29开放与114格保持。

2026-10-26：[共享只读WebDAV代码与设备验证](../archive/handoffs/2026-10/2026-10-26-READONLY-WEBDAV-LIBRARY.md)已接双工程共用目录/扫描/本地原子索引及Keychain、三端入口；15测试与两端普通Debug构建过。13最新保留数据安装后本机夹具3视频/重启/403旧索引不变/恢复/移除通过，源文件结构0变化；TV新包入口/表单有限验，完整入库待验。Pad安装协调器IXErrorDomain48且当前启动受阻，偏好备份/保持，已一次请求重连；18离线未装本批。首版共享View启动崩溃经AnyView工厂规避，失败保留。全扫描非增量，SMB/NFO/刮削/播放未接；29开放（13进行中/5待验收/11待开始）、114格不变。自有TVRunner/临时服务已停、设置恢复、13/TV普通前台首页已核。

2026-10-25网络媒体库批：[竞品实看与四设备更新](../archive/handoffs/2026-10/2026-10-25-READONLY-NETWORK-LIBRARY-AND-DEVICE-REFRESH.md)完成，18最新普通包22:13安装/首页，用户随后改接13/Pad/TV，13/Pad逐机保留数据更新及普通首页、非诊断偏好0变化已核；TV普通首页恢复/自有Runner停及设置GET恢复。网易手机WebDAV/SMB表单和既有WebDAV真实目录已看，未新增源/导入/改NAS。只读网络库已成[设计](../architecture/READ_ONLY_NETWORK_MEDIA_LIBRARY.md)，客户端/扫描/刮削未接，新增一项后共29项开放，原114格保持；18实际DSM仍IPv4、域名旧项继续暂停。

2026-10-25接续：[TV原始轨道/候选接手](../archive/handoffs/2026-10/2026-10-25-TV-SOURCE-TRACK-CATALOG-AND-HANDOFF.md)已落地，47逻辑＋11UI通过；S01暂停/播放中音轨、字幕Off/On与倍速/位置保持，S03 ASS同cue真实显示。S03内部19.508秒慢等待、PGS/听音/文件控制仍开放，保留全部脚本失败与纠正收尾，28/114不关闭。用户随后新增只读WebDAV/SMB文件夹媒体库及刮削约束；iPhone18最新普通包22:13保留数据安装/正常首页/非诊断偏好不变，13/Pad已重连，现场核包接续中。

2026-10-25 21:12：TV详情向下首项与闪跳修复，进入区域前评估defaultFocus；小型详情横排保持挂载。40逻辑＋7UI、真机44步原生焦点提交和普通影片47步链通过；不扩大为全局/帧时间/播放验收。21:03普通包保留数据安装，源510/27签名、最终零漂移；自有Runner停/设置恢复、普通首页返回、0媒体/蜂窝。移动本批0操作，28开放／114格保持。

[最新焦点批](../archive/handoffs/2026-10/2026-10-25-TV-DETAIL-ENTRY-FOCUS-COMMITS.md)修正旧最终落点验收遗漏，TVDetailView/TVMediaShelf设置userInitiated默认入口、取消相似片向下记忆；DEBUG采原生焦点提交。媒体协商/解码/传输未改。[所有分支交接](../archive/handoffs/2026-10/2026-10-25-SESSION-WRAP-UP-AND-NEXT-STEPS.md)明确高清补全、评分、原轨切换/文件控制、蜂窝、iCloud等实际未完成项。

2026-10-25 20:32：TV按完整顺序改显式焦点及横排记忆，最终40逻辑＋7无媒体UI、真机44逐键闭环通过；旧跨区可达不足及两候选/错API顺序夹具失败保留。iPad横竖hero/图内圆点/完整参数已优化，首版横屏标题裁切经实图发现并修；最终普通移动包已13/Pad逐机保留数据安装与实图/返回核对，源510/570零漂移。TV自有Runner停；Pad仅自有HTTP会话已删除/原方向设置恢复，未知Runner保留，13未知Runner不改。0媒体/蜂窝，28/114保持。

实际接受映射：TVDetailView/TVMediaShelf/TVPersonCard明确焦点目标及确认后的横排记忆；移动LaunchpadView的JellyfinHeroCarousel/HeroSlide同画布与JellyfinMetadataFlow自然宽。固定AV/KS、Range/缓冲/音字幕协商未改；本批为详情导航/布局，不关闭原矩阵。

2026-10-25接续：用户指出上一批仅验证跨区可达，实际播放区Down仍落第二演员；完整有序闭环未覆盖。已加逐键精确目标测试，旧实现首Down→cast-0失败，整链35断言失败包含传播与旧similar标识缺失，不能计35独立缺陷。当前补显式区域落点/横排记忆，尚未新包验收；原40＋6不覆盖此缺口，不关闭28/114。

2026-10-25 19:45：TV首演员Up空间缺口已补焦点区域，普通新包9896b4c9/27签名19:30保留数据安装；40逻辑＋6无媒体UI、真机详情31方向与四根页/子页32检查完成。包括首/末演员Up及相似区上下，非所有动态界面/帧时间验收。两次自有Runner停/设置恢复，TV偏好与上一批末0变化，手机0操作。18条海报抽样确认源分辨率不一；白夜旧500×750但提供方可取中文1200×1800，实际图片下载解码通过，高清补全尚未接入产品。28开放／114格保持。

接受实现映射：TVViews.TVDetailView/TVMediaShelf及TVNASViews偏移操作组focusSection，原网格最小揭示不改；DEBUG内存夹具仅测试。高清图片仍原Jellyfin展示路线，候选可用不当产品已接入；解码/Range/缓冲/音字幕协商未改。

2026-10-25 19:20：三端详情精修已用普通新包逐机实看；共用海报/元数据格式、手机续播与重播同行、分类优先实际背景图。TV40逻辑＋5无媒体UI过；真实网格23次方向核对与最小滚动有证据，非帧时间验收。Pad黑屏经唤醒恢复、原因未知，最终详情和返回实看；自有Runner/设置已收尾。新报首个演员Up失效，当前继续全局方向键审查；新增高清海报/独立刮削调研。28开放／114格保持，未改播放传输，源音字幕切换及原弱蜂窝问题仍开放。

源码映射：AppTheme.MediaDetailDesign/NastartMediaFact共同格式与样式；LaunchpadView.Jellyfin详情/TVViews.TVDetailView只读展示，TVModels.TVDetailStream解码来源参数，TVJellyfinClient.libraryArtwork只读背景图。固定AV/KS解码、Range、缓冲及选流未改，40＋5不替代实播矩阵。

2026-10-25 15:39：[TV层级与遥控器批](../archive/handoffs/2026-10/2026-10-25-TV-CONTEXT-NAVIGATION-AND-REMOTE.md)已完成主Tab仅根页、共同导航栈、实际宽度长简介折叠、演员去空子页、共享重播图标及JF遥控器控件/轻量进度焦点。最终38逻辑＋5UI及真机逐层返回、帮助/网络返回、S01实际出画/暂停有限核对；蜘蛛侠3最终短窗仍准备保留。13/Pad/TV最新普通包保留数据安装、最终源快照0漂移，原偏好保持/自有采集停。豆瓣来源未核，不伪标；TV文件KS、完整播放及原蜂窝问题仍开放。

2026-10-25 15:04：[源轨身份、播放意图与诊断校正](../archive/handoffs/2026-10/2026-10-25-SEEK-PHASE-AND-TRANSPORT-SCOPE.md)完成：旧late metrics 144项62归属误标已按发出记录校正；共享UI丢绝对源音轨/字幕ID及sidecar导致文件HLS准备拒绝已修，缓冲actual=false误当用户暂停已改读取AV/KS真实意图。9/10/12三组定向分别过（不相加成全量）；普通a4477a45最新保留数据装13/Pad、570输入/30签名/安装偏好0变化。13真实早期+15已HLS重建并startsPaused=false、实际继续电影/内部推进162秒/普通返回；三窗均停自有媒体和syslog、原网Selected＋Wi-Fi图核，其他偏好保持。完整声音/帧时间/格式族/并发、KS长等待与持续几KB仍开放，28/114不关闭。TV新增KS只读接口未重建，不以11:14旧包当当前源码回归。

2026-10-25 13:25：[蜂窝大文件与受限连接复用](../archive/handoffs/2026-10/2026-10-25-CELLULAR-FILE-SEEK-TRANSPORT.md)完成8定向测试，普通Debug主SHA f453254b已保留数据装13/Pad（12:51/13:02，570输入/30签名、安装偏好0变化）。13真实4G两轮文件各40次seek，pinnedRoute分别18/3条连接复用；末正/反内部恢复AV 9832/1451、KS 6009/9443ms，JF新包±15为1543/733ms，起点/轨道/路线不同不排名，持续几KB/s尚未稳定复现。受限pool只同route/origin、沿原CertificatePinStore策略，单任务取消/路线撤销隔离；KS一窗引擎确认4040ms、缓存就绪9186ms，网络/解码尚非单一根因。两机S01双入口实图/普通返回已核，Pad浮窗呈现仍缺；每窗自有媒体停/原网Selected＋Wi-Fi图核，Pad Runner已停、13未知Runner未改。非Release/全格式/并发/音听/帧时间验收，28开放/114格保持。

2026-10-25 11:33新用户报告与优先级：18蜂窝下设备文件入口的《指环王》等大文件seek后速度降至几K/几十K，JF入口无同样问题；用户明确授权用当前USB iPhone13真实蜂窝对照/优化。原三端一致性任务继续，18外出安装暂缓；本批尚未切蜂窝/无复现结论，先核13当前包/原Wi-Fi/实际端点，按双入口执行卡匹配文件/轨道/位置及原流/HLS，分离真实供给、旧请求取消、解码等待与显示速度。每窗finally停止自有流量并确认原网已连接及Wi-Fi图标，弱蜂窝指标未知保留未知，不改VPN/NAS/凭据。28项/114格不关闭。

2026-10-25 11:20：[播放控制与同款动作](../archive/handoffs/2026-10/2026-10-25-TV-TRANSPORT-PARITY-AND-MEDIA-ACTIONS.md)共用15秒/倍速/圆形控制及继续/从头同款按钮，TV JF固定AVPlayerLayer＋应用菜单；当前普通新包37逻辑＋4严格无媒体UI通过。实际S01 11次回退165秒准确，同cue菜单前/开/后字幕bbox一致/实图已看，菜单上移此场景修复；两级返回同PID稳定。本轮完整音轨/字幕/声音/帧时间和TV文件控制仍待验，保留旧失败；原10偏好不变/设置GET恢复/自有Runner已停。13与新Pad已装同一最新移动包，Pad重连及设备旧清理已核，18外出暂缓。28开放／114格不关闭。

2026-10-25 09:30：[共用移动设计／焦点／去重复返回栏](../archive/handoffs/2026-10/2026-10-25-SHARED-DESIGN-AND-TAB-FOCUS.md)已装TV09:18普通包：与手机同文件AppTheme／主次按钮／流光色组，Tab聚焦即切页，去顶部返回栏和纯返回按钮、只读页保留焦点。6步停顿焦点＋12页面/返回检查、35逻辑＋3无媒体UI通过；帮助／网络／文件排序逐层返回，详情高亮实看。S01/JF出画后2Menu瞬时回详情，但后续又出现播放器，稳定退出仍失败，已主动停媒体正常重开首页；原10偏好全同、设置GET恢复／Runner已停。13共享移动包正常页面核，18后来USB消失未装该共享包，Pad仍缺席。全三端UI／播放完整一致性未完成，28／114保持开放。


2026-10-25 07:50：[TV 顶栏与首屏间距](../archive/handoffs/2026-10/2026-10-25-TV-ROOT-SCROLL-AND-PAGE-SPACING.md)普通新包已安装；固定顶栏／移除重复占位／共用紧凑页头，四页14滚动＋帮助/网络2返回、35逻辑/2UI通过，原10偏好全同/自有Runner已停。13四根页竖屏间距23–27点，Pad当前缺席待复核。[18有线新包](../archive/handoffs/2026-10/2026-10-25-IPHONE18-WIRED-REFRESH.md)07:33安装并正常NAS首页实看、26非诊断偏好不变，取代此前待识别签名阻塞；实际DSM仍自动LAN、域名旧问题继续暂缓。28开放／114格不关闭。

2026-10-25 07:15：[作者位图同源与新包回归](../archive/handoffs/2026-10/2026-10-25-AUTHORED-BITMAP-AND-DEVICE-REFRESH.md)已接移动/TV实际字幕层；13定向＋TV35逻辑/2UI通过，13/Pad/TV普通新包已装及正常首页实看。13两轮真实输入超时，迟到KS内部事件不当电影/字幕证据；Pad未播放且随后USB缺席，设备端Runner/设置收尾待重连核对。18当前签名不含设备/未装最新。28/114不关闭。


2026-10-25 05:23：[共用字幕视频区域](../archive/handoffs/2026-10/2026-10-25-SHARED-SUBTITLE-GEOMETRY.md)已实接移动原策略与TV文件KS，最终字幕观察隔离到子树，保留焦点返回。TV最新509输入/27签名包保留数据安装；S03一Menu、S01两Menu回原目录/同PID并停止，初版3Menu失败留档。最终移动8几何/像素＋TV2几何/2UI正式过、Release仅编译过；作者坐标/完整字幕/手机真机待验。18无线认证成功，新570输入包未装：新profile不含18，旧签名06:23:57到期，Xcode找不到目标，已一次询问有线解锁续签。仅自然续播/Runner清理，28/114保持。

2026-10-25 05:00：[TV返回事件定位与修复](../archive/handoffs/2026-10/2026-10-25-TV-EXIT-EVENT-PROBE.md)：观察版真片3次Menu未触发exit；无媒体夹具可退。将同一返回规则接到视频焦点层后，最新27签名普通Debug已04:47保留数据安装，S03/S01实际出画、各1次Menu回原目录、同进程及stop完成均核。候选32+5断言过但driver中断，独立2UI正式过；移动模拟器157执行/1跳过/0失败、Release仅编译过。仅自然续播变化/自有Runner全停，手机0设备操作，字幕与全播放契约尚未统一，28/114保持。

2026-10-25 03:22：[TV返回调查](../archive/handoffs/2026-10/2026-10-25-TV-PLAYER-EXIT-INVESTIGATION.md)两轮候选均32逻辑+1UI通过，但各一次Menu实片返回仍失败，均主动止媒体/停Runner；改动已逐字节回退，稳定源码508输入全同，重新构建27签名包/保留数据安装并正常首页实图核过。无媒体网络页相同Menu一次可正常回设备，缩小到全屏路径而非根因已定。9偏好仅自然续播变化，三次自有Runner全停，28/114不关闭；手机三台0操作。

2026-10-25 00:03：[18最新无线安装](../archive/handoffs/2026-10/2026-10-25-IPHONE18-LATEST-WIFI-INSTALL.md)按用户新授权完成：24日23:57:29 Complete/lookup、最新569输入/30签名普通Debug、独立正常空环境原生NAS首页/Wi-Fi已看；26非诊断偏好安装/启动后全同。无重配/WDA/网络改动，旧无线reset根因未定；实际DSM仍自动选内网IP，固定域名旧问题未修且继续暂缓。0媒体，28开放/114格不关闭。

2026-10-24 23:51：[三端代码审查/服务状态修正](../archive/handoffs/2026-10/2026-10-24-CODE-AUDIT-AND-SERVICE-HEALTH.md)完成应用源码库存和[26域控制流对照](../architecture/CROSS_PLATFORM_CODE_CONSISTENCY.md)：iPhone/iPad同实现，TV仅底层KS共用，完整播放链仍分叉。移动快照发布后立即探测/逐项更新，157执行/1跳过/0失败；13 23:44:00、Pad23:43:42最新普通30签名包保留数据覆盖，空环境首页实见状态，非配对启动性能。TV23:10大MKV有实际画面/双语，但三次Menu退出失败；已止媒体/停自有Runner、正常首页恢复，未修复退出/字幕。28开放及114格不关闭，18暂停。

2026-10-24 23:04：[TV文件与服务浏览](../archive/handoffs/2026-10/2026-10-24-TV-FILE-SERVICE-BROWSING.md)补四种服务端排序/升降序/代次隔离、真实文件信息和服务名称镜像筛选；32逻辑+1UI、当前27签名包保留数据更新及真机16个浏览/返回检查点，原偏好0变化/自有Runner停止。仅UI与只读元数据，0新媒体，28项/114格不关闭；大目录分页/写操作与完整播放仍待验，18仍暂停。

2026-10-24 22:20：[栈列信息页与返回回归](../archive/handoffs/2026-10/2026-10-24-STACK-INFORMATION-PAGES.md)将移动原生分区统一为侧线/紧凑行/等宽数字，TV设备/我的改栈列单行信息布局，资源表/服务目录按当前主题切换（修正目录强制栈列）。TV当前源码28逻辑+1UI通过；三台普通Debug保留数据更新，13/Pad设备子页和三类提醒表单、TV资源/网络/证书/服务/事项取消返回已核，后续覆盖/失败/恢复以本批JSON为准。未新增播放/性能验收，28项/114格不关闭，18暂停，真实iCloud仍缺。

2026-10-24 21:38：[三端主题与媒体入口](../archive/handoffs/2026-10/2026-10-24-GLOBAL-THEMES-AND-MEDIA-ENTRY.md)已统一内容画布/染色卡片，手机/Pad两个快捷入口合入NAS摘要；浅色流光调淡、深色增强，TV栈列改等宽排布并保留原流光配色。三端共享目录/当前账号电影统计已写，13/Pad实见12/112；TV统计与iCloud不可用状态入口真机核对。当前免费签名、无CloudKit权限，真实同步仍缺；28项/114格不关闭，18暂停，本批0媒体。最新包与失败/恢复边界见该批结果。

2026-10-24 18:56：TV [外观、连续海报与竞品批](../archive/handoffs/2026-10/2026-10-24-TV-APPEARANCE-POSTERS-AND-COMPETITORS.md)进行中：用户新增统一卡片/图标、网络返回、事项字号、媒体授权/倍速入口归位、继续观看/最近添加/演员相似与网易爆米花视觉参照。最新候选严格图片尺寸+自动分页回归中；22逻辑+1UI属于前一媒体包，未关闭28开放或手机114格，18仍用户暂停。

2026-10-24 18:02：[TV界面/功能对齐批](../archive/handoffs/2026-10/2026-10-24-TV-UI-PARITY-AND-PLAYBACK.md)统一四Tab、字体、三主题、Docker默认显示/分组、服务详情、设备资源子页、我的设置、本机事项与JF海报/原生播放控制；20逻辑+1UI通过，最新27签名包保留登录覆盖/普通原生启动。三主题、服务详情/目录和文件入口已真机核；JF实际出画/退出与音字幕等边界见该批，不宣称完整平移。18继续暂缓，手机源码未改，28项/114格不关闭。

2026-10-24 15:50：[TV核心播放/服务批](../archive/handoffs/2026-10/2026-10-24-TV-CORE-PLAYBACK-AND-SERVICES.md)补共享兼容文件播放、固定JF入口、音频路由/音乐目录、只读服务发现及表单设计。修正漏嵌KSPlayer的DYLD启动失败后，最新27二进制包保留DSM登录覆盖/真实首页、设备数据、运行容器、共享目录已核；18逻辑+1UI通过，实际两入口音视频仍待验证。用户要求Docker不阻塞核心播放，仍尽量对齐移动端；18地址支线继续暂缓。本批不关闭原28项。

2026-10-24 14:28：[TV迁移与双机回归](../archive/handoffs/2026-10/2026-10-24-TV-PARITY-AND-DEVICE-REGRESSION.md)：用户要求TV功能尽量与手机/平板一致，重点完善TV；18地址问题暂缓后续修复。真实TV18.2开发就绪，新包补正式图标、DSM/JF双入口、DSM登录/OTP/概览/分页文件与系统播放断点，14逻辑+1UI通过；14:15覆盖/14:16普通原生新入口已核，真实DSM闭环/桌面图标仍待验。手机174输入未改；13再覆盖25偏好同，新Pad自身源包/安装身份已核。两机S01/JF各一次30秒不同原生片头/普通回原详情，原轨道/其他偏好保持、无新崩溃，自有媒体采集已停、新PadRunner0。18有线覆盖成功但用户反馈实际仍IP＋端口，未修好；无线现代运行时同样容器断开、根因未定。28项及114格不关闭，TV完整差异见[功能对照](APPLE-TV-FUNCTION-PARITY.md)。

2026-10-24 13:40：[新iPad11与13回归/18无线核对](../archive/handoffs/2026-10/2026-10-24-IPAD11-ONBOARDING.md)：新Pad12:23目标包/WDA安装成功，用户登录后普通NAS首页/S01文件30秒实际片头及普通回原详情已核；新书签0→1、其他偏好保持，App0/Runner0/Wi-Fi收尾。13于12:50同源码兼容包保留数据覆盖，真实S19原流4000.073→12Mbps/PGS8候选单次实际回调/22.846秒commit，静置横条隐藏但候选无可验cue，旧字幕遮挡/普通自动仍开放，12:59完整偏好/自有资源收尾。18历史无线成功链路已复核，当前广播实际配对身份已找到；解锁后仍VendContainer断开，0上传/安装/启动，域名配置未改。发现工具新增当前广播身份核对，16工具测试通过，App源码未改。28需求不变，旧76＋新Pad38格独立，不判整格P。

2026-10-24 12:00：[横条静置/AX/引擎对照](../archive/handoffs/2026-10/2026-10-24-HOME-INDICATOR-CONTROLS.md)：无App源码/新构建/测试重跑，174输入保持，13本轮11:44保留数据覆盖10:57包及正常首页/25偏好保持。三组本地原生对照（0AX、每2秒AX、真实KS→AV）静置均可隐藏横条，未证通用host/AX/AV根因；12图已看，不当PGS/完整音画验收。真实S19原流4000.094秒/两图横条隐藏；候选一次点击后效果未确认，应用回调/预热/提交0，未补点，不当已进入候选或40秒失败。按钮AX矩形与原生蓝色区域对齐（全帧尺度3已核），但实际命中未证。末11:57普通NAS首页/源包回执/完整偏好两读稳定/36轨道24项/Wi-Fi无PiP/自有资源停止核过。PadUSB缺席/未装最新；18发现解析失败/最新未装/固定域名未启用。0蜂窝，旧候选遮挡及28项/76格保持。

2026-10-24 11:05：[候选全屏承载及字幕反例](../archive/handoffs/2026-10/2026-10-24-LAB-FULLSCREEN-PARITY.md)：仅Debug复用普通全屏presenter、避免底页覆盖提前释放代理，实际UIKit呈现/关闭资源等20定向测试、15预检/真机构建通过。10:57包13于10:58保留数据覆盖/25偏好全同/普通空环境NAS首页实图；S19深位置单次手动候选27.528秒提交/储备0.801/AV采样stall0/末1:07:19已看，原流计数9/转圈仍有。7原生图横条仍可见，候选30秒英文被盖住，45秒控件隐藏仍有横条，未修字幕。末11:01普通NAS首页、源包/回执/偏好两读稳定/36轨道/24项/Wi-Fi无PiP及自有资源停止核过。Pad实时USB缺席/仍09:48包；18发现解析失败/最新未装/固定域名未启用。0蜂窝、0Mac媒体GET，不作普通自动/完整音画/帧时间/Release或旧失败关闭，28项/76格保持。

2026-10-24本批离线接续：重看09:23旧包S19两张原生图，候选英文底行确被系统横条盖住，原流同Debug根也有横条但cue更高；源码诊断根直接NavigationStack，普通全屏host已有自动隐藏策略。仅定位承载差异，未改App/新增媒体或证明普通同cue通过；下一候选证据先统一承载。详[本批接续](../archive/handoffs/2026-10/2026-10-24-DSM-FIXED-ADDRESS.md)，不关闭字幕或76格。

2026-10-24 10:05：[DSM固定地址](../archive/handoffs/2026-10/2026-10-24-DSM-FIXED-ADDRESS.md)：新增每连接“始终使用此地址”，Keychain/表单保存，恢复只认证配置地址、失败不认证发现LAN；旧记录默认false。19定向XCTest/15预检/普通真机构建通过，09:48包13于09:50、Pad于10:00保留数据覆盖且偏好全同/空环境NAS首页实图已核，末源包/回执/完整偏好稳定/自有资源停止。13表单域名但09:51登录目标内网，现有会话蜂窝迁移未验。18实时发现/解析仍失败，最新包未装/固定域名未启用；0媒体/0蜂窝，不继承09:23媒体为本包回归，28项/76格保持。

2026-10-24 09:40：[采集器接手修正与DSM地址核对](../archive/handoffs/2026-10/2026-10-24-HANDOFF-OUTPUT-AND-DSM-ROUTES.md)/[安全结果](../testing/results/2026-10/2026-10-24-handoff-output-and-dsm-routes.json)：仅DEBUG复用warmup已解码输出，避免诊断新增输出扰动；反例先失败、10定向正式成功/15预检/真机构建通过，09:23包09:31:32保留数据安装13。真实S19手动候选新窗30.172秒提交、七配置边界output1/empty=no、评估等待67ms，原流计数9/30秒转圈与底部字幕重叠保留；旧窗23.803秒/1063ms及供给不同，不作提速A/B或旧失败关闭。末09:37普通空环境NAS首页/完整偏好两读稳定/36键轨道/24项/Wi-Fi无PiP/自有资源停止核过。Pad本批0媒体/仍08:37包；18未连上/最新未装。用户要求18实际DSM始终域名＋端口；源码当前可恢复选LAN，历史偏好输入仍域名不证明Keychain/会话。下一步按连接保存固定地址策略，13原自动不变，18待实际启用验收；28项/76格保持。


08:58离线接续：本批深位置7条配置边界显示提交后才从autoWait=no/forward0.5改yes/3，当时储备0.790秒；继续后waiting、clock未进990ms，再playing。已分开清单/原流起播/接手后等待；提交门槛与安装后配置的时序差异是待验证假设，尚未实施修正或证明唯一原因，下一步固定同供给/40秒反例，保持原流、解码/对齐与取消代次保护。0新媒体/设备/源码，不改当前包或28项/76格状态。

2026-10-24 08:52：[手动Debug深起播修正及12Mbps深位置接手](../archive/handoffs/2026-10/2026-10-24-MANUAL-LAB-DEEP-RESUME.md)/[安全结果](../testing/results/2026-10/2026-10-24-manual-lab-deep-resume.json)：漏传准入时长导致4000秒意图变0.052，现仅DEBUG补元数据，7定向XCTest/15预检通过，普通/自动/Range/缓冲/40秒/NAS/Release未改。08:37普通包已13/Pad于08:40:06/08:48:52保留数据更新、安装前后偏好全同/空环境NAS首页实图已核。13实际4000.148秒→12Mbps真实NAS候选，事件间22.826秒提交/末Candidate Lab1:07:38实图成立；接手后AV waiting/时钟未推进990ms保留，非无感P或旧40.005秒/7300ms修复。先前两窗0候选工具失败保留；本批Pad0媒体。末13/Pad36或29键轨道/24或17项及两读稳定/Home Wi-Fi/自有资源停止已核；18解析仍失败/无同目标，08:37最新未装。28项/76格保持。

2026-10-24 08:20离线接续：[普通自动触发核对](../archive/handoffs/2026-10/2026-10-24-IPAD-FORMAT-REGRESSION.md)读取既有13/Pad S03三窗与当前规则，0新设备/网络/媒体/App修改；预测合格51/55/30，数值预测容量均未低于本片41.788Mbps静态门槛，缺数值保持unknown，储备/连续缓冲触发均0。不是自动采样未执行，也不证明失败重试通过；下一窗须真实自然触发/新协商和失败候选自身预算/trace/代次证据，停止同条件无触发延长。总账当前结果/执行顺序已更正旧设备安装描述；18最新06:20仍未装，28项/76格不变。

2026-10-24 08:14：[Pad代表格式普通回归](../archive/handoffs/2026-10/2026-10-24-IPAD-FORMAT-REGRESSION.md)/[安全结果](../testing/results/2026-10/2026-10-24-ipad-format-regression.json)：06:20普通包/本机06:26回执逐窗新核，S03/S08/S11/S18各60秒实际不同电影/片头及Wi-Fi已看；S03首次关闭stale保留，私有工具显控时序修正后15秒短复验及后三样本均普通回原详情实图成立。S03两窗起播计数1/735或1551ms、其他三窗0，均非全帧/听音通过，S11 Off与S18片头不算字幕验收。未改App/构建/安装/新增测试；原生有界XCTest复用有效WDA，无新WDA安装。08:11正常NAS首页、08:12新核174输入/包/自身回执/USB、29原键轨道/其他17偏好保持且两读稳定、Home Wi-Fi无PiP/App0Runner0/自有host0已核，仅自然进度字段变化。两类助手误断言和首次stale不抹除；18最新06:20仍未装，既有连接阻塞待环境变化。28项/76格完整状态保持，回到普通自动/真实再协商与深位置条件缺口，不重复已完成窗。

2026-10-24 07:49：[真实NAS原流→PGS候选](../archive/handoffs/2026-10/2026-10-24-REAL-NAS-CANDIDATE-HANDOFF.md)补13/S03、S19显式Debug手动接手，原片推进/候选解码对齐提交/后续实图均核，warmup事件至提交6.524/6.090秒；2Mbps从头/提前私有协商，不关闭普通自动/旧12Mbps深位置40.005秒失败或7300ms。S03黑图符合源19.728–21.980秒转场；S19 stall1524ms含playing且时钟推进，保留计数、不当屏幕卡顿或无感通过。无源码/构建/安装/新增测试，沿06:20普通包；07:46:38源包/回执/完整偏好/36轨道/Home Wi-Fi无PiP/自有资源收尾已核。18同目标0、最新仍未装，既有人工请求待反馈；Pad本批0，28项/76格状态保持。

2026-10-24 07:28：[真实NAS HLS与代表格式回归](../archive/handoffs/2026-10/2026-10-24-REAL-HLS-AND-FORMAT-REGRESSION.md)补13有限证据，无源码/构建/安装变更，最新仍06:20普通Debug。S03/S19显式2Mbps H264/AAC/PGS Encode的真实NAS AV窗均实际出画，master/media各1上游+1缓存命中；内部first_frame12.191/4.922秒，S03首片仍10.363秒等头，非普通自然候选/配对提速，旧40.005秒失败及7300ms保持开放。13普通S03/S08/S11/S18各60秒/普通回原详情已看，S03前段转圈/末stall2，其他末stall0不当完整呈现PASS；S08旧名0 Play定位失败保留。S18两张黑场以45秒成对原生/WDA实图及同源有限192MiB/离线70秒参考核实，与源短转场一致，不建立持续App黑屏或盲改布局。07:23恢复空环境NAS首页、07:24:41源包/自身回执/完整偏好两读/36原轨道/Home Wi-Fi无PiP及自有资源结束已核。18规范化广播同目标0，未发备份/安装，仍旧00:00包；既有人工请求待反馈。Pad本批0操作，仍06:20包/前批收尾，28项/76格完整通过率保持。

2026-10-24 06:31：[单变体VOD主清单复用](../archive/handoffs/2026-10/2026-10-24-VOD-MASTER-REUSE.md)45 XCTest/15预检通过；只在同route/完整URL子VOD仍在时复用master原文，复杂/直播清单沿原路，不改分片/Range/40秒/NAS。06:20普通Debug已保留数据安装13/Pad并实图核空环境NAS首页。13实际本地AV播放证明master/media各1上游/1缓存命中、23完整分片及不同画面，非真实NAS/PGS提速。13/Pad S01双入口各30秒实际图/普通回原详情已核；Pad文件3秒黑场转圈、末stall1保留，其余三窗末stall0，非整格P/声音/完整帧时间。最终13/Pad源包/回执/完整偏好两读稳定、原36/29键轨道与其他24/17项/Home Wi-Fi无PiP及自有资源停止已核，只有自然进度变化；Pad原生App0/Runner0。18本轮服务解析/浏览无目标，未进入备份/安装/启动，仍仅确认00:00包，既有解锁请求待反馈。真实PGS40.005秒失败/旧7300ms及代表格式回归仍开放，28项/76格状态保持。

2026-10-24 05:29：[自动失败重试真机验证](../archive/handoffs/2026-10/2026-10-24-AUTOMATIC-RETRY-DEVICE-LAB.md)40 XCTest/15预检通过，05:05普通Debug于05:06:36保留数据安装13。本地显式Debug/H264/AAC故障窗由原自动规则20→8Mbps、首候选503失败后沿失败候选trace自动8→4Mbps并提交，实图已看；8/4仅协商上限、同一预编码素材，非真实编码质量/NAS/PGS性能。准备中取消窗无第二协商/提交且上游连接关闭。普通S01/JF空环境30秒不同片头/回原详情已核，末stall0，非完整帧时间/声音/整格P。05:19恢复普通NAS首页，05:20源包/回执/完整偏好两读稳定、36原键轨道/其他24项/Home Wi-Fi无PiP及自有资源停止已核，仅自然进度变化。18在容器备份连接中断，安装指令未发；已一次请求解锁保持Wi-Fi，仍仅确认00:00包；Pad本批0操作亦为00:00包。真实40.005秒PGS失败/旧7300ms未修，28项/76格完整通过率保持。 05:29继续离线核真实JF/文件后续loader：候选自身ceiling/trace、新请求源轨道及live起点在当前源码可追踪；未发现新增修正依据，未发新NAS/设备请求，不替代真实第二次协商/PGS性能验收。

2026-10-24 00:30：[失败候选重试修正](../archive/handoffs/2026-10/2026-10-24-FAILED-CANDIDATE-RETRY.md)37 XCTest/15预检通过，00:00普通Debug三台保留数据安装均确认。13/S03及S19/JF各150秒实片/PGS/普通返回已看，内部再缓冲3222/6290ms保持，两窗各149决策attempt0，不能当自动重试或旧7300ms修复。Pad/S01文件/JF各60秒实图/普通回原详情已核，前置0 Play工具失败保留，非整格P。18于00:08:57 Complete/lookup，其他24偏好/书签键轨道保持，1条目进度字段变化来源未知；新包正常首页因用户另一前台应用未核。最终13/Pad完整偏好两读稳定/原轨道/Home Wi-Fi无PiP与自有资源停止已核。28项及76格完整通过率保持，下一步先补可重复触发的自动失败后重试接线，停止同条件原流重播。

23:44补：实际Swift规则反例核实原回退上下文保持时可12→12Mbps重复；失败候选预算续接/代次隔离待实现，不认定已修复或强制示例1Mbps，详本批归档。

2026-10-23 23:40：[候选供给核对](../archive/handoffs/2026-10/2026-10-23-NATURAL-CANDIDATE-TRANSFER-AUDIT.md)将清单后22.264秒拆为首片等头和持续正文/解码等待，不能称纯解码慢；精确关联两个读取至一次硬件H264/AAC+PGS编码。13本地供给充足对照37.052秒提交，有限原储备/持续限速对照40.361秒alignment失败，支持聚焦供给和时机，非单变量性能/真实NAS修复。无App/包变更，23:38已恢复普通环境并独立收尾；Pad/18无新操作，28/76不变。下一步先固定候选预算/时机与重试档位规则，避免仅改截止或解码器。

2026-10-23 23:10：[KS→AV、S01与Pad更新](../archive/handoffs/2026-10/2026-10-23-KS-AV-S01-AND-PAD-UPDATE.md)新增有限证据，App/21:48包未变。13合成连续MKV的真实KS→AV手动切换5.151秒对齐提交；S01正常双入口各60秒有实际画面/普通返回、采样stall0，非同起点性能或整格验收。首助手误检索S03的失败未计S01，实际自然候选attempt1、清单12.059秒/解码34.323秒落后原流19.041秒、40.005秒alignment失败保留原流；真实候选提速与旧7300ms再缓冲均未修复。Pad23:01:06保留18完整偏好更新当前包、23:04空环境NAS首页及既有有界XCTest/WDA控制实图核过；首旧截图接口失败保留，23:05自有原生App/Runner0/host停止，Pad本轮0媒体，双入口/双端仍待补。18安装与首页前批已完成，本轮未再操作。13最后两读稳定，36原轨道及其他偏好保持、仅三个自然进度书签变化。28/76状态不变；以下更早“Pad待更新/KS→AV未证”按各历史窗口理解。

2026-10-23 22:31追加同包本地总预算反例：候选清单32.433秒准备、33.083秒解码，40.008秒alignment阶段deadlineRemaining=0，未对齐/未提交且保留原流；末图Original Lab/00:49，稀疏黑场图不当连续呈现或声音验收。22:29:38全部实验资源停止，22:30:23–31恢复空环境正常NAS首页，22:30:59源包/25完整偏好两读全同/WDA1/1/auto10/2/Home Wi-Fi/host0独立核完。仅本地显式Debug控制，不改App/包或真实7300ms再缓冲结论；18安装与首页已完成。

2026-10-23 22:20：[候选真机控制与18最新包安装](../archive/handoffs/2026-10/2026-10-23-CANDIDATE-DEVICE-LAB-AND-IPHONE18.md)完成本批有限证据。新增显式Debug同源/已知时长/手动单次候选按钮，沿原replaceSource/完整VOD/解码/对齐/提交，普通环境隐藏、Release不编译，不改自动触发/缓冲/Range/信任。20不同XCTest正常通过、15预检；13本地快/慢候选提交，慢manifest25550ms/总36473ms、原流内部时钟持续推进；取消10710ms清单阶段失败/未提交、上游部分正文停止，黑场/稀疏图限制保留，非自然自动/真实KS到AV/音画性能验收。21:48普通Debug包（174输入/29签名，IPA SHA 3aa6244882e38faac2404cf1b0cf6f7912cddc0a302f4ee4ceb4b6a08a883052）13于22:08保留数据安装；用户新确认家庭Wi-Fi后18于22:12:52 Complete/lookup，25完整偏好安装前后/启动后全同、实际空环境NAS在线首页/Wi-Fi已核。18旧连接/未安装/首页暂缓仅历史，不再列当前阻塞。13于22:17恢复普通首页、22:19源包/25完整偏好含36书签两读全同/WDA1/1/auto10/2/Home Wi-Fi无PiP/host0新核。真实S03起播后7300ms再缓冲仍失败，Pad当前包及S01双端、真实候选/完整声音字幕/PiP/Release待验；28状态/76格通过率保持。

2026-10-23 21:29追加同20:53新包[13/S03/JF一次正常90秒窗](../archive/handoffs/2026-10/2026-10-23-CANDIDATE-VOD-PREPARATION.md)：21:26:45进片，原生3/10秒转圈、30/60/90不同电影画面及两段双语对白已看，末1:06:32、普通回原PGS详情。内部802ms起播/7300ms起播后再缓冲保留；90决策/80预测合格均attempt0、无候选准备/接手，不判修复/全程流畅或候选验收，不与旧文件6.4秒配对比较。21:28:26已停自有App/日志/守卫，21:29源包/36轨道/其他偏好/WDA/Home Wi-Fi/host0新核、仅晚自然进度对应disappear并再读稳定。停止同条件重播；新候选真机受控条件、Pad受影响回归及18最新包安装仍开放，28/76状态保持。

2026-10-23 21:20：[候选完整VOD准备与13新包基线](../archive/handoffs/2026-10/2026-10-23-CANDIDATE-VOD-PREPARATION.md)已落地：注册根/已知有限时长候选在既有40秒总预算内先完整清单缓存再创建AV，取消只停本次上游任务、保留同route独立读取者及原播放器；直播/不可缓存沿普通AV。18不同XCTest正常结束、15预检/141主机报告测试通过，初版取消失败/测试后诊断中断保留。20:53普通Debug（174输入/29签名，IPA SHA `29155b89e97fe74c1c9f73bbd269bc7ee93710c22ec6a4e96453a14c300d3f4d`）20:57保留数据安装13，正常NAS首页及S01双入口21:04–21:07实际画面推进/普通返回已独立看；两窗起点/字幕不同，不比速度，采样stall0不当完整流畅或新候选切换通过。21:15收尾新身份/源包/36轨道/WDA1/1/auto10/2/Home Wi-Fi无PiP/自有host0已核；晚自然进度对应disappear再读稳定，工具失败不抹除。真实慢VOD候选解码/对齐/接手、旧6400ms再缓冲和Release仍未验/未修；Pad/18最新未装，28状态/76格通过率保持。下述18:00与“未改App”均各旧批次历史。

2026-10-23 20:13：[13自动降档条件离线核对](../archive/handoffs/2026-10/2026-10-23-IPHONE13-ADAPTATION-GATE-AUDIT.md)完成；本轮0设备/媒体/App构建安装。未改App的实际Swift策略按事件时间近似重放62决策、0不符，另3控制通过；原采样monotonic now缺失，reserve沿用记录eligibility，不冒充精确原始重演。本窗0降档请求/attempt0：10秒保护内不累计，保护后缓冲采样约3.15秒未达8秒；缓冲前仅1条预测合格，平均/运行需求和供给未同时满足确认条件。补主机报告predictiveDeliveryCapacity与预算容量区分，128测试通过；174 App输入/18:00包不变，无性能修复或新现场验收。已续核候选成本/调用点，首合格时储备约0.062秒、旧失败不当成功时延；下一步本地实际候选入口验证慢正文/完整VOD缓存准备与取消边界，尚未改钩子，不盲降门槛；18最新未装、28状态/76格通过率保持。

2026-10-23 19:35：[等待分段与现场可见播放](../archive/handoffs/2026-10/2026-10-23-IPHONE13-WAIT-ANALYSIS-AND-LIVE.md)完成。仅修离线报告，127测试通过；174 App输入/18:00普通包未变、无新构建安装。暂停预览1268/676ms与含主动暂停的13455ms时钟恢复已分开；源码容量检查配置0.05秒、诊断采样0.5秒，不能混称固定等待。用户质疑时19:22实图确为NAS首页，已解释此前离线；19:24–25现播13/S03文件1 Play/0选轨/seek/PiP，3/10/30及末图19:25:10实际1:12:15已看、普通回原路径。10秒仍转圈，同窗内部再缓冲6400ms保留，不能报流畅或修复。19:29最新包/36轨道/其他偏好/WDA1/1/auto10/2/Home Wi-Fi无PiP/自有host0已核；首偏好即时与晚读不等失败保留，1自然进度晚更新对应disappear、独立再读稳定。18最新仍未装、Pad本续接0，28状态/76格通过率保持。

2026-10-23 19:08：[13过滤/真实队列批](../archive/handoffs/2026-10/2026-10-23-IPHONE13-SEEK-FRAMES.md)及[同包暂停切轨](../archive/handoffs/2026-10/2026-10-23-IPHONE13-PAUSED-AUDIO.md)已收尾。9定向XCTest/15预检/117主机报告测试通过；18:00普通Debug包174输入/29签名，18:03保留数据覆盖13。首窗过滤12/19帧、实际队列各16/声明PTS并集0.656秒，只补诊断，不作过滤CPU或提速结论。暂停窗4→1→4期间7次界面时钟均1:10:46、约36秒，明确继续后3/10/30实图及18:42:15实际1:11:20已看，普通返回同完整路径成立；内部13455ms包含主动暂停保持，不是13秒切轨卡顿。首暂停窗保活归属检查误拦为0 Play，失败保留。首播放窗实时capacity副本0/持久9；暂停窗8个实时事件身份可核但字段均为子集、完整逐字段匹配0，不报完整采集。18:48最终输入/签名/回执、36原轨道/其他偏好/结束后完整偏好、WDA1/1/auto10/2/Home Wi-Fi无PiP/自有host0已核。全批3观察用例/2 Play/4选轨/1暂停/1继续/0手动seek与PiP；无活跃自有媒体采集。18最新18:00包未装、待可靠连接；Pad仅USB基础身份，0App/UI/安装/媒体。28项状态及76格完整通过率不变。

2026-10-23 17:28：[13切轨离线关联](../archive/handoffs/2026-10/2026-10-23-IPHONE13-SEEK-CORRELATION.md)完成，无设备/播放/下载/构建/安装或新图，173输入/iOS diff仍同16:32包。新包首send记录→首原始frame185/268ms、ready前17/21原始frame；旧3956ms窗首frame→ready仍2149ms，首key包早目标0.940s、12/12有界packet样本早目标。追赶/有效视频储备形成列待证假设，不报单包解码耗时、丢弃数、网络根因或修复提速。新task首正文583/92ms，旧539/557ms各自保留；完整task均值不作seek瞬时供给。下一步只补seek过滤接受/丢弃与PTS覆盖缺失观测，先归属测试再新包13回归；28状态及76格完整通过率保持，18最新包未装/首页暂缓、Pad历史包均未改变。

2026-10-23 16:51：[13队列观测批](../archive/handoffs/2026-10/2026-10-23-IPHONE13-SEEK-CAPACITY.md)仅Debug有界容量记录；首16:20版提前绑定未配置plan而零诊断保留，修正固定计划派生planID并补初始化顺序回归，4定向XCTest/15预检/112报告测试通过。16:32普通包16:34保留数据安装13、25完整偏好同，实际S03文件4→1→4及切后/恢复3/10/30图、普通退出已核。6条样本显示两次waiting音频储备已足、视频不足，视频约1.043秒后就绪；只定位本窗门槛，不归因传输/解码或报3956ms修复/声音/P。两窗2 Play/0手动seek/0 PiP/4选轨，16:45最终36原轨道/其他偏好、晚到自然进度与disappear对应及后读稳定、WDA1/1/auto10/2/Home Wi-Fi/自有host0已核。Pad0，18仍06:52；2026-10-23 17:01阶段收尾只读发现3服务/0匹配目标，已知实例当前解析失败，0安装/启动，未改配对或网络；正常首页继续暂缓。28状态保持。

2026-10-23 15:55：[13设备文件音轨切换](../archive/handoffs/2026-10/2026-10-23-IPHONE13-AUDIO-SWITCH.md)：沿07:33包，实时USB/173输入/签名/本机回执逐窗及最终重核。S03原粤语4→英语1→4，切后/恢复后3/10/30实际电影图与普通回原详情已核；恢复3秒仍转圈，内部恢复1571/3956ms、telemetry换轨stall1100/3100ms，非听音/精确屏幕或速度P。首窗codec名称谓词错误在选轨前停止，连续原XML已证面板打开，失败保留；只修私有语言行定位后完成。两窗2 Play/0手动seek/0 PiP/2音轨选取，36原轨道及其他偏好保持，自有播放/采集守卫停、WDA1/1/auto10/2/Home Wi-Fi已核。Speaker/5%音量只是路由，实际AUD仍缺，28状态保持；Pad/18零操作，无新包。 同批离线已拆恢复4：底层seek约0.564秒，完成到缓冲就绪约2.958秒；恢复期间门槛为1秒，恢复后才升4秒，故不能归为等满4秒。首包/首帧队列来源仍缺，110主机报告测试通过，零新设备/源码/包。

2026-10-23 15:37：[起播后缓冲离线分层](../archive/handoffs/2026-10/2026-10-23-IPHONE13-RESERVE-ANALYSIS.md)：13旧窗正文约30.26Mbps低于同窗75.09Mbps需求，代理无主动背压；Range续接发出间隔9.027/9.251ms，无多秒空档。恢复4秒门槛与起播保护已分开，不归因NAS/Wi-Fi、不盲调缓冲。修正主机派发/选取前计时混用，109报告工具测试通过；173 App输入未变，无新设备/播放/构建/安装或功能P。接13音轨实际输出，28状态保持。

2026-10-23 10:20：[13两入口中段冷续播](../archive/handoffs/2026-10/2026-10-23-IPHONE13-COLD-RESUME.md)沿用07:33普通包，173输入/签名/本机回执与实时USB身份重新核实，无源码/构建/安装变更。文件S03保存3875.241秒→实际1:04:35→1:04:58；JF普通中段停止3876.73秒获HTTP确认→冷详情/请求/初始时钟同值→实际1:04:36→1:05:06。文件起播后5301ms再缓冲保留，JF30秒仅起播1002ms、不作配对速度/整项P。首JF冷窗容器诊断未落盘导致0 Play门槛失败保留，实时同PID日志已有正确位置；只加私有读取备选完成第二窗，未改产品。4窗3 Play/1 seek/0 PiP，36原轨道/其他偏好、普通回原详情、WDA1/1/auto10/2及自有采集/守卫停/Home Wi-Fi已核。Pad/18零操作、28状态不变。

2026-10-23 08:04：[iPhone13主线有限回归](../archive/handoffs/2026-10/2026-10-23-IPHONE13-SEEK-INPUT-BOUNDARY.md)新增Debug滑块编辑边界，07:33普通包仅13于07:36保留25完整偏好覆盖，173输入/29签名/15预检核过；旧12路线XCTest未重跑。S19/S03文件各一次深seek实际恢复/画面变化/普通回详情已看，App结束值与下游目标一致，请求比例偏差已在提交前存在，非精确配对。S03/JF对白PGS→ASS→原PGS的实际中英cue及两次切后3/10/30图已核，原轨道7→5→7、close/disappear内存match/最终外部同entry，36原轨道/其他偏好保持。此前DVT零播放失败、横屏跨读中止及即时ASS快照保留；后续启动前已原PGS，不定持续保存故障。6窗5 Play/2 seek/0 PiP，自有播放/采集/守卫停、Home Wi-Fi已看；不是实际听音/冷续播/全字幕/逐帧/完整PiP/Release验收。Pad仍06:52；18本包实时发现/解析未验证、零安装，仍06:52且首页用户暂缓。28编号状态不变。

2026-10-23 07:26：[本地原流并行准备修复](../archive/handoffs/2026-10/2026-10-23-FILE-LOCAL-ORIGINAL-RACE.md)12定向/15预检通过，06:52普通Debug包已保留数据安装13/Pad/18，173输入/29签名/逐台回执已核。13/S19、S03设备文件及S01文件/JF均有3/10/30原生图（两大文件3秒黑场），不同后续画面和正常回原详情已独立复核；JF可见属性缺失导致的误断言及首窗/source超时保留。Pad/S01文件3/10/30实际WDA PNG及正常关闭同原详情已看，前两0 Play导航失败经实际label/中文分隔符定位后补齐；Pad/JF两窗0 Play搜索选择/详情source超时保留，当前新包该单元仍TOOL。13/Pad原轨道及其他偏好保持，成功窗仅自然进度变化；不作严格配对提速/全帧/全SUB-AUD或整格P。18新包06:57已装，锁屏且用户选择稍后核首页，不再催促。最新私有包`/tmp/nastart-file-original-race-evidence`；28项状态保持，按深seek输入新证据/供给→音字幕保存→PiP接续。

2026-10-23 06:32：[13设备文件普通关闭](../archive/handoffs/2026-10/2026-10-23-IPHONE13-FILE-NORMAL-CLOSE.md)新核身份/源包后1 Play/0 PiP，实际出画及一次完成回原详情，前后可见完整路径相同。原助手复合名称断言false保留，独立图/XML核实返回；36原轨道/其他偏好保持、1进度变化，App state1/1/自有采集守卫已停、Home Wi-Fi已看。标题返回后单行截断待复核。无App改动，未关闭整项；按总账主线接起播/零速/深seek。

2026-10-23 06:26：[18最新包重新安装](../archive/handoffs/2026-10/2026-10-23-IPHONE18-REQUESTED-REFRESH.md)新现场及源包签名核对后06:26:05 Complete/lookup；25完整偏好安装前后/启动后全同，原生首页/NAS在线/Wi-Fi已看。零播放，无App源码/构建变更，不新增完整功能验收。13用户已确认收起控制中心，恢复接续。

2026-10-23 05:55：[Pad S01暂停/定位](../archive/handoffs/2026-10/2026-10-23-PAD-S01-PAUSE-AND-EXIT.md)当前05:26普通包已实见3/10/30画面及暂停38→53→38秒；3次Play请求/0 PiP（含一次进片后观测失败），正常退出仍未验：完成应答200后方向读取/timeout阻塞，助手固定竖屏假设无依据，不当App退出失败或修复。停止同条件媒体；离线已核进入前/暂停均横屏，末尾完整source读取8.003秒超时，逐次方向响应/原详情后帧仍缺。后续按实际稳定方向观测，同方向不强走旋转接口。主机守卫/显式方向只读接口70测试通过，无App源码/构建/安装变化；最终173输入/签名再核、App/Runner/host均0，29原轨道及其他偏好保持、仅1进度变化，Home Wi-Fi已看，末窗设置恢复GET未完成且Runner已停。 28项保持开放，13仍控制中心待用户给条件；18未追加回归。

2026-10-23 05:30：[瞬态观测时效](../archive/handoffs/2026-10/2026-10-23-TRANSIENT-CONTROL-AGE.md)主机guard/USB已接可选0<预算≤2秒门槛，64工具测试通过。Pad首窗1秒到期0点击保留，后窗2秒内“我的/启动台”两次实图效果通过，派发年龄1.218/0.979秒；2次过期探针均0点击。建会话期间App换PID，撤销原进程保持解释，最终按新PID/出生窗清理，原生App/Runner/host均0、18完整偏好保持、Home Wi-Fi已看。0媒体/无App改动，不新增播放验收；13仍控制中心，已一次请用户收起。

2026-10-22 22:17：[13双入口暂停/15秒定位](../archive/handoffs/2026-10/2026-10-22-PAUSED-SKIP-TWO-ENTRIES.md)沿05:26普通空环境包，JF实见44→59→44秒、恢复推进及正常回详情；设备文件实见20→35→20秒、恢复23秒，最后完成按钮stale未确认正常退出，finally已停流/采集。两窗2 Play/0 PiP，早期DTX/助手state2门槛和文件导航守卫超时均零播放失败保留；最终36原轨道/其他偏好全同，仅2条进度变化，WDA state1/1及原生Home无PiP/Wi-Fi/auto10/2已核，原生进程清单不可用。不是严格速度配对或完整SUB/AUD/深seek验收，28项开放。 离线已核4.844秒输入间隔与4.5秒控件自动隐藏一致，缺任务起始证据，不改App或重播。

2026-10-22 21:59：[18晚间安装](../archive/handoffs/2026-10/2026-10-22-IPHONE18-EVENING-INSTALL.md)重新核当前配对Wi-Fi身份/173输入/签名，21:59:14保留数据覆盖同05:26最新普通包，Complete/lookup及安装前后/启动后25完整偏好全同。正常空环境启动及原生首页/NAS在线/Wi-Fi实际已看，解除首页暂缓；旧DTX/锁屏失败保留，0媒体，不关闭任何播放需求。无App源码/构建/测试重跑，接13按钮seek缺口。

2026-10-22 08:40：[Pad菜单目标](../archive/handoffs/2026-10/2026-10-22-IPAD-TOOLBAR-OBSERVATION.md)已由只读属性确定为可见/可命中的外层容器；一次菜单打开、原项关闭及回NAS首页实图通过，未改App/排序值。另首窗新FS pair已附加发布但snapshot/browser均HTTP200/API119，后窗新pair成功，间歇来源仍未知。源包05:26不变/零媒体/18偏好全同，最终原生App/Runner/host均0，Wi-Fi已看；已离线核日志目标相同/新pair/窗内无logout，缺线上SID与NAS端生命周期，来源未定；不盲重登，18继续暂缓、28项开放。

2026-10-22 08:28：[13数字样本探查](../archive/handoffs/2026-10/2026-10-22-NATURAL-SORT-SAMPLE-DISCOVERY.md)只见补零/未找到缺失元数据混合；只读既有四项L0 Passed，零重跑。[Pad两窗](../archive/handoffs/2026-10/2026-10-22-IPAD-FILE-SORT-CURRENT.md)实见正常首页NAS在线及12行文件列表，name/label差异和排序按钮displayed守卫失败保留，零排序点击，停止第三同条件。05:26包不变，13/Pad偏好全同、自有采集停、原生Home Wi-Fi已核；13原生进程读取失败与WDA state1分列，Pad最终App/Runner/host均0。下一步离线核Pad命中前提或独立字幕缺口；18暂缓、28项开放。

2026-10-22 07:52：[13子目录排序](../archive/handoffs/2026-10/2026-10-22-SUBFOLDER-SORT-CURRENT.md)实际三日期升/降序、六文件25KB–120GB大小与jpg/mkv/nfo类型双向顺序、四文件夹加一文件的优先规则及正常返回NAS首页均实图/AX核实。首窗重复关菜单stale失败保留，后窗删私有助手冗余操作后只接剩余场景；非App修复。两窗0媒体/预览下载，最终25偏好含36书签全同，自有App/日志停、Home Wi-Fi已核；源包05:26不变，18按用户暂缓、28项开放。

2026-10-22 07:35：[13根目录排序](../archive/handoffs/2026-10/2026-10-22-FILE-SORT-CURRENT.md)同05:26普通包12行AX同集合/升降序反转、原生图实际顺序已见；仅共享文件夹根目录，不当日期/大小/类型/完整UX-02通过。即时AFC旧值引发断言失败保留，最终25偏好含36书签完全恢复、App/日志停/原生Home Wi-Fi已核。主机只补invalid element state安全分类、18项工具测试通过，零App源码/构建/安装/媒体；18首页按用户新回复暂缓，不探测/催促，28项开放。

2026-10-22 07:20：[18当前包安装](../archive/handoffs/2026-10/2026-10-22-IPHONE18-CURRENT-UPDATE.md)按用户新授权已解除暂缓；现场iPhone19,7/iOS27.0/原配对与实时UDID核完，复用05:26普通包，07:12 Complete/lookup、25完整偏好相同。正常RSD启动两次失败/原生锁屏图保留，首页待用户打开，不重复安装。并行[13服务网页](../archive/handoffs/2026-10/2026-10-22-SERVICE-WEB-CURRENT.md)实见简洁网页隐藏App导航、回详情恢复；回Home选择器及菜单可见性守卫失败保留，两窗0媒体/25偏好全同，App/采集已停、Wi-Fi已看。无App源码/构建/测试重跑，28项开放。

2026-10-22 06:57：[当前包ASS小窗](../archive/handoffs/2026-10/2026-10-22-CURRENT-ASS-PIP.md)复用05:26普通包，13/S03/JF三张原生PiP3/10/30秒实际中英可见；一次显控后无暂停按钮，零Pause/Resume/Restore，不继承旧包往返。主窗恢复被系统目标前台守卫拒绝的失败保留，另一次正常PGS播放已恢复36原轨道/其他偏好，仅一进度变化；两窗共2 Play/1 PiP，自有App/采集/守卫均停，最终源包/auto10/2/Home无PiP及Wi-Fi已核。无新源码/构建/安装/测试，18暂缓、28项开放。

2026-10-22 06:45：[Pad进程与我的](../archive/handoffs/2026-10/2026-10-22-PAD-PROCESS-AND-MINE.md)先实测原PID state2/2挂起，激活即时前台/清理路径及后续state3守卫失败全部保留；未以PID存在冒充媒体。保存诊断后按已有授权做一次正常App基线重启，空环境读回、NAS首页/我的无恢复提示均实图/AX成立，18偏好保持、0媒体。原未知与新自有PID及Runner/host最终原生均无；无新源码/构建/安装，28项开放，不认定进程来源或NAS速度。

2026-10-22 05:56：同[Pad批次](../archive/handoffs/2026-10/2026-10-22-IPAD-CONFIGURED-RESTORE.md)继续复用既有已签名Runner，120秒有界native RSD/XCTest、ready/系统session/source/PNG与auto10/2回读通过，零构建/安装/媒体。WDA PNG倒置，原生最终Home正常/Wi-Fi已看，不当坐标/字幕验收。自有host/Runner已停；旧清理助手误要求非本窗新Nastart也不存在的失败保留并修正所有权前提，未知新PID未停止，下轮媒体先核归属。18偏好/173输入/包/签名再核，28项开放。

2026-10-22 05:45：[Pad同包正常首页](../archive/handoffs/2026-10/2026-10-22-IPAD-CONFIGURED-RESTORE.md)现场身份/173输入/签名重核，原生安装分配RSD失败保留，既有USB配对Install明确Complete/lookup、18完整偏好保持。复用05:26包，无新构建/WDA重装；单owner原生RSD/DVT一次正常空参数启动，15秒NAS在线、30秒DSM/Homepage/JF在线，其他服务警告不当全健康。已应答停止本窗PID/原生缺席、采集结束/Home Wi-Fi已看；0媒体，WDA仍未ready/未交互，18用户暂缓、28项开放。

2026-10-22 05:35：[真实保存窗口](../archive/handoffs/2026-10/2026-10-22-TRACK-SAVE-MEMORY-WINDOW.md)复用05:26普通包，13/S03/JF一窗1 Play/0 PiP，外部同key从ASS5到PGS7，正常close/disappear均ready/无pending seek、提交且同锁内存match，最终外部entry时间与disappear完全一致。旧保存故障未复现或归因，不当修复；片头无cue、不计完整SUB/AUD/流畅度。36原轨道/其他偏好保持，仅一进度更新；App/自有采集/守卫已停、Home Wi-Fi已看，18暂缓、28项开放。

2026-10-22 05:29：[配置地址恢复](../archive/handoffs/2026-10/2026-10-22-CONFIGURED-ENDPOINT-RESTORE.md)自动恢复先并行检查已配置地址的无凭据API.Info，复用先完成的合法结果、取消其余GET，再串行POST；手动/单地址与不确定认证不重发保持。151项L0=150通过/1既有跳过/0失败、15预检；05:26正常包13保留数据安装并实见空环境NAS在线首页/我的无恢复提示，25偏好完全相同。一次约4.725秒在线采样非速度验收，Mac地址身份未绑定的TLS失败不定旧根因；0 Play/0 PiP，18暂缓、28项开放。

2026-10-22 02:46：[保存观测](../archive/handoffs/2026-10/2026-10-22-RESUME-SAVE-OBSERVATION.md)已接真实checkpoint/可选同锁内存回读/Debug强制边界安全字段；143项L0为142通过/1既有跳过/0失败，另11项既有resume/recording通过、15预检。02:35普通包仅13于02:38保留数据安装、25完整偏好一致；空环境启动DSM恢复timeout、最后AX缓存/DSM未连接，NAS在线首页与媒体保存窗未验，0 Play/0 PiP。记住地址的Mac无凭据探测TLS也未完成但未绑定实际keychain端点，不定根因/不改NAS。App/采集已停、偏好/Wi-Fi/包/当前session已核，Pad/18仍15:39历史、18暂缓，28项开放。

2026-10-22 01:31：[S01系统X关闭](../archive/handoffs/2026-10/2026-10-22-PIP-SYSTEM-CLOSE-S01.md)一窗1 Play/1 PiP/1 Close，13当前19:52普通包/空环境/S01原流/字幕Off。小窗消失、同owner停止/原流撤销、服务端接受stopped，重新激活回原详情，36原轨道和其他偏好一致；零新构建/安装。PiP3实际片头、10秒黑场未归因，仅接受关闭有限切片，完整PiP/音字幕不升P；自有流量/采集/守卫结束、Wi-Fi/当前session/包回读已核，18仍暂缓，28项开放。

2026-10-22离线补证：[轨道保存边界](../archive/handoffs/2026-10/2026-10-22-TRACK-SAVE-OFFLINE-BOUNDARY.md)确认旧失败窗seek完成后2.783秒才派发关闭，不能单独归为pending seek未完成；缺同进程保存门槛/内存entry快照，外部plist不等同内存提交。零新实现/设备/媒体/测试，不加等待或同步写盘、不改验收状态。

2026-10-22 01:20：[本地清单边界](../archive/handoffs/2026-10/2026-10-22-LOCAL-MEDIA-PLAYLIST-BOUNDARY.md)补三窗显式lab（零NAS媒体/新源码/构建/安装）：慢正文直连和代理均约20秒item失败，代理上游25秒完整但body发送失败；相同字节立即直连成功取两片、实际出画，支持清单完成时机边界，不等于候选根因或修复。两次零请求控制失败保留。正常空环境/NAS首页、全部偏好、Wi-Fi、最新包/当前session与零自有进程/端口残留已核；18继续暂缓、28项开放。下一步离线区分轨道内存提交与磁盘可见性，不再追加同条件媒体。

2026-10-21 20:08：[候选错误链诊断](../archive/handoffs/2026-10/2026-10-21-CANDIDATE-REQUEST-DIAGNOSTICS.md)仅补route内精确关联、AV/NSError快照与清单收/发计量，136项L0为135通过/1既有跳过/0失败、15预检；19:52正常包仅13保留数据覆盖并核实际首页/25偏好。两窗2 Play/0 PiP均在媒体清单未收齐、client header=false/body=0时失败，第二窗补到NSURLError/-1008→CoreMedia/-12884，仍无具体URI；不是播放修复，已停第三轮同条件媒体，改本地清单供给反例。Pad/18仍15:39历史包、18按用户约束暂缓，28项开放。

2026-10-21 19:49：[候选请求诊断](../archive/handoffs/2026-10/2026-10-21-CANDIDATE-REQUEST-DIAGNOSTICS.md)已接route内精确关联、AV失败快照和清单收/发分计；132项L0/1跳过/0失败、15预检，19:36正常包仅13保留数据覆盖/空环境首页NAS正常，25项偏好一致。一窗1 Play/0 PiP已正常退出：媒体清单仅上游437124/1529038bytes，client header=false/body=0，item失败后才撤route；errorLog为空/access URI缺失，未定位具体AV失败资源，不作播放修复或P。36原轨道/其他偏好及Home/Wi-Fi清理已核。Pad/18仍15:39历史包，18按用户安排暂缓，28项开放。

2026-10-21 19:09：[PiP往返与PGS候选失败](../archive/handoffs/2026-10/2026-10-21-PIP-FAST-INPUT-ROUNDTRIP.md)沿用15:39普通包，零源码/构建/安装。13/S03/JF的ASS系统暂停/继续/恢复全屏各一次实际效果与画面成立，只计有限功能切片；旧stale不归单纯延迟，系统X关闭/完整SUB/AUD等待验。PGS下一窗显控无按钮、零系统指令；进入PiP前AV/localHLS候选item失败/-1008、等待帧阶段27.376秒后结束且未提交，主KS原流后续仍缓冲；不归字幕或PiP，不重播同条件。 离线候选trace又绑定master清单完整873bytes/7.229秒，media清单仅上游收170692/1527158bytes、未重写/完整发送、未见分片请求，item失败后才撤route/-999；clientReadEnded仅对端写方向EOF，不证明接收停止。三窗2 Play/2 PiP，36原轨道/其他偏好、清理/Wi-Fi及19:05包/WDA回读已核。18已最新安装但用户选择稍后首页核验，不再切前台或催促，28项开放。

2026-10-21 18:39：[18晚间更新](../archive/handoffs/2026-10/2026-10-21-IPHONE18-EVENING-UPDATE.md)按用户已回家条件，现场无线身份/173输入/签名核完后，18:34 Complete/lookup及25项完整偏好逐值一致。已为15:39最新普通包，无新构建；空环境启动后实际其他用户App前台，首页/播放不计通过。新保存内部主登录约1.77秒/FileStation约1.18秒成功，非首页或性能验收；用户选择稍后验证、先其他工作，不再切前台或催促，28项开放。

2026-10-21 18:24后续：同批复用既有App session指定系统目标，已读真实PiP浮窗并按现场矩形显控；暂停尝试1返回stale、未确认效果，无继续/恢复，不算往返通过。八窗合计6 Play/3 PiP，最终显式PGS/36轨道/其他偏好、无App/Home无PiP/Wi-Fi/WDA设置回读已核；全部自有流量/守卫结束。先处理瞬态按钮输入，不再同路径重复媒体；详见[本批归档](../archive/handoffs/2026-10/2026-10-21-ASS-PIP-NATIVE.md)。

2026-10-21 18:10：[普通包ASS PiP实拍](../archive/handoffs/2026-10/2026-10-21-ASS-PIP-NATIVE.md)13/S03/JF空环境沿用15:39包，3/10/30秒实际系统小窗中英文字可读。系统session创建超时，零暂停/恢复，不当完整PiP通过；未显式选轨的恢复失败及两次零媒体导航菜单失败保留。等首页恢复/目标稳定后显式PGS7，真实起播与36书签原轨道已核，其他偏好一致；App/采集/守卫已停、Wi-Fi及WDA设置回读已核。零源码/构建/安装，Pad/18未操作，28项保持开放。

2026-10-21 16:49：[竖屏与ASS真片补证](../archive/handoffs/2026-10/2026-10-21-PORTRAIT-VISIBLE-PANEL.md)沿用15:39普通包，零源码/构建/安装；13设置目标稳定且完整可见后实际竖屏、35/45秒中英文字已看，早前过期/裁切目标失败保留。ASS切回PGS派发后书签仍旧ASS，已用正常PGS播放恢复36书签原轨道，保存不一致根因待查。五Play/零PiP（含失败与恢复），App/采集/守卫已停、偏好/原生Wi-Fi与各窗崩溃清单已核；不作完整SUB、PiP、字号配对或18原图通过，28项开放。

2026-10-21 15:49：[认证异常响应修复](../archive/handoffs/2026-10/2026-10-21-AUTH-AMBIGUOUS-RESPONSE.md)阻止成功却缺失/空白SID继续换版本发凭据，以及异常HTTP后的端点/LAN重登；明确版本不兼容和建连前失败回退保持。125项L0/1跳过/0失败、15预检，15:39普通Debug已保留数据更新13/Pad，实际空环境首页/目录与25/18完整偏好一致。Pad devicectl分配RSD失败保留，复用项目原生安装流程Complete/lookup后核验；无新WDA安装/封装。反例仅本地受控响应，不认定18旧timeout根因或连接性能通过。18离家暂停、28项仍开放。

2026-10-21 12:36：[NAS冷启动观察与提前发布](../archive/handoffs/2026-10/2026-10-21-NAS-COLDSTART-COMPARISON.md)已移除FileStation会话发布对可选LAN发现的依赖，保留operation/auth generation与取消校验、原快照/凭据顺序。121项L0/1跳过/0失败、15预检；12:26正常Debug已保留数据更新13/Pad，空环境首页/目录真实图及25/18完整偏好一致。13当前实时三类目录响应成功，同pair先发布、1886ms后LAN后发布，非整体提速验收。07:14包与DS One各一窗默认体验探路不足5配对，配置/缓存条件不齐，不报性能胜负；查询/角色/计时前置失败保留，无新播放P。18离家暂停仍05:31，慢POST来源/竖屏/完整PiP待验，28项开放。

2026-10-21 07:14批次：[NAS恢复与字号修复](../archive/handoffs/2026-10/2026-10-21-NAS-RECOVERY-CAPTION.md)已生成07:14普通Debug，173输入/签名/IPA核完，124项L0/1跳过/0失败、15预检。13/Pad保留数据更新并实见空环境首页/NAS在线，25/18完整偏好一致；13先恢复提示、5.53秒采样在线，不计NAS速度或DS One对照P。真片竖屏两次旋转效果未确认、已停两轮并保留失败/清理，字号仅计真实SwiftUI像素证据。18按用户明确要求离家暂不操作/更新，仍05:31包，等回家重新核包。POST超时来源、真实字幕/完整PiP/性能仍待验，28项开放。


2026-10-21 06:54：[18正常首页补核](../archive/handoffs/2026-10/2026-10-21-IPHONE18-NORMAL-HOME.md)已沿用最新05:31包，现场配对身份/源码/签名/哈希及空环境真实首页、25项完整偏好一致；未构建/重装。NAS未连接仅为实际首页状态，不归因旧HTTP502/API119/VPN。既有WDA实际安装有效标记但原生XCTest启动被系统拒绝，零UI会话/媒体；最终设备已解锁且其他用户App前台，保留现场。18竖屏/外置文字/PiP未新增P，28项开放不变，不重复催解锁或无依据重试。

2026-10-21当前：[普通Debug兼容HDR字幕](../archive/handoffs/2026-10/2026-10-21-PIP-PQ-NORMAL-DEBUG.md)已默认接受固定4K x420 PQ已检查基础层、正确静态编码、实测白点归一化和固定池自检，Release及不支持条件仍保护，不承诺杜比动态输出。14项L0正常通过，05:31包三设备数据保留覆盖；13/Pad空环境首页正常，Pad最新普通包PiP3/10中英PGS实际可见。13普通合成true不替代实际呈现：两稀疏图无cue、竖屏补测因JF搜索暂时失败/无唯一现有tile均零Play/PiP，停止无变化采集；后续资源库Get.APIError/HTTP502、首页NAS未连接，具体网关/服务根因未知，不定性119或VPN、不盲重登。18同包经原生RSD安装Complete/lookup，06:49已补空环境实际首页、25项完整偏好一致；NAS未连接原因未知，WDA实际安装有效标记但启动被系统拒绝，原片待可控空档。最终其他用户App前台保留，不再声称仍锁屏。自有媒体/Pad Runner已停、原Wi-Fi/偏好/零新增崩溃核实，28项仍开放。下一步外置文字、竖屏原片、暂停恢复控件定位和长稳证据，旧失败见[候选归档](../archive/handoffs/2026-10/2026-10-21-PIP-PQ-CANDIDATE.md)。

2026-10-20 23:06：[18字幕反馈修复](../archive/handoffs/2026-10/2026-10-20-IPHONE18-CAPTION-VIDEO-RECT.md)共用字幕从整屏底改为fit/fill实际视频矩形；4项实际文字/位图像素及几何最终Xcode正常通过。23:03普通Debug包已更新18，空环境首页/25项完整偏好一致，新包电影布局仍待真机回归。用户4K PQ外置文字cue实际被hdrPQPreserved跳过，HDR PiP未修；优先完整帧上下文/元数据/资源方案，不删保护或再扩展WDA。13也已更新/正常首页，Pad旧包，28项开放。

2026-10-20 22:47：[系统暂停实际诊断](../archive/handoffs/2026-10/2026-10-20-PIP-PAUSE-OBSERVATION.md)已接21:39普通包，13/18已保留数据更新，Pad仍16:16旧App。51项WDA/17项暂停单测双Python通过；Swift14断言13过/1跳过但两轮Xcode收尾挂起，不算完整测试通过。三次导航零媒体，真实暂停恢复未验。按用户要求停止扩展控制封装；[既有WDA与18更新](../archive/handoffs/2026-10/2026-10-20-WDA-REUSE-IPHONE18-UPDATE.md)两端系统UI核实，Pad随后Runner断连保持待查；18完整安装/正常首页/NAS正常及25项偏好一致。28项开放不变。

2026-10-20接续：[USB/session集成](../archive/handoffs/2026-10/2026-10-20-WDA-USB-SESSION-INTEGRATION.md)36项单测/8私有旧404集成通过；新助手接结构化传输及实时scene/UI验证，查询错误不触发容器点击。21:07按最新包闸门在13现有设置页只读实测成功，原SSID/原生Wi-Fi重新核实；无App/包/设置/播放变更，Pad未新测。真实PiP/暂停恢复仍未验；下一步新事件/同trace与plan的独立效果适配，不能用缓存偏好或零delta代替，28项开放。

2026-10-20离线接续：[查询/动作边界与硬件元数据](../archive/handoffs/2026-10/2026-10-20-WDA-QUERY-ACTION-BOUNDARY.md)新增共用模块17用例/旧404重放：仅stale查询有界重读，未知动作不重发；尚未接真机。Mac三组Main10硬件编解码36帧，PQ静态数据沿途同哈希，HLG Auto有逐帧RPU/None无，属性不支持也记录。只补Mac载体，不验iOS/DV输出或资源归属。未改App/16:16包或发设备指令；旧暂停恢复/Pad延迟画面失败保留，28项开放。

2026-10-20最新：[PiP帧归属修复](../archive/handoffs/2026-10/2026-10-20-PIP-FRAME-OWNERSHIP.md)已接实际工厂，active/完整plan UUID/弱owner先于cue/cache，KS/AV开始设身份、断开失效。10定向9通过/1模拟器PiP不可用跳过，15预检；16:16普通Debug一次构建，13/Pad均保留数据覆盖并核空环境首页。S01三媒体窗/13文件API119阻塞，基础四单元未全过；Pad/JF及13原流S19系统按钮回App，13延迟字幕变化可见，退出/控件工具失败均保留，不算完整PiP验收。13 PQ位图仍被保护跳过；共享IOSurface别名/移附件已否定token全局预算，未接产品。媒体及自有Pad Runner/守卫已停，原Wi-Fi/偏好/零新增崩溃核实；28项开放。会话离线复核已完成：同一新附加/已发布pair的snapshot2/browser6均119，否定仅browser旧会话；后续新pair成功、失效来源未知，不盲重登/重播或构建。

2026-10-20接续：[HDR字形/PGS与跨代次持有](../archive/handoffs/2026-10/2026-10-20-HDR-PIP-GLYPH-AND-LIFETIME.md)新增可复用Mac探针；CoreText/真实解码的生成PGS各8组，活跃对象RGBA与量化fixture一致。当前profile白已约203编码nit，重复乘2.03约410；两池各threshold4仍可被8个CMSampleBuffer持有199.1MB，单池不是全局预算。CLI精确cue起始边界缺帧保留未验；已冻结接线门槛，并补共享预留跟随CVBuffer的七类/十二代次寿命验证；Mac离屏层保持配额至flush后采样，iOS/PiP/共享surface仍未验，未改App/设备/媒体或移除HDR保护，28项开放。

2026-10-20后续：[HDR PiP离线池审计](../archive/handoffs/2026-10/2026-10-20-HDR-PIP-POOL-AUDIT.md)补8组PQ/HLG×全/视频范围×1080p/4K灰阶alpha与池压力，误差<0.009、threshold4拒绝第5个buffer且释放后恢复；4个4K目标约99.6MB。Mac峰值/首次准备不当iOS帧率或资源验收，实际字形/PGS/白亮度/元数据与池转换仍缺，未改App/移除HDR保护/新建设备窗口。

2026-10-20 14:33：[真实清单时长与蜂窝两窗](../archive/handoffs/2026-10/2026-10-20-REAL-MANIFEST-TIMING.md)完成。14:20普通Debug只增加TARGET/首EXTINF数值观测，7定向/32工具/15预检，13保留数据覆盖及空环境核实。当前S03两入口均TARGET5/首EXTINF4.004、首片单GET，h2等头2836/2506ms、正文441/522ms，各唯一编码任务；预算/字幕不同不作提速比。供给后ready与第二片重叠，ready→playing仅23/17ms，未支持盲改等待。原Wi-Fi实际图、24偏好/36轨道/零新增崩溃已核；Pad仍09:47旧包、18离家。准备链已核：JF一次439ms路径变更认证复核且不重协商，两入口大媒体清单仅下载一次；旧长等头可比性复核也完成：缺旧真实清单时长/输出归属或预算不同，当前成功不关闭旧故障，28项开放，不重跑fixture或无变化蜂窝窗。

2026-10-20本批：[真实代理消费者六窗及清单字段复核](../archive/handoffs/2026-10/2026-10-20-PROXY-LAB-CONSUMER.md)完成。13:50普通Debug只增显式lab PROXY/PREWARM与route清理，生产代理/普通入口不改；8定向0失败、15预检/5静态范围反例，13已保留数据覆盖/恢复空环境。AV经真实代理仍为延迟media单GET、master冷/预热双GET；时长布局可改变读结束边界，不是固定4秒超时，未证蜂窝提速。旧真实窗TARGET/首片EXTINF缺失，不能从hls_time4或平均片长回填；下一次同输出真实有界窗补观测，不重跑六窗。原Wi-Fi/24偏好/36原轨道/零新增崩溃已核，Pad仍09:47旧包、18离家不操作。

2026-10-20 13:12：[iOS本地消费者及旧蜂窝供给拆分](../archive/handoffs/2026-10/2026-10-20-IOS-LOCAL-HLS-CONSUMER.md)复用四窗、仅补一窗，无重建/安装。真实AV直连媒体清单延迟4.5秒单GET，master三窗双GET，纠正本地编码/尺寸仍双GET；不是认证代理/普通入口或蜂窝验收。旧蜂窝item ready与后续供给重叠、ready→playing仅23/26ms，不再归为纯AV等待。下一依赖为真实认证代理拓扑消费者证据；无新产品补丁，09:47包保持，13空环境/原Wi-Fi/偏好/零新增崩溃已核。

2026-10-20 停用结论：[单字节候选真机结果](../archive/handoffs/2026-10/2026-10-20-STARTUP-SEGMENT-PRIMER.md)13 S03蜂窝JF/文件内部9.657/6.224秒、stall1，确有206/1byte和同输出各单一编码任务，但未证明可靠收益；JF首片约4秒后客户端重发，随后旧发送EPIPE，非重复转码。两入口已恢复原清单预热调用，09:47普通停用包已覆盖13/Pad并核首页/Wi-Fi，7定向/30工具/15预检；此前09:06四窗仅候选历史。下一步手机受控请求边界，不能断言通用4秒超时；18离家不操作。

2026-10-20 当前候选：[共用单字节首片准备](../archive/handoffs/2026-10/2026-10-20-STARTUP-SEGMENT-PRIMER.md)已实现，仅蜂窝从头/完整同源VOD/真实首片0，route单次且独立5秒取消、异常Range/重定向/续播隔离；7项iOS/30项报告工具/15预检通过，09:06普通包已构建签名。13已覆盖并看空环境首页、S01 JF普通退出，其他回归接续；性能收益尚未验收。18离家仍06:48包，不挪用旧安装结论。

2026-10-20 蜂窝接续：[首片重叠收益边界](../archive/handoffs/2026-10/2026-10-20-STARTUP-OVERLAP-BOUNDARIES.md)离线复核当前绑定窗口：首片派发前JF/文件3.902/3.086秒，等头回调2.699/2.141秒；完整清单后才primer的排程重叠上限仅1.172/0.471秒，非实际提速。清单前缀方案还缺可信VOD/URI到达/取消及续播反例，不直接固化；首片后还在取后续片，不归为纯AV等待。未新增产品实现或真机P。

2026-10-20 最新接续：[重新连接与PiP专项](../archive/handoffs/2026-10/2026-10-20-RECONNECTED-PIP-ROUTES.md)完成当前06:48包13/Pad S01双入口各30秒及普通退出；Pad文件保留一次stall。13 S19/JF原流PiP已复现“字幕位图已到但HDR保护跳过”，Pad两个转码烧录窗口可见字幕，完整往返受原生恢复控件观测阻塞。10-bit合成仅离线原型、未改App；下一步HDR元数据/真机与蜂窝首片准备反例。18已USB更新后随用户离家；本批自有媒体/Pad临时Runner已停、Wi-Fi实际可见，28项仍开放。

2026-10-20最新：[输出关联诊断](../archive/handoffs/2026-10/2026-10-20-CLIENT-OUTPUT-CORRELATION.md)已修Params观测缺口，13 S03真实蜂窝双入口分别21/34请求精确对应唯一编码任务；首片等头2717/2199ms，内部推进8.583/6.909秒，预算/字幕不同不作提速比。5项iOS定向/28项报告工具/15预检及06:48普通Debug签名核验通过，13/Pad已覆盖，18也已[USB安装及正常首页验证](../archive/handoffs/2026-10/2026-10-20-IPHONE18-USB-INSTALL.md)。用户带18离家，后续仅13/Pad；所有蜂窝已停流并实际恢复原Wi-Fi。1字节首片准备仅协议可行性，未产品实现/性能验收，28项仍开放。

2026-10-20当前：[同片S19内网补窗](../archive/handoffs/2026-10/2026-10-20-S19-LAN-COMPARISON.md)双入口45秒原流KSPlayer，内部3.836/2.143秒、maxStall0，原Wi-Fi/轨道偏好/零新增崩溃已核；与蜂窝HLS不同输出分列，字幕内容仍待验。[分片时长对照](../archive/handoffs/2026-10/2026-10-20-SEGMENT-DURATION-COUNTEREXAMPLE.md)10次尝试/9个完成媒体窗/1个清单守卫失败已收尾：S03取齐4.004秒媒体，2秒片约1.96～1.98秒、4秒片约2.42～2.57秒，但S19的2秒完整清单声明5.67MB，触发工具3MiB上限且未取媒体，不盲改segment4/min1。旧蜂窝大清单单次0.582/0.709秒，不能解释全部起播等待；App已允许清单压缩协商；[初始零定位反例/主日志补证](../archive/handoffs/2026-10/2026-10-20-AV-ZERO-SEEK-AND-SERVER-LOG.md)未支持删除零定位或“重请求即重启编码”，客户端直接任务绑定仍缺，未做新产品修复/真机验收。19日22:20包不变，13/Pad已覆盖，18数据服务重置未发包；28项开放。早期日期保留历史状态。

2026-10-19 19:15接续：[18更新与有界回归](../archive/handoffs/2026-10/2026-10-19-INSTALL-AND-BOUNDED-PLAYBACK.md)：周期调度已删除，18最新同签名程序安装及数据/正常首页已核。13固定2Mbps PGS诊断6.391秒、首片等头2321ms，Off工具失败未配对；原Wi-Fi/空环境/轨道恢复，零新增崩溃。Pad正常JF内部起播3.705秒/文件5.526秒；文件静态预测触发后容量恢复仍提交，maxStall=1；既有Debug reserveOnly隔离窗已完成，结果与限制见交接。候选容量恢复撤回规则尚未实现；产品及17:16包不变，28项开放，不把诊断开关视为交付。

2026-10-19 18:21离线归属复核：[S03日志审计](../archive/handoffs/2026-10/2026-10-19-S03-CELLULAR-SESSION.md)确认4份服务端声明同一片源54,005,939,750bytes/相同ETag，但缺PlaySessionId/请求身份，不能回填客户端任务归属或冷启动耗时。下一步条件明确为既有Debug仅JF固定2Mbps、从头PGS/Off诊断（未执行、非产品优化），须先排除活动媒体任务；无新请求/构建/设备动作，28项开放。

2026-10-19 18:13实测：[S03蜂窝会话窗口](../archive/handoffs/2026-10/2026-10-19-S03-CELLULAR-SESSION.md)13双入口各从头45秒，内部起播JF7.821/文件6.741秒；首片均单GET等头2362/2628ms，旧15秒故障未本窗复现但未修复。JF4Mbps/PGS7、文件10Mbps/Off不作严格配对；33次只读会话补JF DeviceId/S03关联，文件未上报Playing不作无流判断。两轮已停流并核原网络/Wi-Fi；事后另项目活动任务报告Mac首片探针，不能排除重叠，不作干净性能环境。四份服务端日志未绑定归属，产品/17:16包未变，28项开放。

2026-10-19 17:49离线核对：[输入快照审计](../archive/handoffs/2026-10/2026-10-19-SEEK-INPUT-SNAPSHOT-AUDIT.md)确认两窗精确时长同为7165.01秒，差异在seek_started已提交且UI文字吻合，整数50%掩盖不同落点；尚未定位WDA/控件松手偏差。产品及17:16包未改、无新设备/媒体请求。严格seek配对继续受阻，从头PGS/Off首片调查独立推进，28项开放。

2026-10-19 18:24最新：[PGS/Off首片协议对照](../archive/handoffs/2026-10/2026-10-19-PGS-FIRST-SEGMENT-PROTOCOL.md)14窗已按独立会话收尾；Mac私网三次/条件约2.2秒，公网curl单窗/条件约2.44秒、连接后约2.21秒。公网Python慢值被IPv6顺序建连干扰（一次7.43秒ENETUNREACH后IPv4成功），不能重标旧iPhone复用h2的15秒等头。首片均相同H264852×480，非真机/字幕/听音验收；产品和17:16包不变，28项开放。

更新：2026-10-19。本文件是项目现状与阶段计划的统一入口；根目录 [PROGRESS](../../PROGRESS.md) 只保留短摘要，源码/包/设备接续见[当前交接](../handoffs/CURRENT-PLAYBACK-HANDOFF.md)。需求编号及逐项验收状态只维护在[播放任务总账](PLAYBACK_EXPERIENCE_PRIORITIES.md)，这里不另建编号或通过率。

## 当前处于什么阶段

项目处于功能开发和真机调试阶段。iOS/iPadOS 已有可安装的内部调试包及多轮真机证据；当前重心是大体积视频在真实蜂窝下的首帧、零速等待与快进回退。尚未达到完整播放矩阵、Release 迁移或发布验收条件，不以代码量、安装成功或局部播放成功估算整体完成百分比。

当前源码已加入静态预测恢复撤回与有界次数保护，19日22:20普通Debug包已完成S01四单元、Pad S03及13 S19双入口有界回归，L0共28项/15预检通过；仍无真实撤回事件，不验收收益。前批19:37包13真实蜂窝S03双入口/S19 JF已有界取证并恢复Wi-Fi，但未严格同码率/同字幕配对，不证明等待问题解决。S19首片首次读方向EOF不等于播放器完整关闭；等头/发送失败及重请求的因果仍需分层核实。更早Mac协议对照不能替代手机证据。精确深seek输入两候选仍否定，完整音字幕/逐帧与28项均未验收。

| 模块 | 已有实现或产物 | 当前验证边界与缺口 |
| --- | --- | --- |
| iPhone/iPad 应用主体 | SwiftUI 四主入口、DSM 连接、服务启动台、多种布局及中英文；文件、媒体库与任务/设置页面 | 不能把页面存在视为全部功能验收；登录恢复、海报/列表滚动、网页退出等仍有总账待验项 |
| DSM / 设备文件 | File Station 目录、认证媒体访问、断点及轨道偏好；当前 Debug 有同文件 Jellyfin 兼容回退 | 会话失效/目录恢复、大文件蜂窝、增长 TS、ISO 与多终端仍需相关专项证据 |
| Jellyfin | 登录、媒体库/详情、媒体源与轨道、原流/HLS、进度会话与播放控制 | 蜂窝等待及 seek、切轨响应与旧字幕残留、实际音频/字幕完整性未解决或未验收 |
| 播放主线 | Greenfield + KSPlayer 原流 / AVPlayer HLS，共用控件、实收速度/时间/电量/网络、候选预热与必要回退 | 当前调试迁移主要在 Debug；Release 默认迁移、旧代码删除、完整稳定性尚未完成；详见[技术路线](../architecture/VIDEO_PLAYBACK_PIPELINE.md) |
| Apple TV | [原生TV](../../tvos/README.md)已有DSM/JF双入口、设备概览/分页文件/系统文件播放断点及JF浏览搜索播放；真实TV18.2已签名覆盖/普通新入口实图，14逻辑+1UI通过 | DSM真实闭环及桌面图标效果待验；按[功能对照](APPLE-TV-FUNCTION-PARITY.md)尽量与手机一致，服务/任务/完整音字幕/兼容/HDR等继续迁移 |
| NAS Agent | 第 1–6 件已由 Muse 验收。第 7 件的 0.4.0 自动证书和 HTTPS 已通过本机验证。 [本批交接](../archive/handoffs/2026-11/CODEX-2026-11-24-AGENT-PIECE-07-AUTO-CERT.md) | Muse 发布 0.4.0，独立复跑 HTTPS 和证书诊断，并完成 iPhone 13 重新配对验收。 |
| NAS Agent 0.5.0 | Muse 已验收现有镜像的旧 token 迁移、双机配对和重启轮换。 [真机验收](../archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-28-AGENT-050-ACCEPTANCE.md) | 配对展示源码已追加。包含新展示功能的容器及真机待复验。 |
| 同步/云/网站 | 双设备 mock 验收套件通过，涵盖按域同步、v1 迁移、任务删除、电视可见性往返和状态。第 3、4 件已由 Muse 通过本地真机验收。后续范围见 [Cloud](../../cloud/README.md) 与[网站](../../website/README.md) | 第 5 件待 Muse 复跑。生产 schema 和真实跨端同步仍待环境就绪。 |
| 项目文档与工具 | 按主题分类、月度证据归档、当前接续入口、阶段分析/设备安装/路径检查工具 | 本批新增持续维护的技术路线与本状态页，更新真机矩阵；工具通过不能替代 App 真机验收 |

## 当前核心问题与已经知道的边界

2026-10-26最新只读库边界：三机匿名自有夹具建库/已有NFO展示/本机移除成立，13/Pad取消有证据，TV取消自动化仍未验收。Pad安装阻塞已解除、原因未知，18仍离线。电视索引是可重建缓存、连接小目录持久保存，真实系统清理/压力未测；全扫描非增量，SMB/在线provider/海报和独立库播放仍未实现。

以下为任务总账的当前解读，具体编号状态仍以总账为准。历史通过不自动继承到最新包，失败不会被之后的单次成功抵消。

| 问题 | 现有证据与仍未知的部分 | 后续处理方向 |
| --- | --- | --- |
| 蜂窝大文件点击、起播及持续零速 | 旧JF候选两次certificateOverrideEnabled拒绝、45秒未进页；此前两窗483/184ms成功保留；新窗口499ms拒绝、等6.785秒重做后530ms成功，仍非整体首帧/seek已优化。用户确认内网较流畅；此前 S19 四窗对照中 LAN 走 KS 原流、蜂窝自动 HLS，非纯同路线带宽实验；页面、首正文、解码和屏幕首帧需分开 | 清单编码计量已补：新两窗实际接收2.55～2.79MB，重复准备会再传一份；S03原始首片15.392秒等头及同child三次请求优先：先fixture核重复/取消，再同会话辨析PGS烧录冷启动；保持字幕/输出/缓存对照，不能直接猜合并请求或调缓冲 |
| 远距离快进回退 | 相同 S19 目标点的内部恢复：文件 LAN/蜂窝约 2.608/10.784 秒，Jellyfin 约 2.811/6.007 秒；每条件仅一窗、缓存未知，非正式验收；后续按trace核实蜂窝HLS预算20/4Mbps、字幕Off/8-Encode亦不同 | 先区分首次兼容与继续降档的上限语义，固定实际轨道/输出再做同条件；重点查首字节、供给、解码和储备，报告失败与分布 |
| 换流短暂 playing 后停住 | 延后恢复 AV automatic waiting 的新实验在两个蜂窝入口持续暂停；已精确撤回，恢复包能继续推进但仍有缓冲 | 保留接受的等待策略，不重试已否定参数；推进候选准备/对齐/供给边界观测 |
| 音轨、字幕与布局 | 已有本地位图字幕/seek 代次等保护，仍有 Jellyfin 深 seek 后旧 cue 观察；菜单文字偏移、字幕底部位置与完整音频输出仍需当前包实际画面/听音核对 | S03 ASS/无损音轨、S19 PGS 深 seek，控件显隐/横竖屏/暂停组合；字幕清除与新内容出现分别计时 |
| 稳定性、内存、PiP 与输出 | 局部窗口没有新增崩溃不证明长时间稳定；完整帧时间、HDR/DV/Atmos 输出及 PiP 往返仍有缺口 | 对受影响格式与操作做代表集，再做里程碑完整矩阵；检测编码不等于实际输出 |
| 竞品比较 | 既有取证及工具恢复记录存在，尚无合格受控配对可输出速度排名 | 按[竞品矩阵](../testing/COMPETITOR-DEVICE-MATRIX.md)统一首帧/seek/听音边界和条件，失败也纳入 |
| Apple TV 功能迁移 | 24日真实开发服务/签名安装/普通新入口已核；旧图标占位和JF单入口已补实现，完整移动功能仍有差距 | 先DSM真实闭环/桌面图标，按功能对照迁移服务/任务/兼容播放；未写功能不能直接归为平台不支持 |

最新分段证据及失败/撤回记录见[2026-10-19 交接](../archive/handoffs/2026-10/2026-10-19-PREPARED-HANDOFF-WAITING.md)。目前没有证据将蜂窝问题单独归因于运营商、NAS 转码或某一个播放器参数。

此前13实测：S19蜂窝两入口深seek内部恢复7.931/6.163秒；请求约2.4ms发出，首正文2.941/3.261秒，首片完成后仍3.054/1.870秒。文件20Mbps/字幕Off、JF本窗10Mbps/8-Encode，不是严格同档同字幕；本轮Wi-Fi文件失败且目标不同，保留失败不替代先前流畅窗口。未修复/验收，见[本批证据](../archive/handoffs/2026-10/2026-10-19-CELLULAR-LINK-ASSESSMENT.md)。

自动接续已实际衔接[双入口协商离线复核](../archive/handoffs/2026-10/2026-10-19-AUTO-CONTINUE-AND-ENTRY-NEGOTIATION.md)，确认输出/字幕条件差异，尚未实施或验收新的App修复。

## 安装与设备现场

2026-10-24 14:28当前：TV14:15新DSM包已覆盖/普通入口实图；13本批再覆盖且普通首页/S01-JF有限回归、新Pad源包/安装身份核过且S01-JF有限回归。18有线已成功但域名实际会话未修、用户暂缓。下述13:40为上一阶段现场。

2026-10-24 13:40：新iPad11/A16/26.6已现场启用开发者模式，12:23普通Debug目标包/profile至10-31已首次安装、WDA16.15.3安装并实际控制、用户NAS登录与S01文件回归完成有限证据；13同源码10:57完整29库包于12:50覆盖并核正常首页与偏好。新Pad28库变体不当iOS16兼容包、不含18授权；18沿兼容10:57包/profile至10-25 06:23:57本地现场重核。18无线实时身份恢复，但容器/开发服务协议断开，用户解锁后备份仍失败，0上传安装启动；固定域名策略尚未实际启用，配置未改。详[当前批](../archive/handoffs/2026-10/2026-10-24-IPAD11-ONBOARDING.md)。

下一轮仍逐台核源码/签名/自身回执与实际普通启动；28项未整体验收。旧Pad9历史76格与新Pad38格独立，不继承旧设备/旧构建的通过或竞品条件。

## 后续计划及推进门槛

2026-10-26只读网络库支线按最新授权接续：Pad已恢复安装，三机建库/已有NFO识别/移除及手机、Pad取消切片已成立；TV取消先补可靠原生焦点/事件测试边界，不重放两轮脚本失败。继续合法在线provider契约与本地纠错，随后海报及SMB只读适配。provider需合法凭据及来源标注，SMB需只读权限/库许可审计；没有依赖就绪及实际证据前，不标完整刮削、播放或跨端同步完成。原播放计划继续保持，具体顺序依据[当前交接](../handoffs/CURRENT-PLAYBACK-HANDOFF.md)。

| 顺序 | 工作与交付物 | 进入下一步的条件 |
| --- | --- | --- |
| 1. 完成蜂窝等待的分段定位 | 复用现有 S19 四窗，按请求身份对应首片/后续片到解码储备；区分服务端生成、上游等待、客户端准备，标明缺失绑定 | 得到有证据的具体假设及确定性反例；证据不足则补最小观测，不先改超时/缓冲参数 |
| 2. 做最小共用修复与定向回归 | 同批更新技术路线；L0 后核最新包，S01 四单元、受影响格式及 S03/S19 双入口真实蜂窝/内网对照 | 原失败场景恢复且没有相关退化；每条件至少三次探索性重复，缓存未知不做严格性能聚合 |
| 3. 补体验与稳定性证据 | 屏幕首帧、深 seek 新画面、旧字幕清除/新 cue、真实听音；30 秒初测后选择代表路线十分钟，记录储备/卡顿/资源 | 不用时钟或 playing 代替实际画面/声音；当前性能预算先固定，保留失败和超时 |
| 4. 覆盖其余开放目标 | 按总账顺序补 PiP、字幕控制、剧集/章节、片头片尾、投屏和杜比输出；UX 非阻塞事项可独立推进 | 每项有对应真机证据；手动清晰度入口仍暂缓，不能因入口隐藏记通过 |
| 5. Apple TV（用户当前重点） | 已具备真实签名安装/启动；先DSM文件及JF闭环，按功能对照补设备/服务/任务/兼容播放/音字幕 | 每批独立核源包与实际遥控/首帧/seek/退出/续播；手机结果不代替TV |
| 6. 发布与主线收尾 | Release 默认迁移、旧代码/依赖引用审计及清理、正式 L3/19×4 与独立专项、签名/发布流程 | 已知阻塞问题关闭、Release 本身验证充分；内部 Debug 成功不构成发布门槛完成 |

上述为依赖顺序，不是未经基线支持的完成日期承诺。当前最高优先级仍是蜂窝双入口大文件，不用文档整理或电视支线替代这一目标。

## 环境约束

2026-10-19实测更新：用户希望独立验证当前13是否属于弱蜂窝，不能仅据主观描述定性。已在Wi-Fi原生关闭、状态栏4G下完成手机端浏览器有限下载：自家公网3×8MiB整体约38.4～43.8Mbps、正文43.3～49.3Mbps；独立源3×2MiB整体20.5～32.4Mbps。当前短窗不支持“蜂窝一直低速”结论，不能证明强无线或稳定82Mbps原画。FieldTest只有Connecting，RSRP/RSRQ/SINR未知；弱信号仍为用户报告、未被定量证实。早期Wi-Fi低速与后续公网Wi-Fi恢复也需保留，不将不同时段当严格受控网络性能配对。原始证据在当前接续私有指针，三窗已普通收尾、原Wi-Fi已连接核实，详见[独立链路评估](../archive/handoffs/2026-10/2026-10-19-CELLULAR-LINK-ASSESSMENT.md)。

DSM 重启排查暂缓；用户为自组 DSM，禁止擅自更新 DSM、引导、驱动、套件或电视系统。测试串行，不改 NAS/VPN 基础设施、不人工限速或并发大片压测。iPhone 13 新 SIM 流量已获准用于真实蜂窝调试，旧少流量闸门不再阻止授权测试，但窗口有界、记录字节、异常立即收尾。用户明确要求每轮蜂窝结束/失败/超时/打断均先停止自有播放下载，自动恢复原Wi-Fi并现场核实已连接，再离线分析或结束；规则已更新，用户已取消并删除周期heartbeat。iPad 按实际硬件记录，热点不标为内置蜂窝。

## 持续更新规则

每批开发开始先读 PROGRESS 和当前交接；获得新实现、测试结果、失败、回退、安装结果、用户约束或计划变化时，同批更新受影响文档：

1. 本页更新模块进度、主要问题和后续依赖顺序，不复制全量日志。
2. 技术路线同步实际接受的实现；测试矩阵同步风险覆盖与计时边界，不覆盖历史失败。
3. 需求编号状态只改任务总账，有验收证据才升级；安装、规则测试或单窗不能关闭整项。
4. 当前交接保存现场与精确下一步，PROGRESS 保留短摘要；详细批次放月度归档，结果放月度结果目录。
5. 写入日期及依据链接，检查文档路径。纯文档整理标明未新增真机验证，不制造进度提升。

“同步更新”指伴随正在执行的工作和新证据及时落盘。用户于2026-10-19授权阶段间在当前执行内直接接续，同时已经明确取消并删除15分钟`nastart` heartbeat；不新建周期任务，不声称回合结束后仍在后台工作。每次读最新现场、防止重复采集；支线受阻保存现场后推进独立工作，同一阻塞不反复催促。用户暂停优先；自动接续不绕过设备核包、系统权限和禁止操作。

长期产品设想仍见[初始总计划](NASTART_MASTER_PLAN.md)，其中早期架构和时间估算不是当前完成度。
