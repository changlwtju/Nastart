# Nastart 子页顶距定点复验第三轮（增量量测，2026-12-16）

范围：源码自第二轮构建（2026-12-16 13:41–13:42，包 `d3cdeff3…`，回执 `MUSE-2026-12-16-TOP-SPACING-RECHECK-2.md`）后未变（源码 mtime 均 ≤13:39，构建后仅文档更新），本轮不重建、不重装 13/iPad，只做增量量测：(1) 核实两机现装包与 `d3cdeff3…` 同源；(2) 顺带抽查「设备 → 网络」「我的 → 帮助 → 开发诊断」两页 Section 0 顶距指标；(3) 复核 13「我的」Section 0 字形净空防漂移；(4) 重试 iPhone 18。测量口径与前两轮一致：默认字号、栈列浅色，量可见节头自身 AX frame；字形净空 = 导航栏底边到 Section 0 节头首行字形像素顶（截图像素扫描，13 @3x、iPad @2x 换算 pt，探针与实屏冲突以实屏为准）。导航栏底边本轮实测：13 全页 y91，iPad 全页 y86（与前两轮一致）。

## 1. 真机核对表（同源核实）

| 设备 | UDID | 系统（机上实测） | 现装包同源证据 | 偏好核对 |
|---|---|---|---|---|
| iPhone 13（iPhone14,5，USB） | `00008110-001E543122E0401E` | iOS 16.3.1（WDA status 实测） | Mac 侧 13:41 构建 `.app` 主程序 SHA-256 `d3cdeff306ef50324126f2bc213191e37b0669597b5c8d06cb13dff8ab62d425`（164,501,216 字节，mtime 13:42）与第二轮回执一致；本轮未重装，偏好与第二轮终局连续（见 §2） | 通过 |
| iPad A16（iPad15,7，USB） | `00008120-000865400C920032` | iPadOS 27.2.1（WDA status 实测） | devicectl 已装 App：Nastart `com.changliwen.nastart` 0.1.0 (1)，与构建包一致；偏好 plist SHA 与第二轮终局字节一致（见 §2） | 通过 |
| iPhone 18 Pro Max（iPhone19,7） | `00008160-001468D401A0000A` | iOS 27.0（既有记录） | 仍为旧包 `59ac87a4…`，本轮重试仍不可达（见 §5） | 未核（不可达） |

git HEAD 全程 `840cbbfa` 未动（未执行 reset/clean/revert）；本轮仅新增本回执。证据目录：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-16-top-spacing-recheck3/{iphone13,iphone18,ipad}/`，每图配同名 AX XML（13 共 9 图、iPad 共 9 图、18 为 0），量测汇总 `recheck3_measure_final.json`。

## 2. 偏好核对结论

- iPhone 13：本轮开工导出 `prefs_now` 48 键，与第二轮终局 `prefs_final` 48 键逐键对比仅 `diagnostics.entries.v1` 变化；`connect.remembered.host = https://lagransun.cn:5001`、主题栈列、跟随系统、语言跟随系统均未变。终局 `prefs_final` 48 键，与开工对比仍仅 `diagnostics.entries.v1` 变化，非诊断键 0 改动。
- iPad：`prefs_now` 40 键，plist SHA-256 与第二轮终局逐字节一致（`be3cda94…`）；`connect.remembered.host = http://192.168.1.64:5000`（局域网口径）未变。终局 40 键，仅 `diagnostics.entries.v1` 与 SK 时间戳变化，非诊断键 0 改动。
- DSM 地址/端口、证书策略、Agent 配对、Plus 门控、播放状态机均未改动；未读/未回传任何真实密码、凭据或 token 明文（偏好导出脱敏）。

## 3. 抽查页 Section 0 顶距量测

复现：包 `d3cdeff3…`，默认字号，栈列浅色；「设备 → 网络」（Section 0「当前连接」）、「我的 → 帮助与关于 → 开发诊断」（Section 0「快捷操作」）。两页均为节头开头结构。

| 页面（Section 0） | 13 节头 frame | 13 frame gap | 13 字形净空（字形顶/帧内顶偏） | iPad 节头 frame | iPad frame gap | iPad 字形净空（字形顶/帧内顶偏） | 跨机差 |
|---|---|---|---|---|---|---|---|
| 设备 → 网络（当前连接） | x16 y107 w358 h30 | **16.0** | **19.0**（y110.0 / 3.0） | x304 y102 w860 h30 | **16.0** | **20.0**（y106.0 / 4.0） | 1.0 |
| 我的 → 开发诊断（快捷操作） | x16 y107 w358 h30 | **16.0** | **19.0**（y110.0 / 3.0） | x304 y102 w860 h30 | **16.0** | **20.0**（y106.0 / 4.0） | 1.0 |

判定：
- 节头帧高：两机均 **30pt**（判定带 26–34pt）✓。
- frame gap：两机均 **16.0pt**（判定 ~16pt，与卡片页统一）✓。
- 字形净空跨机差：两页均 **1.0pt**（判定 ≤3pt）✓。
- 字形净空绝对值：13 为 19.0、iPad 为 20.0，高出 14–18pt 目标带 1.0 / 2.0pt；分解与第二轮一致（= frame gap 16.0 + 字形行盒顶偏 3.0 / 4.0）。两抽查页与第二轮三必查页（设备/我的/播放器）数值同构，无新增漂移；绝对带收敛待实现方削顶偏（顶偏 ≤2pt）落地后复验，本轮源码未变故不预期变化。

次级节头（不粘连核对，顶部帧量测；frame 间距 = 节头帧顶 − 上一卡底，视觉间隔 = 字形顶 − 上一卡底）：

| 页面/次级节头 | 13 frame（y/h） | 13 frame 间距 | 13 视觉间隔 | iPad frame（y/h） | iPad frame 间距 | iPad 视觉间隔 |
|---|---|---|---|---|---|---|
| 网络「连接地址」 | y378 h69 | 17.0 | 46.7 | y389 h69 | 17.0 | 47.5 |
| 网络「入口概览」 | y651 h68 | 17.0 | 46.3 | y655 h68 | 17.0 | 47.0 |
| 开发诊断「摘要」 | y227 h68 | 17.0 | 46.3 | y222 h69 | 17.0 | 47.5 |
| 开发诊断「筛选」 | y525 h69 | 17.0 | 47.0 | y524 h69 | 17.0 | 47.5 |
| 开发诊断「最近诊断」 | y723 h69 | 17.0 | 46.7 | y729 h68 | 17.0 | 47.0 |

视觉间隔 46.3–47.5pt、frame 间距两机均为 17.0pt，与第二轮次级节头（42.0–47.3）同量级，均有明确间隔、无粘连。量测注记：滚动帧中次级节头字形扫描顶偏读数约 55pt（顶部帧约 30pt），frame 间距仍 17.0pt，判定以顶部帧为准（与前两轮口径一致）；滚动帧证据保留（`*_scrolled`）。

截图：`shot13_devices_network`、`shot13_mine_diagnostics`、`shotipad_devices_network`、`shotipad_mine_diagnostics`（及同名 XML、`*_scrolled`、导航过程 `*_devices_root3`/`*_mine_help`）。

## 4. 13「我的」Section 0 复核（防漂移）

「我的」（账户、外观与播放）：节头 frame x16 y107 w358 h30，frame gap 16.0，字形顶 y109.7，字形净空 **18.7pt**（帧内顶偏 2.7）——与第二轮实测（18.7，y109.7）逐位一致，现装包数值稳定无漂移。iPad 同页本轮顺带量测：h30、gap 16.0、字形净空 20.0（y106.0 / 顶偏 4.0），跨机差 1.3。截图：`shot13_mine_root3`、`shotipad_mine_root3`。

## 5. iPhone 18

本轮重试 2 次（14:17 开工核对、14:29 收尾复核）：devicectl 均为 `unavailable`，8171 WDA 无响应，usbmux 无 18 记录，未能核前台 bundleId。按口径登记待补，不阻塞 13/iPad 结项：待用户窗口补装包 `d3cdeff3…`（保数据覆盖安装+偏好核对）、栈列/流光启动台对照、子页顶距抽检（外观/服务详情首卡顶距 + 节头页字形净空），完成后切回流光并确认 DSM 域名+端口不变。18 现仍旧包 `59ac87a4…`、停清流（既有状态，本轮未触碰）。证据目录 `iphone18/` 本轮为空。

## 6. 三分类结论

**已真机验证通过**
- 同源核实：13/iPad 现装包与 `d3cdeff3…` 同源（Mac 侧主程序 SHA 一致、iPad 已装版本一致、两机偏好与第二轮终局连续、非诊断键 0 改动）。
- 抽查两页 Section 0：两机帧高 30pt（26–34 带内）、frame gap 16.0pt、字形净空跨机差 1.0pt；次级节头视觉间隔 46.3–47.5pt、frame 间距 17.0pt、无粘连。
- 13「我的」复核 18.7pt 与第二轮逐位一致，无漂移。

**AX 已核待手指/实听补验**
- 字形净空绝对带：抽查两页 19.0/20.0（= 16 + 行盒顶偏 3.0/4.0），高出 14–18 目标带 1.0–2.0pt；与第二轮三必查页同分解，待实现方削顶偏（≤2pt）落地后复验绝对带。
- 回弹手感、边缘滑动返回、VoiceOver 实听、Split View 真拖拽（独立现场项，待用户窗口）。

**阻塞未测**
- iPhone 18：2 次重试均不可达，待用户窗口（装包、栈列/流光对照、顶距抽检、恢复流光）。
- Apple TV：未配对需 PIN + 实体遥控器，待用户窗口（本轮未动）。

## 7. 终态与证据

- iPhone 13 终态：启动台根（`shot13_final3`），栈列 + 跟随系统 + 语言跟随系统 + 默认字号，Nastart 前台。
- iPad 终态：竖屏启动台根（`shotipad_final3`），栈列 + 跟随系统 + 默认字号，Nastart 前台。
- iPhone 18：未触碰，仍旧包、停清流，待补装后恢复流光。
- 证据：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-16-top-spacing-recheck3/`（iphone13 9 图、ipad 9 图，每图配同名 XML；`prefs_now/final`、`recheck3_measure_final.json`）。采集/分析脚本：Mac `/tmp/recheck3_capture.py`、`/tmp/recheck3_ipad_fix.py`、`/tmp/recheck3_analyze2.py`。

## 第四轮（残差 2 终项，2026-12-16 15:14–15:55）

范围：承接 `GEMINI-2026-12-16-HEADER-GLYPH-TOP-TRIM.md`（首节头内容 `.offset(y: -2.5)` 削行盒顶偏，`frame gap 16` 不变、AXL 自动停用），本轮只定点复验 (e) 残差 2 终项：必查「设备」「我的」「我的 → 播放器设置」，顺带抽查「设备 → 网络」「我的 → 帮助 → 开发诊断」；默认字号、栈列浅色，13 @3x、iPad @2x 像素扫描同前三轮口径（量可见节头自身 AX frame；字形净空 = 导航栏底边到 Section 0 首行字形像素顶；行盒顶偏 = 字形净空 − frame gap）。残差 1 与 (a)(b)(c)(d)(f)(g) 已通过不重测。iPhone 18 本轮按用户决定暂缓（不重试、不装包、不采集，见 §5）。导航栏底边本轮实测：13 全页 y91（273px），iPad 全页 y86（172px），与前三轮一致；背景亮度采样 248.8（浅色）两机一致。

### 1. 构建与签装

- 构建：2026-12-16 15:20:00–15:20:37 CST（Mac GUI Terminal 签名构建，`scripts/xcodebuild_nastart.sh build -scheme Nastart -configuration Debug -destination generic/platform=iOS -allowProvisioningUpdates`），Xcode 27.2，HEAD `840cbbfa85097fcba68008309717a32892939b79`（全程未动，未执行 reset/clean/revert），构建时 sourceDiff（`git diff -- ios tvos | shasum -a 256`）`02b856862178cbbcc466a444533b265c3c5a2b24804f56c9d6743dd52382836b`，codesign `--verify --deep --strict` 通过；描述文件 iOS `b3ec9d48-1232-4b02-bc24-883f376a6022` 至 2026-12-20 10:03 CST。
- 主程序 SHA-256 `30498f7b247893ba6a3ba0b116139aa23e509e6ce2c05f0ed061842b2e704372`（164,491,232 字节），ZIP SHA-256（`zip -qry` 流式法）`aa50a6e3cec8860bd77c7d33f7761fe29a6233fef3b61137137959e485d44ad5`；13/iPad 同一 .app 保数据覆盖安装（13 USB ios-deploy、iPad USB devicectl，不卸载不清凭据），强退后无参数冷启动。
- 构建过程注记：首次构建尝试 15:15:51 失败（`ThirdPartyAcknowledgementsView.swift:26` 编译错误 `cannot find 'groupSection' in scope`），系实现方 15:15:08–15:17:06 实时编辑中途保存所致（其 15:16:24 补齐定义、15:17:06 后指纹稳定）；待编辑静默后于 15:20:00 重建成功，本轮包即静默后工作树。构建后实现方于 15:43:16 又改 `LaunchpadConnectionViews.swift`（连接/Agent 页列表样式与文本角色）与 `OfflineMediaUITests.swift`（测试）：`AppTheme.swift`（削顶偏机制，mtime 14:18:25）与本轮五量测页所属文件均未再动，该文件节头调用行与构建时逐行一致，故本轮量测对树尖（指纹 `60722f69…`）的节头几何结论不变；包指纹以构建时值为准。
- 偏好核对：13 `prefs_pre` 48 键 → `prefs_post`/`prefs_final` 48 键，pre→final 仅 `diagnostics.entries.v1` 变化，非诊断键 0 改动，`connect.remembered.host = https://lagransun.cn:5001`、主题栈列、`themeMode = system`、`appearance.appLanguage = system` 未变。iPad 40 键 → 40 键，仅 `diagnostics.entries.v1` 与两项 SK 时间戳变化，非诊断键 0 改动，`connect.remembered.host = http://192.168.1.64:5000`（局域网口径）未变。DSM 地址/端口、证书策略、Agent 配对、Plus 门控、播放状态机均未改动；未读/未回传任何真实密码、凭据或 token 明文（偏好导出脱敏）。

### 2. 残差 2 终项量测（像素坐标汇总）

复现：包 `30498f7b…`，默认字号，栈列浅色。13 导航栏底 y91.0pt（273px），节头 frame y107.0（321px）h30（90px）；iPad 导航栏底 y86.0（172px），节头 frame y102.0（204px）h30（60px）。字形像素顶/底为截图像素扫描（13 @3x、iPad @2x 换算 pt）。

| 页面（Section 0） | 13 帧高 / gap | 13 字形顶→底（px） | 13 净空 / 顶偏 | iPad 帧高 / gap | iPad 字形顶→底（px） | iPad 净空 / 顶偏 | 跨机差 | 上轮净空（13 / iPad） |
|---|---|---|---|---|---|---|---|---|
| 设备（资源） | 30 / 16.0 | 107.67→127.00（323→381） | **16.67 / 0.67** | 30 / 16.0 | 104.00→122.00（208→244） | **18.00 / 2.00** | 1.33 | 19.0 / 20.5 |
| 我的（账户、外观与播放） | 30 / 16.0 | 107.33→127.33（322→382） | **16.33 / 0.33** | 30 / 16.0 | 103.50→122.00（207→244） | **17.50 / 1.50** | 1.17 | 18.7 / 20.0 |
| 播放器（视频播放） | 30 / 16.0 | 107.67→127.33（323→382） | **16.67 / 0.67** | 30 / 16.0 | 103.50→122.00（207→244） | **17.50 / 1.50** | 0.83 | 19.0 / 20.0 |
| 设备→网络（当前连接） | 30 / 16.0 | 107.67→127.33（323→382） | **16.67 / 0.67** | 30 / 16.0 | 103.50→122.00（207→244） | **17.50 / 1.50** | 0.83 | 19.0 / 20.0 |
| 开发诊断（快捷操作） | 30 / 16.0 | 107.67→127.33（323→382） | **16.67 / 0.67** | 30 / 16.0 | 103.50→122.00（207→244） | **17.50 / 1.50** | 0.83 | 19.0 / 20.0 |

判定（逐项对照任务标准）：
- 节头帧高：两机五页均 **30pt**（判定带 26–34pt）✓，与上轮一致。
- frame gap：两机均 **16.0pt**（判定 ~16pt，与卡片页统一）✓；AX 节头帧 y 未随 `.offset` 移动（仍 107/102），布局口径与上轮可比。
- 行盒顶偏：13 为 **0.33–0.67pt**、iPad 为 **1.50–2.00pt**（判定 ≤2pt）✓。字形顶较上轮上移：13 约 2.33pt（@3x −7px，-2.5pt 的像素量化）、iPad 2.50pt（@2x −5px），与实现方推演（13 顶偏 0.2–0.7、iPad 1.5–2.0）吻合。
- 字形净空：13 **16.33–16.67pt**、iPad **17.50–18.00pt**（判定 14–18pt）✓（iPad 设备页 18.00 恰在带上沿）；跨机差 **0.83–1.33pt**（判定 ≤3pt）✓，页内一致保持。
- 默认字号无裁切：字形完整位于帧内（13 字形顶距帧顶 0.33–0.67pt、底距帧底约 9.7pt，字形带高 19.33–20.0pt 与上轮 19pt 带一致，仅整体上移； iPad 顶距 1.5–2.0pt、底距 10pt，带高 18.0–18.5pt）；首卡顶 13 y136（与节头帧底 137 有 1pt AX 帧重叠，字形底 127 距卡顶 9pt，视觉无叠压，同前轮注记）、iPad y132（与帧底 132 齐平）；节头区裁切图目视复核（13 设备/播放器、iPad 设备）字形完整、无裁切。
- 次级节头（不粘连核对）：视觉间隔 13 为 28.7–47.3pt、iPad 为 30.0–47.5pt，frame 间距 13 为 17.0pt（播放器「音频播放」−1.0 为 1pt 帧重叠、视觉间隔 28.7 正常，同前轮）、iPad 为 12.0–17.0pt；次级节头字形顶偏 29.3–30.5pt 未变（削顶偏仅作用首节头，符合设计）。均有明确间隔、无粘连 ✓。

结论：残差 2 终项全部达标，(e) 子页顶距双残差至此全项收敛。

### 3. AXL 大字号抽检（设备 / 播放器首节头）

两机均经设置开启更大字体（开关 value=1、滑杆 100% 实测：13 滑杆 `100%`、iPad 滑杆 `100%`），Nastart 服务行探针 13 为 131pt、iPad 为 130pt（默认 60pt），确认 AXL 真生效。首节头量测：

| 页面 | 13 帧（y/h） | 13 字形顶→底 / 净空 | iPad 帧（y/h） | iPad 字形顶→底 / 净空 | 判定 |
|---|---|---|---|---|---|
| 设备（资源） | y107 h59 | 113.00→155.00 / 22.00 | y102 h59 | 111.00→150.00 / 25.00 | 增高 ✓ 无裁切 ✓ |
| 播放器（视频播放） | y107 h59 | 113.00→155.00 / 22.00 | y102 h59 | 110.50→150.00 / 24.50 | 增高 ✓ 无裁切 ✓ |

- 首节头随 Dynamic Type 增高：两机帧高 30 → **59pt**，frame gap 保持 16.0；字形完整位于帧内（13 上下边距 6/11pt、iPad 8.5–9/11pt），削顶偏在 AXL 下按设计停用（顶偏 6.0 / 8.5–9.0 为 AXL 行盒量级，字形居帧内）；首卡顶 13 y165、iPad y160，均在节头帧底（166/161）之后或齐平（1pt 帧重叠为 AX 取整，字形底 155/150 距卡顶 ≥10pt），不与上节内容叠压；截断标签 0（两机可见 StaticText 无省略号标签）；节头区裁切图目视复核无裁切。附带观察：13「我的」首节头在 AXL 下因标题两行折行帧高 113pt、首卡 y220 与帧底齐平，无叠压（非本轮必查页，记录备查）。
- 恢复：两机开关点按后复核 value=0，服务行探针回 60pt，默认字号与终态已恢复（见 §6）。

### 4. 过程注记（13 飞行模式误触与 WDA 恢复）

13 首次 AXL 尝试（15:37）中，采集脚本的开关兜底匹配误中设置根页「飞行模式」开关并将其开启（脚本 bug：以「首个 Switch」兜底）；发现后立即点按关闭并复核 value=0（15:38），终局复核 usbmux Network 条目存在（WiFi 已恢复）。两次飞行模式切换均使 13 的 WDA runner 断连（网络栈重置），已以 keepalive 重启循环恢复（现为自愈循环进程）。该误触未影响 App 数据与偏好（§1 偏好 diff 干净），13 终态飞行模式关闭。脚本已修正为仅按开关名/标签「LARGER_DYNAMIC_TYPE_SWITCH / 更大的辅助功能字体」匹配，并加会话自愈重连；iPad 侧开关识别本为按名匹配，未受影响。

### 5. iPhone 18（本轮用户决定暂缓）

按用户本轮决定，18 不重试、不装包、不采集，登记待用户窗口：补装本轮包 `30498f7b…`（保数据覆盖安装+偏好核对）、栈列/流光启动台对照、子页顶距抽检（外观/服务详情首卡顶距 + 节头页字形净空），完成后切回流光并确认 DSM 域名+端口不变。18 现仍旧包 `59ac87a4…`、停清流（既有状态，本轮未触碰），其 devicectl 隧道恢复需用户解锁近 Mac 或插 USB。证据目录 `iphone18/` 本轮为空。

### 6. 三分类结论与终态

**已真机验证通过**
- 残差 2 终项全部达标：两机五页帧高 30pt（26–34 带内）、frame gap 16.0pt、行盒顶偏 0.33–2.00pt（≤2）、字形净空 16.33–18.00pt（14–18 带内）、跨机差 0.83–1.33pt（≤3）；默认字号字形完整无裁切（像素+裁切图双核）；次级节头无粘连。(e) 双残差至此全项收敛。
- AXL 抽检通过：两机设备/播放器首节头 30 → 59pt 随 Dynamic Type 增高，字形帧内完整、不叠压、截断标签 0；恢复默认字号复核完成（开关 0、探针 60pt）。
- 13/iPad 偏好非诊断键 0 改动（pre→final 仅诊断/SK 运行时键），终态恢复；git HEAD `840cbbfa` 未动。

**AX 已核待手指/实听补验**
- 独立现场项（不属 (e)）：iPad 真双 App Split View 拖拽、原生 VoiceOver 实听、轻滑回弹手指实感、边缘滑动返回手指补验——待用户窗口。

**阻塞未测**
- iPhone 18：用户本轮决定暂缓，待用户窗口（装包、栈列/流光对照、顶距抽检、恢复流光）。
- Apple TV：未配对需 PIN + 实体遥控器，待用户窗口（本轮未动）。

终态：iPhone 13 启动台根（`shot13_final`），栈列 + 跟随系统 + 语言跟随系统 + 默认字号，飞行模式关闭，Nastart 前台。iPad 竖屏启动台根（`shotipad_final`），栈列 + 跟随系统 + 默认字号，Nastart 前台。iPhone 18 未触碰。证据：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-16-top-spacing-recheck4/`（iphone13/ipad 各含启动台、五页顶帧+滚动帧、AXL 全套帧（设置开/关、启动台、设备、我的、播放器及底部帧、恢复探针）、终态帧，每图配同名 XML；`prefs_pre/post/final`、`recheck4_measure.json`、`recheck4_axl_measure.json`）。脚本：Mac `/tmp/recheck4_capture.py`、`/tmp/recheck4_analyze.py`、`/tmp/recheck4_axl.py`、`/tmp/recheck4_axl13_v2.py`、`/tmp/recheck4_axl_analyze.py`；构建日志 `/tmp/recheck4_build2.log`（首试失败日志 `/tmp/recheck4_build.log`）。

## iPhone 18 补装与补采（2026-12-16 19:03 用户连接解锁后执行）

上文 §5 暂缓的 iPhone 18 项，于用户 2026-12-16 19:03 将 iPhone 18 Pro Max（UDID `00008160-001468D401A0000A`，iPhone19,7，usbmux 实测 iOS 27.3 (24C69)，440×956pt）USB 连接 Mac 并解锁后执行。包与 iPhone 13/iPad 现装同为 `30498f7b…`（主程序 SHA-256 `30498f7b247893ba6a3ba0b116139aa23e509e6ce2c05f0ed061842b2e704372`，2026-12-16 15:20:00–15:20:37 CST Xcode 27.2 构建，bundle `com.changliwen.nastart` 0.1.0 (1)，`codesign --verify --deep --strict` 通过）；工作树尖 2026-12-16 15:43 的 LaunchpadConnectionViews 连接页改动未进本包，本轮不处理。证据：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-16-iphone18-install/`（截图前缀 `shot18_`，每图配同名 AX XML；另含偏好/lookup/安装回执与 `analysis-18.json`、`glyph-refined.json`）。

### 1. 保数据覆盖安装与偏好核对

- 安装前：InstallationProxy lookup Path `/private/var/containers/Bundle/Application/2C8A2D2D-76E7-4730-863D-51868F86C33F/Nastart.app`、SequenceNumber 1668、ProfileValidated true（旧包 `59ac87a4…` 据 2026-12-16 上午已验证的安装记录；bundle 可执行文件受沙箱限制不可经 AFC/HouseArrest/CoreDevice 直读，已装包核对口径为包主程序 SHA-256 + devicectl 安装回执 + lookup 三方一致）。HouseArrest 导出偏好 42 键（plist SHA-256 `abae999f…`，脱敏记录 `prefs_pre-redacted.json`，未打印密钥值）：`connect.remembered.host=https://lagransun.cn:5001`、`appearance.launchpadTheme=glassDeck`（流光，实测值；任务简报称清流，以实测为准）、`appearance.themeMode=system`、`connect.remembered.fixed_address=true`、`connect.remembered.self_signed=false`、`debug.nastart.plusOverride=true`。
- 安装：2026-12-16 19:05:38–19:05:44 CST 以 `xcrun devicectl device install app`（USB）保数据覆盖安装成功，回执 installationURL `file:///private/var/containers/Bundle/Application/36ACCE86-24B7-4B78-8EF7-CC09ECD09DCB/Nastart.app/`、databaseSequenceNumber 2472（`devicectl-install.json`）。强退后无参数冷启动，前台 `com.changliwen.nastart`（pid 4166，`shot18_01_launch`）；启动前前台为用户正在用的 `com.tencent.xin`，本轮用户已解锁授权采集，采集期间未再抢前台。安装后 lookup Path 新 UUID `36ACCE86…`、SequenceNumber 2472、ProfileValidated true，终局复查一致。
- 偏好 diff：安装后 42 键（SHA-256 `b30883e0…`），与安装前逐键 diff 仅 `SKSubscriptionStatusUpdatesLastChecked`、`SKTransactionUpdatesLastChecked` 两运行时键变化，**非运行时键 0 改动**；DSM host 域名+端口、主题、显示模式、固定地址、证书策略（self_signed）、Plus override 逐项未变，配对状态未触碰（18 未配对 Agent，符合预期）。

### 2. 三主题启动台对照（浅色，默认字号）

栈列 `shot18_20_launchpad_stack_light`、清流 `shot18_30_launchpad_clean_light`、流光 `shot18_31_launchpad_glass_light` 三图 AX 帧逐项一致：

| 元素 | 三主题帧（x/y/w/h） | 判定 |
|---|---|---|
| NAS 摘要卡 `launchpad.nas.summary` | 16/132/408/60 | 一致 ✓ |
| NAS 名 `DS918+` | 80/152/58/20 | 常规字重字阶帧一致 ✓ |
| NAS 状态 `launchpad.nas.status` | 287/153/40/18 | 一致 ✓ |
| 存储卡 `launchpad.open.networkLibrary` | 16/210/408/60 | 60 高一致 ✓ |
| 需关注入口 `launchpad.clean.attention` | 380/288/44/40「需关注 5 项」 | 一致 ✓ |
| 服务行（DSM/Jellyfin 等） | 16/398/408/60、16/588/408/61 | 一致 ✓ |
| 服务行状态文本（在线/警告） | x358 w29 | 右对齐一致 ✓ |
| 底部 TabBar | 启动台/设备/事项/我的 x25/119/213/307 w108 | 四入口正常、无 iPad 侧栏 ✓ |

主题切换经「我的 → 外观 → 主题路线 → 卡片 → 预览应用」完成，应用后 App 自动回启动台；流光预览无假媒体行（示例为「示例项目/示例分组 · 2 项（仅预览）」）。

### 3. (e) 顶距抽检（栈列浅色，导航栏底 116pt）

| 页面 | 量测 | 判定（~16 / 26–34 / ~16.0 / 14–18） |
|---|---|---|
| 外观与主题首卡（`shot18_26`） | 首卡 y132，顶距 **16.0pt** | ✓ |
| DSM 服务详情首卡（`shot18_21`） | 顶边水平边沿峰值 396px = 132.0pt，顶距 **16.0pt** | ✓ |
| 设备 Section 0「资源」（`shot18_23`） | 帧 y132 h28，frame gap **16.0**，字形净空 **18.33 / 18.67pt** | 帧 ✓；字形边缘超带 |
| 我的 Section 0「账户、外观与播放」（`shot18_27`） | 帧 y132 h28，frame gap **16.0**，字形净空 **18.33 / 18.67pt** | 帧 ✓；字形边缘超带 |
| 播放器设置 Section 0「视频播放」（`shot18_28`） | 帧 y132 h28，frame gap **16.0**，字形净空 **18.33 / 18.67pt** | 帧 ✓；字形边缘超带 |

字形净空口径：@3x 逐行像素扫描（导航栏底 348px），抗锯齿边缘行 403px → 18.33pt，核心行（lum<110 ≥3px）404px → 18.67pt，三页一致。与第四轮对照：13 净空 16.33–16.67pt、iPad 17.50–18.00pt；18 的帧级量（frame gap 16.0、帧高 28 在 26–34 带内）与两机同口径收敛，净空高出 ≤18 口径 0.33–0.67pt（1–2px），源于 iOS 27.3 行盒顶偏 2.33–2.67pt（13/iPad 为 0.33–2.00pt），同包同布局，属系统字形渲染差异而非布局回归。是否再削 1–2px 顶偏（削后 13 净空约降至 15.7–16.0pt 仍在带内）待用户/实现方定夺，本轮登记不擅改。

### 4. 我的页顶栏（流光浅/暗）

像素采样（中位色）：浅色 `shot18_32_mine_glass_light` 状态栏 `#E9E3F1`、标题带 `#EDE1EB`、栏下间隙带 `#EEE1E9`，连续渐变、无纯白 `#FFFFFF` 断层 ✓；深色 `shot18_33_mine_glass_dark` 状态栏 `#2C2A55`、标题带 `#322A52`、间隙带 `#362A50`，连续无白带 ✓。

### 5. 终态恢复与过程注记

- 终态：主题切回流光（glassDeck）、显示模式恢复跟随系统（外观行标签「显示模式、跟随系统」「App 主题、流光」复核），停启动台根（`shot18_34_final_launchpad_glass_system`），Nastart 前台。终局偏好 42 键（SHA-256 `0911a553…`），与安装后 diff 仅 `diagnostics.entries.v1`、`sync.icloud.preferences.v2.localChangeAt`、`sync.icloud.preferences.v2.observation` 三诊断/同步运行时键，主题=glassDeck、themeMode=system、DSM host 域名+端口不变 ✓。
- 过程注记：WDA keepalive 首启出现 `initializationForUITestingDidFailWithError` 超时，经 `pymobiledevice3 developer wda status` 验证可起后重启 keepalive 恢复（19:10:22 `WDA18_READY`，8171 ready:true）；应用主题后一次兜底边缘滑动误入 DSM 详情，随后改用 BackButton 精确导航重采（`shot18_21` 为正式帧，误入帧 `shot18_11` 保留备查）；显示模式切回跟随系统瞬间 AX 树短暂无导航栏，复核后正常返回。未读/未截图/未回传真实密码、DSM 凭据与 TMDB token，未用调试禁区视频，未动 Tailscale/A1；git HEAD 保持 `840cbbfa`，本章节仅追加回执、未提交。

### 6. 结论

**已真机验证通过**
- 保数据覆盖安装至 `30498f7b…`（与 13/iPad 同包），偏好非运行时键 0 改动，DSM 域名+端口、证书策略、Plus 门控、配对状态未变；终态流光 + 跟随系统 + 启动台根。
- 三主题启动台结构逐帧一致：NAS 名常规字阶帧、摘要/存储卡 60 高、状态右对齐、需关注入口一致，TabBar 四入口正常。
- 首卡顶距：外观与主题、DSM 服务详情均 16.0pt；节头页帧高 28（带内）、frame gap 16.0，与 13/iPad 同口径收敛。
- 我的页顶栏流光浅/暗均连续无纯白断层。

**登记待定夺**
- 字形净空 18.33/18.67pt 边缘超 ≤18 口径 1–2px（iOS 27.3 行盒顶偏差异，帧级无差异）；是否再削 1–2px 顶偏待用户/实现方定夺。

**阻塞未测**
- 无。iPhone 18 本轮待验项清零（AXL 大字号本轮未在 18 抽检，13/iPad 第四轮已覆盖；如需可另行补采）。
