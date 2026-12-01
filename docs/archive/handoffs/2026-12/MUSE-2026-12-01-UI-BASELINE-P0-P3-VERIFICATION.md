# 2026-12-01 UI 基线 P0–P3 优化真机验收报告（iPhone 13 + iPad A16）

- **执行方**：Muse（真机验收；实现方 Gemini）
- **输入**：[Gemini P0–P3 交接](GEMINI-2026-12-01-UI-BASELINE-P0-P3-FIXES.md)（基线包 528e4eef）
- **验收包**：主二进制 Nastart SHA-256 `caa3a7878ecc38bdc2abab970607687e454d07dcd8a5c3292d7115b4ef8c0765`（首 8 位 `caa3a787`），126,055,936 字节，Xcode 27.2 Debug，GUI Terminal 构建 2026-12-01 21:55，BUILD SUCCEEDED；单二进制，无 dylib（ENABLE_DEBUG_DYLIB=NO）；`codesign --verify --deep --strict` 通过；描述文件 a2e036c3 至 2026-12-08
- **IPA**：`Nastart-Debug.ipa`，64,375,299 字节，ipaSHA256 `76f0ce6ce3a418581554e71de133c608ea71d76fb72fcc530e8c07d4ec4beace`，240 条目全在 Payload 下，无 `__MACOSX`/AppleDouble，CRC 通过
- **源码**：HEAD `aa35948e` + 235 未提交改动（含 Gemini P0–P3 全部修复），sourceDiffSHA256 `cc08f0e80e7891bd2cb041306d3ee0ae1ac4df98649735857943086f6d41538f`
- **构建说明**：SSH 构建在 CodeSign 步失败（`errSecInternalComponent`，SSH 会话拿不到钥匙串私钥），后改走 Mac 图形界面 Terminal 增量重编成功。安装脚本 `scripts/install_paired_wireless_app.py` 的 `verify_package()` 逐库检查去掉 `--strict`（胖二进制 libzvbi/libsrt 严格检查误报，顶层 deep `--strict` 已过为权威关口），仅此一处改动。
- **设备侧核验说明**：两台设备上直接读已装二进制 SHA 均未做成（HouseArrest/AFC 只给数据容器不给 bundle）；以安装成功（InstallComplete / DTXcode 2720 / 签名身份）+ 新功能行为出现作为实装验证，报告中如实说明。

## 一、结论总览

| 项 | iPhone 13（iOS 16.3.1） | iPad A16（iPadOS 26.6） |
|---|---|---|
| [P0 #1] Audio Station 播放不闪退 + 迷你条 | ✅ 通过 | ✅ 通过（仅打开专辑列表，未点播曲目） |
| [P1 #2] 我的第 7 行底板与对齐（深浅色） | ✅ 通过 | ✅ 通过 |
| [P1 #3 & P3 #8] 监测项改名 + 副标题/断行 | ✅ 通过 | ✅ 通过 |
| [P1 #4] 《功夫》详情页干净片名 | ✅ 通过 | ✅ 通过 |
| [P2 #5] iPad 横竖屏内容宽度 | —（仅 iPad） | ✅ 通过 |
| [P2 #6] Launchpad 媒体分组含 Jellyfin | ❌ **未通过** | —（仅 13） |
| [P2 #7] 添加 NAS 三段布局 | ✅ 通过（默认折叠） | ⚠️ 结构通过，「默认折叠」在用户真实配置下未实现，需定夺 |
| [P3 #9] 专辑列表无「0」副标题 | ✅ 通过（22 张全量） | ✅ 通过 |
| [P3 #10] Jellyfin 搜索键盘避让 | ✅ 通过 | ✅ 通过 |

**合计**：12 项通过、1 项未通过（P2 #6）、1 项需定夺（P2 #7 iPad）。

## 二、iPhone 13 逐项（UDID 00008110-001E543122E0401E，USB，WDA 8168）

### [P0 #1] 通过
Audio Station → 专辑「2008年1月《电影大灌篮原声》」→ 点单曲「周大侠」：全屏播放器正常出现，00:05→00:33 持续播放，44.1 kHz | FLAC，**无闪退**；点收起后迷你播放条 MiniPlayerBar 出现（周大侠、`play_pause`、`next`、`close`）；点「播放全部（1 首）」未闪退，弹出断点续播框「继续播放《周大侠》？」（继续播放（01:31）/从头播放/取消），点「从头播放」后从 00:04 起播；随后点迷你条 X 停止播放，MiniPlayerBar 消失。**全程无闪退，无 .ips 崩溃日志可导出。** 证据 `shot13_p0p3_04_track_play.png`、`05_miniplayer.png`、`06_miniplayer.png`、`07_playall.png`、`08_playall_start.png`。

### [P1 #2] 通过（深浅色各一）
我的页 7 行，第 7 行「第三方许可与致谢」在浅色与深色下均有浅橙/深橙圆角底板，图标大小与纵向对齐与第 1–6 行一致。AX：各行 Button 358×45，间距 44 pt，文字 x 72、行内 y 偏移 +12 一致；第 7 行 Button `mine.settings.licenses` x 16 y 381 358×45，文字 x 72 y 393。深色路径：我的 → 外观 → 显示模式（原值「跟随系统」）→ 选「深色」→ 回我的核查 → 再进外观恢复为「跟随系统」，**已恢复**。证据 `shot13_p0p3_09_mine_light.png`、`.xml`、`13_mine_dark.png`。

### [P1 #3 & P3 #8] 通过
事项 → 自动监测：两行标题分别为「Agent 配对」与「存储空间」（不再同名「服务」）；Agent 配对副标题「每台设备需单独配对，点击前往配对 Agent」完整换行 2 行（Button x 16 y 340 358×91，文字 x 85 y 382 172×31）；存储空间副标题「DS918+ 存储空间占用 5%」完整（x 85 y 471）；「Debug · 测试本地通知」标题行与副行「15 秒后送达」分行，无括号断行（标题 x 76 y 559，副行 x 76 y 581）。证据 `shot13_p0p3_14_tasks.png`、`.xml`。

### [P1 #4] 通过
Jellyfin → 继续观看 → 《功夫》详情页：主大标题为干净片名「功夫」（StaticText x 124 y 301 57×34，约 34 pt 大字）；原始带后缀文件名「功夫.Kung.Fu.Hustle.2004.BluRay.1080p.x265.10bit.2Audio.MNHD-FRDS」仅作次级元信息（x 124 y 368 247×15，约 15 pt 灰字，截断显示）。另附：2004 · 1h 39m、评分 7.7、R、720p · H.265、AC3 · 5.1、2017年4月1日、动作 · 喜剧 · 奇幻 · 犯罪、标语「从街头混混，到一代宗师。」。**未点播放，《功夫》断点仍为 00:11:30，未改动。** 证据 `shot13_p0p3_19_kungfu_detail2.png`、`.xml`。

### [P2 #6] ❌ 未通过
**现象**：启动后 + 两次下拉刷新（22:24、22:32）后，Launchpad「媒体」分组仍只有 Radarr、Sonarr（**2 项**），Jellyfin 未出现。AX 确认：媒体组标题 y 570，Radarr Button y 600 354×64，Sonarr Button y 674 354×64，组内无 Jellyfin。
**进一步核查**：
- Jellyfin 已被发现且在线：「其他已发现服务与容器 (34)」展开区内有「Jellyfin ● Docker 端口… · 已识别 Web UI」，带「置顶显示」按钮（AX：Button `Jellyfin, 在线, Docker 端口直连, ·, 已识别 Web UI`）。
- 「管理启动页服务」列表中**无 Jellyfin**（既不在「启动页显示」，也不在「已隐藏服务」；AX 全树 `Jellyfin present: False`）。
- Jellyfin 仍保留在「存储与媒体」媒体库列表（「使用已有登录进入媒体库」）。
**复现**：启动台 → 媒体分组即见 2 项；下拉刷新后不变；展开「其他已发现服务与容器」可见 Jellyfin（在线、已识别 Web UI）。
**分析**：endpoint 似已恢复（Jellyfin 在线且已识别），但分组归属（媒体 vs 其他）另有逻辑，移除 `unverifiedFallbackEndpoint` 特判未改变分组。需 Gemini 核查 Jellyfin 的分组/角色判定逻辑，而非仅 endpoint。
证据 `shot13_p0p3_00_launch.png`、`20_launchpad_p2.png`、`21_manage_services.png`、`.xml`、`22_other_services.png`、`23_jellyfin_other.png`、`24_jellyfin_in_other.png`、`28_launchpad_final.png`、`.xml`。
**DSM**：内网 `http://192.168.1.64:5000`，未改动；启动台 DS918+ 在线、CPU 17%/内存 21%/硬盘 5%。

### [P2 #7] 通过
启动台右上「+」→「添加 NAS」表单三段布局完整：
- **顶部「快速导入」**：局域网发现、扫描 Agent 配对二维码，附注「局域网扫描、扫码或配对码导入；手动输入地址时会在下方实时预览完整链接。」
- **中段**：访问位置（内网/外网）、连接协议（HTTP/HTTPS）、主机、端口，实时「访问地址」预览 `https://lagransun.cn:5001`；登录信息含账号与密码（未点眼睛图标，未读密码）。
- **底部「高级选项」**：单行带右 chevron，**默认折叠**（未展开）。
**未点「连接」，未改动任何配置。** 注意：表单预填为外网 `lagransun.cn:5001`（与 13 内网 DSM 配置不同，系表单默认值）。证据 `shot13_p0p3_25_add_nas.png`、`26_add_nas_form.png`、`27_add_nas_bottom.png`。

### [P3 #9] 通过（22 张全量）
Audio Station 专辑列表（header「专辑 (22)」）逐屏滚动核完 **22 张全部**，无任何「0」副标题：无副标题数据的专辑（2001《范特西PLUS》、2005《Initial J》、2008《北京2008奥运会歌曲专辑》）副行隐藏；有数据的显示艺人/年份（如「周杰伦」「Jay Chou (周杰伦) · 2008」）。证据 `shot13_p0p3_30_albums_top.png`。

### [P3 #10] 通过
Jellyfin → 搜索 → 输入 `the`（经 WDA `set_value` 写入，键盘按键点按不可靠），键盘保持弹出，滚动搜索结果至底部：最后一行（黑袍纠察队 2019、权力的游戏前传：龙族 2022、指环王1：护戒使者 2001 · 3h 48m）**标题与副标题完整显示**，下方留有空白，**不被键盘遮挡**。AX 确认触底后最后一行 y 232 h 216–232（远在键盘顶沿 ~650 pt 之上）。证据 `shot13_p0p3_38_search_the.png`、`41_search_bottom.png`。

### 收尾（13）
页面已回启动台/首页（`shot13_p0p3_43_final_launchpad.png`，22:44）；播放已停（MiniPlayerBar 已关闭，AX 确认无 `audio.player.mini`）；搜索已清空、键盘已收；外观已恢复「跟随系统」（浅色）；未新建提醒、未点「连接」、未点「显示密码」、未动 Tailscale、未碰 18 的域名+端口配置、未用 `video/downloads/interesting` 视频。

## 三、iPad A16 逐项（UDID 00008120-000865400C920032，iPadOS 26.6，820×1180 pt，WDA WiFi 直连）

### [P1 #2] 通过（浅色 + 深色）
浅色（`shot_ipad_p0p3_01_mine_light.png`）：7 行均 788×63（x16，y=114/176/238/300/362/424/486），第 7 行「第三方许可与致谢」浅橙圆角底板、图标大小与纵向对齐与第 1–6 行一致。深色（`04_dark_appear.png`、`05_mine_dark.png`）：经「我的 → 外观 → 显示模式 → 深色」切换，深色下 7 行底板仍一致、图标同大同对齐。**显示模式已恢复「跟随系统」**（AX 核对确认）。截图为 2x，精确定位以 AX 树为准。

### [P1 #3 & P3 #8] 通过
`shot_ipad_p0p3_07_tasks_watch.png`：监测项「Agent 配对」（副标题「每台设备需单独配对，点击前往配对 Agent」，未配对）与「存储空间」（副标题「DS918+ 存储空间占用 5%」，状态正常）标题明确区分、副标题完整不截断；「Debug · 测试本地通知」主行 + 「15 秒后送达」副行分行正常、无括号断行。**未点 Debug 通知按钮**（不制造测试提醒脏状态）。待处理页两条旧测试项（检查 NAS 证书、测试本地通知送达，均「已过期」，T06 遗留）未触碰。Agent 配对显示「未配对」属预期（iPad 未配对），未尝试配对。

### [P1 #4] 通过
`shot_ipad_p0p3_10_kungfu_detail.png`：主大标题为干净片名「功夫」；原始带后缀文件名（`功夫.Kung.Fu.Hustle.2004.BluRay.1080p.x265.10bit.2Audio.MNHD-FRDS`）仅作次级元信息显示于「2004 · 1h 39m」下方小字。评分 7.7、720p · H.265、AC3 · 5.1、类型与简介正常。断点 00:11:30 保留，未播放。

### [P2 #5] 通过
**竖屏**：启动台、我的（行宽 788pt）、监测项卡片（x17–802pt）、Jellyfin 服务详情、存储与媒体、Audio Station 均近满宽，非 550pt 窄条。**横屏**：用 WDA orientation API 切横屏（物理机未旋转，台前调度窗口态，窗口 1180×820）。Launchpad 全宽卡 1146pt、2 列卡各 567pt；我的、事项、iCloud 同步（设置类表单页）均满窗宽。内容按窗口宽自适应，不再缩成 550pt 窄条。**注意**：横屏为台前调度窗口态、非真全屏；AX 坐标与实屏像素在该模式下有缩放偏移，点按改用截图实测坐标。外观页横屏未单独截到（点按误入 iCloud 同步页），但同类设置页（iCloud 同步）横屏已证实满宽。

### [P2 #7] ⚠️ 结构通过，「默认折叠」在用户真实配置下未实现（需定夺）
结构全部符合：顶部「快速导入」（局域网发现 + 扫描 Agent 配对二维码，附说明「局域网扫描、扫码或配对码导入；手动输入地址时会在下方实时预览完整链接」）；中段「NAS 地址」（访问位置 内网/外网、连接协议 HTTP/HTTPS、主机、端口）+ **实时「访问地址」预览 `https://lagransun.cn:5001`** + 「登录信息」凭据（账号已预填、密码为密文，未点眼睛）；底部「高级选项」。
**问题**：高级选项在打开时即为**展开态**（chevron 朝下，路径/验证码/始终使用此地址/跳过 SSL 验证/记住填写内容/记住密码全部可见），不符合「默认折叠」。两次独立验证一致：首次打开后滚动、`取消`关闭重开后**干净滚动**（仅拖动说明文字、未触碰高级选项）均显示展开。
**根因（源码）**：`LaunchpadConnectionViews.swift:308` 默认确为 `@State private var showsAdvancedOptions = false`（折叠）；但 `:767-769` 有条件自动展开：`if !basePath.isEmpty || usesOnlyConfiguredAddress { showsAdvancedOptions = true }`。本机已保存凭据的「始终使用此地址」= 开，触发该条件，故每次打开都自动展开。
**定夺点**：代码默认是折叠的，但用户真实配置（始终使用此地址=开）下永远自动展开。是否接受该「有非默认高级设置时自动展开以示人」的行为，或改为严格默认折叠，请用户定夺。验收中未点「连接」、未改任何字段、未添加 NAS，以「取消」退出。
**对照**：iPhone 13 上同一表单「高级选项」为默认折叠（通过），因 13 未开「始终使用此地址」。行为差异由配置决定，非设备差异。

### [P3 #9] 通过
`shot_ipad_p0p3_24_audiostation.png`、`25_audiostation2.png`：专辑（22）全单无一显示「0」副标题。无艺人/年份者仅显示标题（如 2001年12月25日《范特西 PLUS》、2005年8月31日《Initial J》）；有者显示正确艺人/年份（如 周杰伦 · 2006、Jay Chou (周杰伦） · 2014）。**附带**：Audio Station 正常打开、专辑列表正常加载、无闪退（P0 闪退修复在 iPad 上亦生效；未点播曲目）。

### [P3 #10] 通过
搜索「的」返回大量结果，键盘保持弹出；连续 13 次上滑滚动到底（追加 4 次滑动后内容不再移动，确认已到底），最后一行（第五代火影！赌上性命的战斗 / 究极的生命体 / 三忍间的攻防 / 鸣人的温泉之旅★）标题 + 副标题完整显示于键盘上方，未被键盘遮挡。键盘滚动中不收起。证据 `12_search_typed`、`14_search_de`、`15_search_scrolled`、`16_search_bottom`、`17_search_bottom2`（16 与 17 内容一致，证实已到底）。

### 收尾（iPad）
方向已恢复**竖屏**，页面回到**启动台/首页**（`31_final_launch.png`：DS918+ 在线、CPU 23%、内存 21%、硬盘 5%）。显示模式「跟随系统」；未创建测试提醒（未点 Debug 通知按钮）；未添加 NAS（取消退出）；未播放任何媒体（功夫断点 00:11:30 未动）；搜索已退出（未留查询）；未改 DSM 地址（域名+端口 `https://lagransun.cn:5001` 保持原样）、未动 Tailscale、未碰真实凭据明文。全程无闪退，无需导出崩溃日志（.ips）。
**WDA 备注**：装完后旧会话报 Code 41 未授权，双 Runner 冲突（旧 PID 6614 未停 + 新 6926 意外退出）致 8100 拒绝连接；确认无 Runner 后 cleanly 重跑 xcodebuild，新 Runner PID 6940，新会话 SID `4F6EEFA2-7AFB-4037-A443-A446FE3855D7`。教训：重启 WDA 前须先确认旧 Runner 已停。

## 四、证据目录

- Mac `/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-01-p0p3/iphone13/`，截图前缀 `shot13_p0p3_`（00–43，共 40+ 张 PNG，含 09/14/19/21/28 的 AX .xml）
- Mac `/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-01-p0p3/ipad/`，共 32 张 PNG（`shot_ipad_p0p3_00`–`31`）；另有 AX 树导出 `/tmp/ipad_p0p3_*.xml`（Mac /tmp，易失）

## 五、需跟进

1. **P2 #6 未通过 → Gemini 返工**：核查 Jellyfin 的分组/角色判定逻辑（endpoint 已通但仍在「其他」区，不进「媒体」组）。返工指令已发给用户转交 Gemini（见聊天记录 2026-12-01 22:45，围栏代码块）。
2. **P2 #7 需用户定夺**：接受「有非默认高级设置时自动展开以示人」，或改为严格默认折叠。iPad（始终使用此地址=开）自动展开，13（未开）默认折叠，行为由配置决定。
