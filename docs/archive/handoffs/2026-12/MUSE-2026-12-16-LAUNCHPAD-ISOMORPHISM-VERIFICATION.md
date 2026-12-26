# 三主题同构/行高令牌修复：真机复验报告（2026-12-16）

验收对象：`GEMINI-2026-12-16-LAUNCHPAD-ISOMORPHISM-AND-ROW-TOKENS.md`（三主题启动台同构、主题预览示例清理、我的页顶栏主题化、行高令牌、NAS 名字阶、子页顶距），对照上一轮 `MUSE-2026-12-16-TYPOGRAPHY-SIDEBAR-VERIFICATION.md` 的六项不一致逐项复验。
证据根：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-16-launchpad-isomorphism/{iphone13,iphone18,ipad,appletv}/`，截图前缀 shot13_/shot18_/shotipad_/shottv_，每项截图配同名 AX XML。分析输出：`/tmp/iso_analysis.json`、`/tmp/iso_analysis2.json`、`/tmp/iso_analysis_axl2.json`（iPad 大字号重做）。

## 构建与签名

- 构建时间：2026-12-16 05:42–05:51 CST，Xcode 27.2，工作树 HEAD `840cbbfa` + 26 个未提交改动，sourceDiffSHA256 `99b29ea1a9d64faa3b01874f6718f58d47bb8875ac89608b1510aa8c5be5e63c`（构建全程未动 git 状态）。
- iOS Debug：BUILD SUCCEEDED，主程序 SHA-256 `59ac87a466512677e922abadaf5ee19e06e94f4dfea8e69ba2395d8bbac951d9`（163,483,872 字节）；ZIP SHA-256 `121aa754f4c10a2ffad0b3db3642d7a9ab20fbdf2c6dac104f798d10a4b3615d`（`zip -qry` 流式打包 Nastart.app 计算）；`codesign --verify --deep --strict` OK；描述文件 b3ec9d48-1232-4b02-bc24-883f376a6022，到期 2026-12-20 10:03 CST，含 18/13/iPad 三台。
- tvOS Debug：BUILD SUCCEEDED，主程序（stub）SHA-256 `c16e621d5775c37472db5ce1763bf09ade936ef63f5aea354eb36cb74f7f07c5`，`NastartTV.debug.dylib` SHA-256 `2359834c811ca6b943e05788d366b3c9f6422ca631cfca9c81f211df29c413ed`；ZIP SHA-256 `77ad2edee2720db159d17181b3b0ab900a995cbce638b4e5e49a909c807e97ee`（同法）；codesign OK；描述文件 a6920b78-a288-470c-8f0d-b453143b79d5，到期 2026-12-20 10:03 CST。

## 逐台保数据签装（四台全过）

安装前以 HouseArrest 导出偏好 plist（原始文件 + 脱敏 JSON，未打印任何密钥值），覆盖安装后强退重开冷启动，逐键 diff：

| 设备 | 系统/连接 | 安装方式 | 偏好一致性 | DSM host（原样保留） |
|---|---|---|---|---|
| iPhone 13 `00008110-001E543122E0401E` | iOS 16.3.1，USB | ios-deploy | 48 键，仅 diagnostics.entries.v1 变化，非诊断键 0 改动 | `https://lagransun.cn:5001` 不变 |
| iPad A16 `00008120-000865400C920032` | iPadOS 27.2.1，USB | devicectl | 40 键，仅 SK 两时间戳与 diagnostics.entries.v1 变化 | `http://192.168.1.64:5000` 不变（用户已确认保留局域网地址） |
| iPhone 18 Pro Max `00008160-001468D401A0000A` | iOS 27.0 (24A8428)，Wi-Fi | devicectl 无线 | 42 键，仅 SK 两时间戳与 diagnostics.entries.v1 变化 | `https://lagransun.cn:5001` 不变 |
| Apple TV 4K `00008110-000235903E99801E` | tvOS 27.2，connected | devicectl | prefs_post 与 prefs_final plist MD5 一致（b29f7ed2…） | — |

三台 host 现行口径（用户 2026-12-16 已定）：iPad 保留局域网地址，13/18 为域名+端口，不作问题上报。四台均未卸载、未清凭据、未动配对状态、证书策略与 Plus 门控。

## (a) 三主题启动台同构——已真机验证通过

13 三主题（shot13_launchpad_clean/glass/glass_dark/stacked）与 iPad 三主题（shotipad_launchpad_*）AX 帧逐项一致，仅颜色/渐变/材质不同：

| 结构点 | 13 三主题实测 | iPad 三主题实测 | 上一轮（不一致） |
|---|---|---|---|
| 摘要卡 | x16 w358 h60 | x304 w860 h60 | — |
| NAS 名称 | 93×20（常规字重） | 59×20（常规字重） | 清流 58×20 vs 流光/栈列 82×27–28 semibold |
| 存储卡 | h60 | h60 | 清流 48 vs 流光/栈列 64 |
| 服务分组头 | 收藏 h44 / 媒体 h45，容器外 | 收藏/媒体 h44，容器外 | 流光无分组头、栈列容器内卡头 |
| 服务行 | 6 行，h60–61，连续容器+分隔线 | 6 行，h60–61，连续容器+分隔线 | 66 / 73 / 49 |
| 需关注 | `launchpad.clean.attention` h40，三主题一致 | 同左 | 徽标 / 大卡片 / 右侧入口 |
| 状态位置 | 右对齐色点+次级字，带 chevron | 同左 | 栈列状态在右侧、流光无 chevron |

需关注弹窗三主题一致：13 三主题弹窗标签均为「需关注 6 项」+ Navidrome/Radarr/Sonarr/Prowlarr 警告、code-server 离线、Home Assistant 警告（shot13_attention_clean/glass/stacked）；iPad 弹窗「需关注 4 项」+ Radarr/Sonarr 警告（shotipad_attention_glass/stacked，计数随各机服务状态）；18 清流弹窗「需关注 5 项」（shot18_attention_clean）。18 清流启动台帧与 13 同构（摘要卡 x16 w408 h60、NAS 名 58×20、服务行 h60–61）。

## (b) 行高令牌——已真机验证通过

默认字号 AX frame 实测（行帧含 0.75pt 分隔线取整）：

| 位置 | 13 实测 | iPad 实测 | 上一轮 |
|---|---|---|---|
| 启动台摘要/存储/服务行 | 60–61 | 60–61 | 48–73 随主题变 |
| 设备/事项功能行 | 56–57 | 60–61 | 44 / 53 |
| 我的行 | 56–57 | 60–61 | 56–57 / 56 |
| 外观行 | 56–57（原 35 内层行已并入） | 60–61 | 56/35/44 |
| 播放器行 | 57 | 60–61 | 57 |
| 服务详情行 | 57 | 60–61 | 44 |
| 双行行 | —（13 双行以 131 大字号行见 (f)） | 68–69（如「Debug · 测试本地通知」y464 h68、资源/维护组头行 h68） | 无统一双行档 |
| 行图标 | — | 37×36（36pt 图标帧含边框） | — |

标准行跨页一致（13 全页 56–57、iPad 全页 60–61，设备内差 ≤1pt 为分隔线取整）；外观页 35pt 内层行已消除。

## (c) 我的页与各主 Tab 顶栏连续性——已真机验证通过

像素采样（状态栏/标题带/导航栏下/正文中段，x 左侧留白带）：

| 页面 | 状态栏 | 标题带 | 导航栏下 | 正文 |
|---|---|---|---|---|
| 13 流光 我的（shot13_mine_glass） | #E6E5F9 | #E9E5F6 | #ECE4F2 | #F7DDD6 |
| 13 流光 我的滚动后（shot13_mine_scrolled_glass） | #E5E5F5 | #E7E5F3 | #ECE4F2 | #F7DDD6 |
| 13 流光暗 我的（shot13_mine_glass_dark） | #23295B | #282956 | #2D2A55 | #472742 |
| 13 流光暗 我的滚动后 | #2C3153 | #2D3053 | #2D2A55 | #472742 |
| 13 清流/栈列 我的（shot13_mine_clean/stacked） | #F9F9F7 | #F9F9F7 | #F9F9F7 | #F9F9F7 |
| iPad 流光 我的（shotipad_mine_glass） | #E5E4FA | #E8E5F8 | #E9E5F6 | #F0DFE5 |
| iPad 流光暗 我的滚动后 | #2B2F53 | #2C3153 | #282958 | #39294C |
| 18 清流 我的（shot18_mine_clean） | #FAFAFC | #FAFAFC | #FBFBFB | #FBFBFB |

「我的」顶栏三主题均随主题渐变/画布连续，无 #FFFFFF 纯白断层（上一轮流光我的正文 #F0E7F0 vs 带 #FFFFFF）；启动台/设备/事项顶栏同值随主题，滚动后标题带仅渐变微移。主题列表页同查无白带（shot13_themelist_*、shotipad_themelist_*）。

## (d) 主题预览示例——已真机验证通过

三主题预览详情（shot13_preview_clean/glass/stacked、shotipad_preview_*、shot18_preview_clean）AX 核：`has_gangwan=false`、假媒体行 0；示例文字三主题一致为「示例任务 / 示例项目，示例分组 · 2 项（仅预览）」。上一轮三主题预览均含「港湾灯火 / 剧集 · 2 季」假行（栈列最突兀）已清除。

## (e) 子页顶距——基本收敛，剩两处残差（待修复）

已收敛：卡片/分段开头页首卡顶距导航栏底 16pt 达标——13 启动台/事项/主题列表首卡 y107（栏底 91）、iPad 全部页首卡 y102（栏底 86），三主题、浅暗一致（shot13_launchpad_*、shot13_tasks_*、shotipad_* 全页）。

残差复现条件（两处同）：包 iOS `59ac87a4…`；13 iOS 16.3.1 390×844、iPad iPadOS 27.2.1 横屏 1180×820；默认字号；清流浅色（流光/栈列/暗色帧值相同，见 top_gap 全表）。

**残差 1：13 外观/服务详情首卡内缩 35pt（规格 16，iPad 16），多 19pt。** AX frame 原始数值：

| 页面 | 设备 | 导航栏底 | 首卡 frame | 顶距 |
|---|---|---|---|---|
| 外观（shot13_appearance_clean） | 13 | 91 | Cell/Switch y126 x16 w358 h56（appearance.plus.debug_toggle），首文本 y144 h20 | 35 |
| 服务详情（shot13_servicedetail_clean） | 13 | 91 | Cell y126 x16 w358 h189，首文本 Jellyfin y152 h20 | 35 |
| 外观（shotipad_appearance_clean） | iPad | 86 | Cell y102 x304 w860 h189，首文本 y128 h20 | 16 |
| 服务详情（shotipad_servicedetail_clean） | iPad | 86 | Cell y102 x304 w860 h189，首文本 Jellyfin y128 h20 | 16 |

**残差 2：节头开头页字形净空跨机差 11–16pt。** 节头 frame 与字形顶（像素扫描首行暗像素）原始数值：

| 页面 | 设备 | 节头 frame（AX） | 首行 frame | 字形顶（像素） | 字形净空（距栏底） |
|---|---|---|---|---|---|
| 设备（shot13_devices_clean） | 13 | y91 h68（栏底齐平） | y159 h56 | 126.3 | 35.3 |
| 我的（shot13_mine_clean） | 13 | y91 h68 | y159 h56 | 126.0 | 35.0 |
| 播放器（shot13_player_clean） | 13 | y91 h40 | y130 h75 | 105.0 | 14.0 |
| 设备（shotipad_devices_clean） | iPad | 首帧 y102 h189 | — | 132.5 | 46.5 |
| 我的（shotipad_mine_clean） | iPad | y102 h68 | y170 h60 | 136.5 | 50.5 |
| 播放器（shotipad_player_clean） | iPad | y102 h45 | y146 h69 | 116.5 | 30.5 |

跨机差：设备 +11.2、我的 +15.5、播放器 +16.5pt（iPad 更大）。13 节头 frame 与导航栏底齐平（gap 0）、iPad 节头 frame gap 16；节头内文字垂直位置两机不一致。上一轮同类级差约 10–12pt，本轮未收敛。

## (f) AccessibilityXL 大字号

### iPhone 13——已真机验证通过（上一轮本批已采）

辅助大字号最大档（shot13_axl_*）：启动台服务行 h131、状态落第二行（title_y 与 status_y 差 57，如 Jellyfin 80→137）、底部「工具与已发现容器」滚动可达（shot13_axl_launchpad_bottom）；设备行 79–84/134、事项行 132–133、外观 189/258、播放器 77/229、服务详情 79–83；需关注弹窗大字号下可开（shot13_axl_attention，行 133）；全页无截字（截断标签 0）、无叠压；测完恢复默认字号（shot13_axl_restored_launchpad）。

### iPad——重做完成，已真机验证通过

首轮 iPad 大字号滑杆仅 27% 未真正生效（shotipad_axl_settings_on 滑杆 value=27%，行高仍 60–61），本轮重做：设置→无障碍→显示与文字大小→更大字体，滑杆经 WDA setValue 1.0 到 **100%**（shotipad_axl2_settings_on：DYNAMIC_TYPE_SLIDER value=100%、滑杆 frame x360 y394 w780 h65、开关 value=1，截图复核拇指在「大」端），新截图 shotipad_axl2_*（分析 `/tmp/iso_analysis_axl2.json`）。

| 页面 | AXL 行高实测（默认 60–61 / 双行 68） | 核验 |
|---|---|---|
| 启动台（shotipad_axl2_launchpad） | 摘要/存储 79、服务行 130–131、组头 59 | 状态落第二行：DSM 标题 y458→状态 y515（x380 标题下）、Homepage 588→646；Jellyfin 状态在底部图 175→232、Navidrome 306→363、Radarr 436→494、Sonarr 567→625 |
| 设备（shotipad_axl2_devices） | 79（14 行）/83 | 无截字、无叠压 |
| 事项（shotipad_axl2_tasks） | 79 / 129（Debug 双行） | 右值同行右对齐不截断（状态正常 x942 w154）；重叠检测 8 对为复合行标签与其标题/值文本同行重叠，非视觉叠压 |
| 我的（shotipad_axl2_mine / mine_bottom） | 79–88 | 底部「断开 NAS」h64 可达 |
| 外观（shotipad_axl2_appearance） | 78–83 / 128–131 | 无截字、无叠压 |
| 播放器（shotipad_axl2_player） | 83–178 | 右值落第二行（KSPlayer / AVFoundation、App 内优先），返回键可见可达 |
| 启动台底部（shotipad_axl2_launchpad_bottom） | 服务行 130–131、工具行 79 | 「工具与已发现容器」y703 h79 末行可达 |

全页截断标签 0、文本视觉重叠 0（事项页复合标签除外，见上）。观察：侧栏「启动台」在大字号下折两行（shotipad_axl2_launchpad），属 Dynamic Type 正常折行、无截断。
恢复：开关经旋钮元素点按关至 value=0（shotipad_axl2_settings_restored3；首次恢复因开关 attribute 读取为 None 未点按，已用 XML 复核方式修正并留痕 restored/restored2），滑杆保留 100% 位置（开关关时不生效）；恢复后启动台行高回 60–61（shotipad_axl2_restored3_launchpad），默认字号确认。

## (g) iPad 侧栏回归与前序未决项抽验

- 窄窗浮层（shotipad_narrow_*）：竖屏 820pt 内容卡 x16 w788，浮层打开前后一致（closed 与 after_select 同帧）；浮层四入口各 276×56、选中项 traits=Selected，选后自动关闭（after_select toggle 复现）；浮层打开时背景内容在 AX 快照中不可见（隔离）。
- 状态保留（shotipad_state_containers_*）：容器列表滚动后切走再返回，标签序列与滚动锚点一致（after 与 scrolled 序列相同）。
- Back 与侧栏按钮分离（shotipad_backtoggle_detail）：BackButton x10 y32 44×44、ipad.sidebar.toggle x70 y36 36×36；返回根页后 toggle x14（shotipad_backtoggle_after_back）。
- iPad 主题列表页返回键：本轮点按正常（themelist_after_back 已采），上一轮一次无响应未复现，仍建议手指确认。
- **待用户补验**：Split View 双 App 真拖拽（WDA 以旋转/窗口切换等效验证，AX 层级已核）；VoiceOver 真实朗读与划扫（隐藏元素隔离源码与 AX 层级已核，实听待用户）；真实 NAS 告警回程（需关注弹窗内容与 DSM 实际状态一致性已核到弹窗层，电视端回程待遥控器）。

## (h) iPhone 18 现场——清流全套已采，栈列/流光待窗口

05:41 用户放下 18 的窗口内已采清流全套：启动台（shot18_launchpad_clean）、设备（shot18_devices_clean）、事项（shot18_tasks_clean）、我的与滚动（shot18_mine_clean/mine_scrolled_clean）、主题预览（shot18_preview_clean，无假行）、需关注弹窗（shot18_attention_clean，「需关注 5 项」）、底部 TabBar 正常。18 栈列/流光三主题对照未采（窗口结束，18 现 unavailable）；18 当前停在清流主题（采集时切换，原流光主题待恢复）。待用户再给窗口补栈列/流光对照并恢复流光。

## 电视——阻塞未测（截图与页内导航）

电视已装 tvOS 包 `c16e621d…` 并拉起，偏好一致（见签装表）；devicectl 核 Nastart 0.1.0 (1) 在机。pymobiledevice3 无配对记录（需电视端 PIN），未强行配对；首页截图、十尺字阶、页内导航/回焦、真实 NAS 告警回程待用户遥控器+配对补验。

## 三分类结论汇总

- **已真机验证通过**：四台保数据签装与偏好一致性；(a) 三主题启动台同构与需关注弹窗；(b) 行高令牌全页一致；(c) 我的页与各 Tab 顶栏连续无白断层（流光浅/暗+滚动）；(d) 主题预览无假媒体行、示例一致；(f) 13 与 iPad（重做）AccessibilityXL 行高增高、状态/右值落第二行、无截字叠压、末行与返回可达；(g) iPad 侧栏窄窗/状态保留/Back 分离回归；(h) 18 清流全套。
- **不一致/待修复**：(e) 两处顶距残差（13 外观/服务详情首卡 35 vs 16；节头页字形净空跨机差 11–16pt），原始 frame 与复现条件见 (e)，交实现方修正。
- **AX 层级已核待实听/手指补验**：VoiceOver 焦点隔离实听；Split View 真拖拽；iPad 主题列表页返回键手指确认。
- **阻塞未测**：18 栈列/流光对照与恢复流光主题（待用户窗口）；电视截图/页内导航/回焦/告警回程（待遥控器+PIN 配对）。

## 设备终态恢复确认

- iPhone 13：主题栈列、显示模式跟随系统、默认字号，已核恢复（shot13_final_supp、prefs_final 48 键）。
- iPad：主题 commandCenter（栈列）、显示模式跟随系统（themeMode=system）、默认字号（更大无障碍字体开关 value=0）、竖屏已恢复（shotipad_axl2_final_portrait）；prefs_final2 40 键，host `http://192.168.1.64:5000` 原样（用户已确认保留），与安装后仅 SK 时间戳、diagnostics 与 sync 观察键变化。
- iPhone 18：停清流主题（原流光待窗口恢复），其余设置未改。
- Apple TV：未改设置（仅覆盖安装新包）。
- 全程未改 NAS、账号、凭据、DSM 地址、证书策略、配对状态、Plus 门控、播放状态机；未进 `video/downloads/interesting`；未动 Tailscale。

## 证据索引（关键文件）

- 13：shot13_launchpad_clean/glass/glass_dark/stacked、attention_*、mine_*（含 glass_dark_scrolled）、preview_*、appearance_*、player_*、servicedetail_*、themelist_*、axl_*（含 axl_attention、axl_restored_launchpad）、prefs_pre/post/final。
- iPad：shotipad_launchpad_*、attention_*、mine_*、preview_*、appearance_*、player_*、servicedetail_*、narrow_*、state_containers_*、backtoggle_*、themelist_*、axl_*（首轮 27% 留痕）、axl2_*（重做全套+restored3）、prefs_pre/post/final/final2。
- 18：shot18_00_launch、launchpad_clean、devices_clean、tasks_clean、mine_clean/mine_scrolled_clean、preview_clean、attention_clean、prefs_pre/post。
- TV：prefs_post/final。构建：`/tmp/iso_build_result.txt`、`/tmp/ios_iso_build.log`、`/tmp/tvos_iso_build.log`。

残差复现条件汇总：包 iOS `59ac87a4…`（Debug，Xcode 27.2）；13 iOS 16.3.1 390×844、iPad iPadOS 27.2.1 横屏 1180×820；默认字号；三主题浅/暗帧值相同。本轮无崩溃，偏好 diff 仅诊断条目与时间戳自然变化。
