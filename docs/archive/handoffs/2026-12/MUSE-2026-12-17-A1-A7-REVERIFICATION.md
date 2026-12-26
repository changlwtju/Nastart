# Nastart A1–A7 真机复验回执（2026-12-17）

交接：[CODEX-2026-12-17-A1-A7-MEDIA-UI-CLOSEOUT.md](CODEX-2026-12-17-A1-A7-MEDIA-UI-CLOSEOUT.md)。上一批基线包 iOS `a3d307e0…`，证据见 `MUSE-2026-12-17-MEDIA-HEADERS-THEME-PREVIEW-VERIFICATION.md`。已收敛项沿用前批证据不重测：三主题启动台同构、子页顶距 frame gap 16.0、正式主题预览对比度、iPad 横屏 AXL 连接横幅。18 解锁补采、电视遥控、AirPlay 实声、真双 App Split View、Plus 按各自窗口接续，不在本轮。

## 构建与包身份

- 源码：HEAD `840cbbfa85097fcba68008309717a32892939b79` + 全部未提交改动（git status 57 项：37 M、20 ??，含新增 `MediaReadableInk.swift` 等）；源码指纹 `find ios tvos -name '*.swift' | sort | xargs shasum | shasum`（347 文件）= `863c02462e4a9867922d6d0259df64f851eb6efd`；构建前最新 Swift mtime 距构建约 73 分钟，源码静默。
- 构建：Mac GUI Terminal，2026-12-17 09:05:32–09:06:28 CST，`scripts/xcodebuild_nastart.sh build -scheme Nastart -configuration Debug -destination generic/platform=iOS -allowProvisioningUpdates`，exit 0 BUILD SUCCEEDED。
- 包：`~/Library/Developer/Xcode/DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/Build/Products/Debug-iphoneos/Nastart.app`（0.1.0/1，`com.changliwen.nastart`）；主程序 SHA-256 `9f9f526b98c43a3280c993a7448243d7bb05a2fe04deab4e940081349d092620`；CDHash `3407c1210a381f526b1adf907e2c23f5283a23a8`。
- 签名：`codesign --verify --deep --strict` rc=0；逐库 `--strict` 28 库 0 失败（仅记录）；描述文件 2026-12-20T02:03:29Z 到期，含 iPad/13/18 三台 UDID。
- 已装身份口径：非越狱 iOS 不开放已装 Mach-O 字节回读；以构建包 SHA + codesign 封印预检 → installd `VerifyingApplication → InstallComplete` 封印校验 → installation_proxy bundle Path UUID 变更 + SequenceNumber 递增为验证链（两台均满足）；13 的 IPA 内主程序 SHA 与构建包逐字一致。
- tvOS 本轮未装（电视休眠，遥控窗口另行）。

## 交接 9 项 iPad 全集失败与本轮范围

9 项为侧栏旧标识（`ToggleSidebar`）、窗口宽度基准、窄窗分栏预期、竖屏窗口未达窄窗、音频队列像素条带、发现页滚动位移门槛等断言/前提类失败，不直接命中 A3/A5/A4 定点路径（定点用例在交接中均通过）。本轮真机复验中侧栏切换、选中值迁移、AX frame 均无异常，AXL 下侧栏项 y 随滚动浮动（190–347）但始终 AX 可达，未见布局失效；AudioStation/Navidrome 页面在真机横屏下正常渲染与采样。

## 逐台覆装与偏好结论

### iPad A16（00008120-000865400C920032，iPad15,7，iPadOS 27.2.1，USB connected）
- devicectl install 09:08:08–09:08:13 rc=0；lookup Seq 1844→1860，bundle Path 变更，容器迁移数据保留；强退重开前台 `com.changliwen.nastart`，启动台根截图+AX 已存。
- 偏好 40→40 键，增删 0，变更 3 项全运行时键（SK 两个 LastChecked、`diagnostics.entries.v1`），非运行时改动 0，通过。
- 账号已保存；DSM 会话沿用 `http://192.168.1.64:5000`（用户定夺基线），详情只读在线；`self_signed=False` 未变；无 Agent 配对键（未配对基线）。AX 树中存在不可见「Agent 配对、已连接」元素（vis=false），偏好无配对键，未做任何配对变更，仅登记。

### iPhone 13（00008110-001E543122E0401E，iPhone14,5，iOS 16.3.1，USB usbmux + WDA 8168）
- 失败登记（已恢复）：首次 ideviceinstaller IPA 安装停滞于 Installing（09:11:02–09:17:52，Seq 未变 20756，无部分安装），终止客户端后 WDA 终止旧 App，改 ios-deploy `--justlaunch` 重装：`VerifyingApplication [70%] → InstallComplete [100%]`；lookup Seq 20756→20772，bundle Path 变更，数据保留。IPA SHA-256 `abe93a62c13cc9811c1cbafa4eba100e9f917aeae0cbbe12428f21a2f6f37cf2`。
- 偏好 48→48 键，增删 0，变更仅运行时键 `diagnostics.entries.v1`，非运行时改动 0，通过。
- 账号存在；DSM 会话沿用 `https://lagransun.cn:5001`，详情只读在线；`self_signed=True` 未变；无 Agent 配对键（未配对基线）。

## iPad A3/A5/A4 复验（09:21–10:21 CST，横屏 1180×820，WDA iproxy 8170）

### A3 主题画廊冻结：通过（默认字号 + AXL 两轮）
- 默认字号：我的→外观→启动台主题→流光→主题预览→应用主题→切回启动台（侧栏启动台 val=1）；侧栏 设备→事项→我的 直达画廊（导航栈保留），流光「正在使用」、滚动位置 100% 保留；点卡→主题预览即时响应，Back→画廊，双向滚动哈希均变，Back→外观；二次跨区 设备→事项→我的→画廊→Back→外观。静态双截图字节相同属静止页正常，无冻结。证据 `ipad_a3_00`–`19`。
- AXL：开关 0→1（AX val=1），滑杆 setValue 1.0=100%+右端点按保持 100%；生效复核行高：设置 61→95pt、Nastart 侧栏 56→75pt、外观 60→131/134pt。同一全路径复跑无冻结（`ipad_a3_axl_00`–`26`）；恢复开关 1→0 回读 val=0，侧栏行高回 56pt。

### A5 许可列表返回：通过
- 展开态：原生 BackButton (298,32,45,44)「我的」与 `ipad.sidebar.collapse` (228,42,44,44) 交叠 0（间隔 26pt）；收起态：BackButton (10,32,44,44) 与 `ipad.sidebar.toggle`（sidebar.left）(70,36,43,36) 交叠 0（间隔 16pt）；两者 acc/enabled 均为 true。点 toggle 侧栏展开且仍停许可列表；点 Back 回「我的」根；重新进入许可列表成功。证据 `ipad_a5_00`–`07`。

### A4 许可详情性能：通过（查询口径）
- FFmpegKit GPL v3：点行→首段谓词查询 0.66s、点按到首段可见 1.82s，复测 0.63/0.66/0.66s，均 ≤5s；段落元素查询（8 节点）2.82s。
- 全文 `/source` 16.48/16.59/16.01s（160,676 字符）完成无超时。口径注记：许可列表 17.3s、画廊 16–17s、设置 App 1.3–1.9s——全文 `/source` >5s 为 Nastart 全页一致的 WDA 快照开销，GPL 页不突出；按交接「首段 AX 查询」口径（模拟器终版 1.40s）真机 0.66s 通过。两口径均登记。
- 段落：`mine.licenses.notice.paragraph.0–126` 共 127 段无缺号，最大 768 字符（恰达上限），超限 0，总字符 34,903；顶部树内仅物化 8 段（懒加载成立）。明细 `ipad_a4_paragraph_stats.json`。
- 复制：`mine.licenses.copy_notice` 点按后应用内粘贴到启动台搜索框得 35,147 字符（含 GNU 头、END OF TERMS、why-not-lgpl 尾链），随后取消搜索、字段清除，未粘贴到外部应用、未回传全文；长按段落出「拷贝/查询」菜单，局部选取可用。
- 滚动 0%→100%（28 页），末段 126 尾链 `why-not-lgpl.html` 可见，再滑字节不变；Back 回列表两次成功。证据 `ipad_a4_01`–`12`。
- 原生 VoiceOver 实听未执行，登记待用户现场（本轮以 127 个可达段落节点为口径）。

## A1/A2 对比度复验（13 与 iPad，流光浅/深）

方法：按 AX StaticText 帧裁剪截图（13 scale 3、iPad scale 2）；背景主色＝帧内量化主色簇中位数；前景＝与背景亮度差 >0.18 的候选字形像素中最大量化簇中位数；最不利背景＝字形包围盒（+3pt 边距）分 6 条带取非字形像素主色比值最小者；WCAG 相对亮度；普通小字 ≥4.5 通过。校验：次级墨色采样与源码 `MediaReadableInk.secondaryRGB` 浅 (0.34,0.33,0.31)/深 (0.80,0.79,0.77) 几乎逐值吻合。全量 62 点位（FAILS=[]）见证据 `contrast_samples_a1a2a7.txt/.json`。

结论：全部点位 PASS。上一批失败值对照：A1 概览副标题（浅 3.33–4.00/深 3.64–4.22）→ 现 5.77–6.20；A2 FLAC/播放全部（浅 2.58–2.60/深 3.24–3.30）→ 现 5.87–7.96；Jellyfin 年份 3.15 → 5.91–7.72；Navidrome 计数 3.24/歌手 3.11 → 5.80–6.99。

### iPhone 13（竖屏，最不利比值，前景/背景 RGB）

| 点位 | 浅色 | 深色 |
|---|---|---|
| 概览·目录统计副标题「2,304 个视频文件」 | (89,83,75)/(250,226,214) 6.12 | (204,201,195)/(89,61,78) 5.77 |
| 概览·音频副标题「兼容转码 · 音乐库」 | (89,83,77)/(250,227,219) 6.17 | (204,201,195)/(88,55,78) 6.14 |
| 概览·媒体库节头 | (87,84,78)/(242,224,226) 5.94 | (204,201,195)/(61,42,75) 7.79 |
| 概览·Jellyfin 副标题 | (89,83,75)/(250,226,215) 6.12 | (204,201,195)/(91,56,76) 6.01 |
| 专辑·播放全部（转码 MP3） | (110,51,37)/(250,227,220) 7.90 | (253,196,167)/(88,55,78) 6.58 |
| 专辑·FLAC 标签 | (110,51,37)/(251,226,214) 7.84 | (253,196,167)/(92,56,76) 6.41 |
| 专辑·歌手 | (89,83,77)/(250,227,219) 6.17 | (204,201,195)/(88,55,78) 6.14 |
| Jellyfin 网格年份 | (89,83,77)/(247,222,215) 5.92 | (204,201,195)/(71,41,69) 7.61 |
| Jellyfin 详情日期 | (236,233,233)/(71,35,40) 11.31 | (236,233,233)/(54,27,28) 13.08 |
| Jellyfin 详情编码 | (247,246,246)/(93,92,93) 6.17 | 6.17 |
| Jellyfin 详情标语 | (156,158,161)/(39,43,37) 5.36 | (153,155,158)/(30,34,29) 5.79 |
| 收藏空态·说明（A7） | (87,84,78)/(241,222,212) 5.80 | (204,201,195)/(74,50,68) 6.94 |
| 收藏空态·标题 | (0,0,0)/(249,220,206) 16.16 | (255,255,255)/(80,41,62) 12.15 |

### iPad A16（横屏）

| 点位 | 浅色 | 深色 |
|---|---|---|
| 概览·目录统计副标题 | (87,84,78)/(250,227,220) 6.14 | (204,201,195)/(88,55,79) 6.13 |
| 概览·音频直通副标题 | (87,84,78)/(246,229,227) 6.19 | (204,201,195)/(82,56,83) 6.20 |
| 概览·媒体库节头 | (87,84,78)/(236,226,238) 5.99 | (204,201,195)/(53,42,81) 7.94 |
| 概览·Jellyfin 副标题 | (87,84,78)/(250,227,220) 6.14 | (204,201,195)/(84,56,83) 6.15 |
| 概览·Navidrome 地址副标题 | (87,84,78)/(248,228,222) 6.16 | (204,201,195)/(84,56,82) 6.16 |
| 专辑·播放全部（音频直通） | (110,51,37)/(245,229,228) 7.96 | (253,196,167)/(82,56,83) 6.65 |
| 专辑·FLAC 标签 | (38,87,58)/(241,228,221) 6.73 | (150,228,176)/(79,72,85) 5.87 |
| 专辑·歌手 | (87,84,78)/(245,229,228) 6.18 | (204,201,195)/(76,57,88) 6.25 |
| Navidrome 分类计数「33」/「100+」 | 6.26 / 6.19 | 6.38 / 6.22 |
| Navidrome 专辑卡歌手 | (87,84,78)/(241,222,212) 5.80 | (204,201,195)/(75,49,67) 6.99 |
| Navidrome 曲目组头「曲目（10）」 | (87,84,78)/(240,225,230) 5.97 | (189,188,182)/(58,42,77) 6.82 |
| Navidrome 曲目歌手 / FLAC | 6.19 / 6.16 | 6.24 / 6.14 |
| Jellyfin 网格年份 | (87,84,78)/(244,223,222) 5.91 | (204,201,195)/(64,42,73) 7.72 |
| Jellyfin 详情日期 | (236,236,234)/(61,74,45) 8.01 | (236,236,234)/(66,79,49) 7.41 |
| Jellyfin 详情编码 | (246,246,246)/(80,89,70) 6.80 | 6.80 |
| Jellyfin 详情标语 | (155,157,162)/(36,39,37) 5.56 | (152,154,159)/(28,31,30) 5.90 |
| 收藏空态·说明（A7） | (87,84,78)/(236,223,215) 5.79 | (204,201,195)/(70,54,70) 6.77 |
| 收藏空态·标题 | (0,0,0)/(252,219,204) 16.14 | (255,255,255)/(78,45,64) 11.84 |

## A6/A7 复验

- A6 搜索 Back：PASS（两台浅/深各一次点按回退成功）。13：原生返回 Button「Jellyfin」帧 (0,47,99×44) acc/en=true（iOS 16 上 WDA name=BackButton 查无此名，系统命名差异），AX 帧点按回退主页。iPad：BackButton (298,32,45×44) acc/en/vis=true、WDA rect 一致、元素点按回退；常显搜索栏 SearchField (308,86,852×58)、导航栏高 122，常显搜索栏+可见导航栏修复确认。
- A6 AX 标识 `media.item.info/actions`：阻塞（非失败）。两台回退片架（Radarr→媒体资源库→电影/继续观看）均为空（占位「需要接入对应服务的媒体库 API 后显示内容」），无条目可进 MediaItemDetailView，WDA 查两标识均无；源码标识存在（LaunchpadMediaLibraryViews.swift:441/457）。真机 AX 定位待有回退条目时补验。
- A6 13 节头高度：PASS。`network.library.section` 帧 (16,213,358×56)，字形顶偏 23.33pt、字形高 19.67pt、到首卡 pitch 56（浅/深同帧）；上一批 35pt 已修复，≥40。iPad 节头帧 860×57，字形顶偏 24.5pt、高 18.5pt。
- A7 收藏空态：PASS。说明文案前景为可读次级色（浅 (87,84,78) 归一 (0.34,0.33,0.31)、深 (204,201,195) 归一 (0.80,0.79,0.77)，与 secondaryRGB 逐值吻合），最不利比值 5.79–6.94；标题主色 11.84–16.16。
- A7 死代码：PASS。`grep -rn commandPreviewMeter ios tvos` 零命中；build.log 零命中，844 条 warning 为第三方包既有（UDFRead 等 C 精度警告抽查确认）；画廊插图保留（LaunchpadThemePreviewArtwork 定义 MineView.swift:772、实例化 :616）。

## 阻塞与待现场登记

- iPhone 13 Navidrome 未登录：服务详情→媒体资源库进「连接音乐服务」登录页（服务地址已填、连接并登录禁用），按约束未输凭据；Navidrome 三项在 13 未测，iPad 已全项覆盖。失败登记格式：设备 iPhone 13 / iOS 16.3.1 / 默认字号 / 竖屏 / 流光 / 包 9f9f526b…；复现：启动台→Navidrome 服务→媒体资源库；证据 `13_a6a7_*` 相关截图。
- 回退片架无条目，`media.item.*` 真机 AX 定位不可达（见 A6）。
- 原生 VoiceOver 实听待用户现场（A4 以 127 段可达为本轮口径）。
- Jellyfin 两台均为已登录态，全程未登录/登出、未播放视频、未触碰凭据/DSM 地址端口/Tailscale/A1。
- Mac 可用磁盘约 4.2 Gi（构建未受阻，未做清理）。

## 终态

两台终局：流光 + 跟随系统 + 默认字号，停启动台根（`13_a1a2_51_final_launchpad_root`、`ipad_a1a2_51_final_launchpad_root`）；外观行回读「显示模式、跟随系统」「App 主题、流光」；iPad 横屏、侧栏行高 56。偏好 diff（装后→终局）：两台仅 3 键变化——`appearance.launchpadTheme` commandCenter→glassDeck（本轮按要求切流光）、`diagnostics.entries.v1`（运行时日志）、`sync.icloud.preferences.v2.observation`（运行时观察）；host 不变（13 `https://lagransun.cn:5001`，iPad `http://192.168.1.64:5000`）；键数 48/40 不变。通过。

## 证据

`~/Library/Application Support/Nastart/DebugEvidence/2026-12-17-a1a7-reverify/`（440 个文件，截图与同名 AX XML 配对）：SUMMARY、build.log、指纹/HEAD/git_status、codesign/CDHash、两台 pre/post/final 偏好与 diff、lookup、安装日志、Nastart-a1a7.ipa、`ipad_a3_*` 55 对、`ipad_a5_*` 8 对、`ipad_a4_*` 18 张 + `ipad_a4_paragraph_stats.json`、`contrast_samples_a1a2a7.txt/.json`（62 点位）、`SUMMARY_a1a2a6a7_reverify.txt`、`SUMMARY_ipad_a3a5a4_reverify.txt`、两台 `*_a1a2_*` 与 `*_a6a7_*` 截图。
