# 媒体节头／主题预览／连续画布收口真机抽检报告（2026-12-17）

- 日期：2026-12-17 03:03–04:41 CST
- 验收对象：`GEMINI-2026-12-16-MEDIA-HEADERS-THEME-PREVIEW-AA-CLOSEOUT.md`（本批：`LaunchpadMediaLibraryViews` 4 节头与 `connect.section.account` 统一 `NastartSectionHeader40`、正式主题预览与媒体概览副标题升级 `DeviceInformationStyle.note`、`ThirdPartyAcknowledgementsView` 防回退断言、iPad 横屏大字号连接表单避让）及前批 `GEMINI-2026-12-16-JELLYFIN-CONTINUOUS-CANVAS-AND-IPHONE18-SYNC.md`、`GEMINI-2026-12-16-CONTINUOUS-CANVAS-AND-IPAD-CONNECT-CLOSEOUT.md`（Jellyfin 连续画布、连接/许可/文件连续画布与 iPad 横屏大字号错误横幅修复）。已通过的三主题首页与 `(e)` 五页量测未重跑。
- 证据根：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-17-media-headers/{iphone13,iphone18,ipad,appletv}/`，截图配同名 AX XML。

## 构建与签名

- 构建时间：2026-12-17 03:03:16–03:04:45 CST（GUI Terminal 签名构建），Xcode 27.2，工作树 HEAD `840cbbfa`，构建时源码指纹（`git diff -- ios tvos`）`a59f79f57685390cfeac6f08b08a88c962ca50a0b9d8ca3a5394e3d2d3dc315b`，构建全程无源码编辑介入。
- iOS Debug：BUILD SUCCEEDED，主程序 SHA-256 `a3d307e053731eb81d2ecdacc6ab8ca0148f04d00e1b6abff32afac41a22b801`（164,474,800 字节），ZIP（`zip -qry` 流式）`a8d7fb212d306b3f29267bfe2421454306bde8a2694828e23a96154f6c6e03f6`，`codesign --verify --deep --strict` 通过；描述文件 `b3ec9d48` 至 2026-12-20 10:03 CST。
- tvOS Debug：BUILD SUCCEEDED，stub `e25401c999d67e171a1afc26d85d901b63e51eb4dc6d7f203dcf52ce351694a4`、dylib `2268d4801f5220c1e88ea996bdb0cdd156684f8f594dc65133f4ce6143947fcf`，ZIP `dff1467e1346cb961cb42628b335bbf05debbbe7bf3b0491956dc20b5f584d67`，codesign 通过；描述文件 `a6920b78` 至 2026-12-20 10:03 CST。

## 逐台保数据签装（四台安装与偏好均通过）

| 设备 | 系统/连接 | 安装方式 | 偏好结论 | 备注 |
|---|---|---|---|---|
| iPhone 13 `00008110-001E543122E0401E` | iOS 16.3.1，USB | ios-deploy | 48→48 键，仅 `diagnostics.entries.v1` 变化，非运行时键 0 改动 | devicectl 对该机报 not found（CoreDevice 未配对），偏好导出/强退启动改用 ios-deploy/WDA 等价完成 |
| iPad A16 `00008120-000865400C920032` | iPadOS 27.2.1，USB | devicectl | 40→40 键，非运行时键 0 改动；终局仅 SK 时间戳/diagnostics/sync 运行时键 | host 局域网口径不变，表单改动未保存 |
| iPhone 18 Pro Max `00008160-001468D401A0000A` | iOS 27.3，网络 | devicectl | 42 键前后 SHA 一致，0 改动 | 冷启动被锁屏拒绝（`Locked: Unable to launch`），WDA 初始化失败，UI 采集待解锁窗口 |
| Apple TV 4K `00008110-000235903E99801E` | tvOS 27.2，connected | devicectl | 22 键前后 SHA 一致，0 改动（Bundle ID `com.changliwen.nastart.tv`） | 拉起被系统休眠拒绝（`System is asleep`），待遥控器窗口 |

四台均未卸载、未清凭据、未动配对状态与证书策略；DSM host（13/18 域名+端口、iPad 局域网）逐项确认未变。

## (a) 主题预览对比度（13 与 iPad：全部达标）

采样法：AX 帧内直方图主背景色与字形主色，WCAG 相对亮度公式；门槛正文 4.5:1、大字 3:1。

| 项目 | 13 浅 | 13 深 | iPad 浅 | iPad 深 |
|---|---|---|---|---|
| 预览描述文案 | 7.16 | 11.32 | 7.16 | 11.32 |
| 预览标题 | 19.92 | 18.71 | 19.92 | 18.71 |
| 示例副标题 | 7.54（流光 7.06） | 8.94（流光 8.24） | 7.54（流光 7.10） | 8.94（流光 8.33） |
| 流光 Plus 徽章/文字 | 7.16 | 11.32 | 7.16 | 11.32 |
| 栈列「正在使用」 | 7.16 | 11.32 | 7.16 | 11.32 |
| 应用按钮 | 15.64 | 16.99 | — | — |
| 列表 Plus 徽章 | 16.48 | 16.99 | 16.48 | 16.99 |
| 列表「正在使用」（强调色） | 4.99（边缘过线） | — | 4.99 | 6.94 |

- 正式主题预览页（`LaunchpadThemePreviewScreen`）Plus 徽章、描述、状态文字均 ≥7.06，**无 `.secondary` 低对比、无断层**，本批 `DeviceInformationStyle.note` 升级在预览页生效。
- `commandPreviewMeter`：两机预览 AX 均无此元素。iPad 侧源码核查：`MineView.swift:905` 该函数与 `previewMetric` 无调用点（已被 `unifiedPreview` 取代），`LaunchpadThemePreviewArtwork(expanded:)` 无实例化，属死代码，建议清理或补入口。真实指标面（启动台「连接详情」DS918+）13 在流光深色量测：CPU/内存/硬盘标签 10.34–10.61、数值 6.20–6.26、「状态」节头 6.60，可读性达标（`shot13_launchpad_resources_expanded_dark`）。
- 证据：13 `shot13_theme_preview_*`（47 组截图+XML）；iPad `theme_list_light/dark`、`theme_preview_clean|stack|glass_light|dark`。

## (b) 媒体概览卡片副标题（异常：浅色双机未达 AA，深色位置相关）

页面「存储与媒体」。副标题对比度：

| 副标题 | 13 浅 | 13 深 | iPad 浅 | iPad 深 |
|---|---|---|---|---|
| 目录统计副标题（多行） | 3.79–3.86 | 3.64–3.94 | 4.00 | 5.20 |
| 音频直通/转码副标题 | 3.18 | 4.22 | 3.47 | 5.93 |
| 「媒体库」节头 | 3.15 | 4.94 | 3.33 | 5.96 |
| 卡片标题 | 17.43 | — | 17.01 | 17.01 |

- **浅色两机全部副标题 <4.5:1**（13 邻近背景复核区间 3.66–3.91； iPad 核心像素法复核 fg(127,127,127) 非抗锯齿误采）。深色 13 为 3.64–4.22（流光玻璃中明度区底 ~RGB(88,56,79)），iPad 采样位为 5.20——深色达标与否随渐变位置变化。
- 根因（iPad 源码证据）：该页行组件为 NetworkMedia 包 `NetworkActionLabel`（`LibraryViews.swift:561-562`），副标题用 `Color.secondary`/`.secondary`，**未用 `DeviceInformationStyle.note`**（note 浅色平面底实测 7.54）。本批交接宣称 `MediaOverviewTile` 副标题已升级 note，但实际渲染行走 `NetworkActionLabel`，升级未覆盖该组件；且 `.secondary` 落在流光玻璃渐变中明度区时对比度被进一步吃掉（同一字色在预览平面底 7.16/11.32、Jellyfin 主页顶段玻璃 5.75–5.97）。
- 复现：流光浅/深 → 启动台 → 存储与媒体。证据：13 `shot13_media_overview_glass_light/dark`，iPad `media_overview_light/dark`。AX 摘录：`StaticText '2,304 个视频文件' frame=(80,451,144,22)`（13）。
- 修复方向：`NetworkActionLabel` 副标题改 `DeviceInformationStyle.note`（或更强），并以玻璃渐变最不利位置复核 ≥4.5。

## (c) Jellyfin 与媒体节头

两机 Jellyfin 均已登录（全程未登录/登出、未播放、未动断点）。Jellyfin 无音乐库，音乐专辑 13 经 Audio Station、iPad 经 Navidrome 验证。

- **连续顶栏：通过。** 13 主页纵剖面（x≈30pt）浅色 RGB(230,229,249)→(238,227,236) 平滑、x=30 全列 0 行纯白，深色 RGB(35,41,91)→(52,42,81) 平滑； iPad 三列纵剖面（x=100/410/700pt）平滑渐变，导航栏边界无硬接缝。片库网格、搜索页顶栏均连续（13 搜索「功夫」命中 1 条，搜索框带 RGB(219,217,231) 与顶栏连续）。
- **片架计数与元数据：主页达标、网格小字未达 AA 正文。** 计数标签 13 为 5.75–7.04、iPad 为 5.72–5.80，「资源库已连接」副标题 5.97–7.92，片架节头 16.3–16.5。网格年份副标题 iPad fg(133,125,130) **3.15**（仅过大字）；Navidrome 分类计数 3.24、专辑歌手小字 3.11、「曲目（10）」节头 3.06（大字口径）；13 Audio Station 专辑曲名 17.09、歌手 6.14–6.27、曲号 6.15 达标，但**强调色文字 FLAC 标签与「播放全部」浅色仅 2.58–2.60（大字 3:1 亦不过）、深色 3.24–3.30**。与 (b) 同源：强调/次级令牌对流光玻璃底对比度不足（异常 A2）。
- **收藏空状态**：两机正文实测主色黑字 16.16–16.26，可读性无碍，与其余次级文案样式不一致（登记，A7）。
- **搜索页无 BackButton**（iPad AX 仅侧栏 toggle，边缘右滑返回已验证可用；13 搜索页正常）。
- **节头量测**：
  - `media.service.entry` / `media.library.sections`：iPad 经 Radarr/Sonarr 服务详情→「媒体资源库」→回退库定位。「服务入口」AX frame 788×69、「资源库」788×68，字形高 19pt、字形顶距 frame 顶 30pt，两节头一致；左侧文字对比度 6.00/5.94。对照服务详情「操作」69/「连接」68。源码 `NastartSectionHeader40` 非首节 minHeight 40 + bottom 4，AX 68–69 含列表节间距，属一致表现。
  - `media.item.info` / `media.item.actions`：两机均无直接 AX 标识量测。13 条目详情（Jellyfin《百变星君》+ SMB 同名条目）信息区为无节头文案的元数据行、动作区为播放按钮行（h58）；可量节头简介/演职人员/相似作品/链接文本帧高 32pt、左缘 x=18 对齐、pitch 43pt（与 40 容器+3 间距相容），「文件信息」折叠行恰 40pt。iPad 回退片架为空（Radarr/Sonarr 无条目），`MediaItemDetailView` 无可点条目，已以 Jellyfin 详情节头数值替代（简介/演职人员 h32，14.71/17.14）。登记：条目 info/actions 节头待有回退条目时补测。
  - **候选偏差**：13 概览页「媒体库」节头 frame=(16,213,358,**35**)、到首卡 pitch 亦 35；Jellyfin 主页片架节头同为 35pt 文本帧（pitch 46）。若概览「媒体库」应为 `NastartSectionHeader40`，则短 5pt（A5）。DS918+ 页「状态/容量」节头为 69pt 全宽帧（另一组件，与 iPad 68–69 口径一致）。

## (d) iPad 横屏 AXL（通过，含 3 项异常见汇总）

系统大字号开关=1、滑杆 100%（探针服务行 130–131pt 验证生效），横屏 1180×820。

- **连接表单（修复连接入口，只查看未保存）**：空主机提交仅出字段校验 `connect.validation.host`（528×127），不产生内联横幅；填明显无效主机提交后出横幅 `connect.inline.error`，**frame 高 150pt**（316,501,580×150）= 可滚动正文区上限 92（正文需 256pt，内部滚动 0%→11% 验证可滚）+ 间距 6 + 重试按钮 52。非贪婪占高（旧 132pt 贪婪行为已消除，源码 `inlineErrorScrollableBody(maxHeight: 92)`）。横幅正文对比度 19.92、重试按钮 4.74。表单滚动至 100%：账号区/密码区/高级选项/末行脚注（bottom 470 < 横幅顶 501）可达不被底部栏遮挡；提交按钮 `connect.form.submit`（548×64）始终在底部 inset 内可达。
- **节头帧高（AXL）**：首节「查找 NAS」h59（字形顶偏 8、字形高 40）；「NAS 地址」h83、「登录信息」（`connect.section.account`）h83（顶偏 20、字形高 39.5–40）。字形高与左内边距一致，非首节 +24 为列表节间距；节头对比度 7.16、字段标签 19.92。AXL 下字形本身 40pt、容器随之增长，属预期。已取消关闭未保存，终局 host 未变。
- **媒体条目详情**（Jellyfin《指环王1》）：节头简介 h66/演职人员 h67/相似作品 h66/链接 h66–67 一致；元信息日期两行 h117、演职人员姓名两行 h103/154 无裁切叠压；滚动 100% 末行「文件信息」完整可见，展开后各行可达。
- **第三方许可**：列表节头「Swift 软件包」h83、行 h206，note 说明文字 7.54、节头 7.16、标题 16.48；详情（FFmpegKit GPL 全文）行距规整、采样 13.01，可滚动至文末、返回可达。异常见 A3/A4（AX 快照超时、横屏默认字号无返回按钮）。
- **文件详情**（`home/Nastart-Lyrics-Test/内嵌样本.flac`，未播放）：「操作」节头 h83（顶偏 20.5、字形高 40，与连接表单节头一致），路径副标题 note 两行 h117 对比度 7.54，操作行 h88，滚动 100% 末行可达。
- **恢复核对**：大字号开关按名精确匹配置 0（回读 value=0，飞行模式 value=0 未触碰），探针回 60–61pt，转回竖屏，栈列+跟随系统，停启动台根。

## (e) 电视与 18、现场项准备

- **Apple TV**：保数据安装成功（seq 2904，0.1.0/1），偏好 22 键 0 改动；拉起被系统休眠拒绝（`System is asleep - foreground app launch forbidden`）。未配对、未导航、未用 HID 唤醒；登记待遥控器窗口（`TV_PENDING_REMOTE.txt`）。
- **iPhone 18**：安装成功（seq 2480），偏好 42 键前后 SHA 一致；冷启动被锁屏拒绝（`Locked: Unable to launch`），WDA 重试一次仍 `initializationForUITestingDidFailWithError` 后 90s 超时（`wda_keepalive_full_retry.log`）。主题预览/Jellyfin 顶栏/字形抽检登记待解锁窗口（`UI_PENDING_UNLOCK.txt`）；偏好终局为流光+跟随系统（从未改动），UI 终态（强退重开→采集→切回流光→停启动台根）待解锁补做。App 未成功拉起，冷启动后运行时行为仍待解锁窗口验证。
- **AirPlay 接收端（只读）**：MacBook Air 同时广播 `_airplay._tcp` 与 `_raop._tcp`（lookup 可达 :7000，model=Mac17,3、acl=0），ControlCenter 监听 *:7000 与 *:5000，`AirPlayXPCHelper`/`AirPlayUIAgent` 在跑——**接收端处于可接收状态**。13 侧 AirPlay 路由列表不可达（播放器设置/设备页/专辑详情 AX 均无入口，路由列表应在实际播放界面内，本批约束不进播放），MacBook 是否出现在路由列表不可见；实声三轮对照待用户在场。
- **手势返回（13）**：W3C 合成滑动两次未触发；WDA `dragfromtoforduration`（2,420)→(260,420) 0.6s 后电影片库成功返回主页，Back 按钮行为一致。结论：交互式返回有效，先前失败为合成手势参数问题；真机手指实感待用户。
- **侧栏回归（iPad）**：横屏收起（内容区 x50 w1080）/展开（x305 w859）各一次，页面状态保留，切区再回各区栈保留，正常。

## 异常汇总（转回代码侧）

- **A1 媒体概览副标题对比度未达 AA**（双机浅色 3.33–4.00；13 深色 3.64–4.22，iPad 深色采样位 5.20）。复现：流光 → 存储与媒体。证据：13 `shot13_media_overview_glass_light/dark`，iPad `media_overview_light/dark`。根因：行组件 `NetworkActionLabel`（`LibraryViews.swift:561-562`）副标题用 `.secondary` 未用 `DeviceInformationStyle.note`，且玻璃渐变中明度区进一步吃对比度。修复方向：该组件副标题改 note 或更强，并以玻璃最不利位置复核 ≥4.5。
- **A2 强调/次级小字对流光玻璃对比度不足**：13 Audio Station 专辑 FLAC 标签/「播放全部」浅 2.58–2.60（大字 3:1 亦不过）、深 3.24–3.30（`shot13_audiostation_album_detail(_dark)`）；iPad Jellyfin 网格年份副标题 3.15、Navidrome 计数 3.24/歌手小字 3.11/「曲目」节头 3.06；主题列表「正在使用」强调色 4.99 边缘过线。修复方向：强调文字令牌需玻璃感知对比度（浅玻璃加深/深玻璃提亮）或加衬底。
- **A3 主题画廊 UI 冻结（iPad，2 次复现）**：应用流光并经侧栏多区导航后回主题列表，卡片点击/BackButton/坐标点按/边缘滑动/滚动均无响应，连续截图字节相同，侧栏切换仍可用；横屏 AXL 下「我的」栈停主题列表时再次复现。两次均强退重开恢复、数据完好。证据：`axl_mine_back1/2`、`axl_mine_edge_back`、`axl_mine_scroll_test`。疑似主题切换+多区导航后导航栈冻结，待代码侧复现修复。
- **A4 许可详情 AX 快照超时（iPad）**：FFmpegKit GPL 全文单 Text 页，WDA `/source` 与 `/screenshot` 多次 60s 超时、会话失效，新会话 source 仍超时、screenshot 86s 才回。疑似大文本 AX 快照生成阻塞，VoiceOver 在该页亦会受影响。证据：`axl_license_detail_ffmpeg.png`（无同名 xml，source 超时所致）。修复方向：长文本分块/虚拟化。
- **A5 许可列表横屏默认字号无返回按钮（iPad）**：导航栏仅标题，AX 无 BackButton/chevron，边缘滑动与侧栏重点击均不回退；AXL 下有 `chevron.backward`，竖屏正常。此状态只能经侧栏切区离开。待代码侧补横屏返回 affordance。
- **A6 节头候选偏差与未量测项**：13 概览「媒体库」节头 35pt/pitch 35（若应为 SectionHeader40 则短 5pt，证据各页 XML 帧值）；`media.item.info/actions` 两机无直接 AX 标识量测（13 量到等价结构：节头文本帧 32pt/pitch 43、「文件信息」40pt； iPad 回退片架为空无条目可达），待有回退条目时补测。Jellyfin 搜索页无 BackButton（边缘右滑可用，iPad）。
- **A7 样式不一致（非可读性）**：收藏空状态正文用主色黑字 16.16–16.26，与其余次级文案不一致。`commandPreviewMeter` 死代码（`MineView.swift:905` 无调用点），建议清理或补入口。

## 三分类结论

- **已真机验证通过**：四台保数据签装与偏好一致性（13/iPad 含冷启动；18/电视安装与偏好）；(a) 主题预览对比度（13/iPad 三主题×浅暗全部 ≥7.06）；Jellyfin 连续顶栏与片架计数（双机）；iPad 横屏 AXL 连接表单（横幅非贪婪占高、表单可滚动、账号节头对齐、提交可达）与媒体详情/第三方许可/文件详情（无裁切叠压、末行可达）；手势返回（13，WDA 拖拽）；iPad 侧栏回归；Mac AirPlay 接收端可接收状态（只读实证）。
- **AX 已核、待手指/实听补验**：手势返回手指实感；Split View 真拖拽；原生 VoiceOver 实听（许可详情 AX 超时 A4 需先修或绕行）；AirPlay 实声三轮对照（13 基线＋18 原故障机，待用户在场）；18 UI 采集（锁屏）；电视拉起与导航回焦（休眠，待遥控器）。
- **阻塞未测**：18 冷启动后运行时行为与 UI 抽检（锁屏，待解锁窗口）；电视页内导航（待遥控器+PIN 配对）；`media.item.info/actions` 直接量测（无回退条目/标识未暴露）；AirPlay 路由列表可见性（需进入播放界面）。

## 设备终态与证据索引

- iPhone 13：栈列+跟随系统+默认字号，停启动台根（`shot13_appearance_light.png` 实为首次切浅色失败的深色图，引用以 `shot13_appearance_light2` 为准）。
- iPad：竖屏启动台根，栈列+跟随系统+默认字号（大字号开关 0、服务行 60–61pt），NAS 在线。
- iPhone 18：偏好终局流光+跟随系统（未改动），UI 终态待解锁补做。
- Apple TV：已装新包，休眠未拉起。
- 证据：`DebugEvidence/2026-12-17-media-headers/`（13 共 47 组截图+XML 与 `prefs_pre/post/final.plist`； iPad 共 279 文件；18 `SUMMARY_2026-12-17.txt`、`install18.log`、`wda_keepalive_full_retry.log`、`UI_PENDING_UNLOCK.txt`；电视 `installtv.log`、`TV_PENDING_REMOTE.txt`；AirPlay `airplay_receiver_readonly.txt`）。git HEAD 保持 `840cbbfa`，本报告为唯一新增文件（未提交）。
