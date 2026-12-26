# Nastart 统一音频功能与输出验收表

2026-12-17 **队列编辑删除**。iPad 横竖屏和 iPhone 13 的减号、10 秒暂停进度、非当前项删除和保序通过定向验证，三态时长右沿变化 0.00 pt。删除当前项推进和清空停止有会话单测。当前实现待 Muse 签装复验。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-17-NAVIDROME-ENDPOINT-AND-QUEUE-DELETE.md)

2026-12-17 **iPad 横屏音频队列时长列修正**。模拟器截图复现每行时长消失，AX 仍可读到当前曲目时长。改用同一窗口坐标对齐右栏，iPad A16 与 iPhone 13 的队列用例均通过。iPad 对照图中编辑前和编辑中的字形右沿均为 x=965.5 pt，退出编辑后误差在 1 pt 内，当前曲目与进度保持。Muse 已用 `cc1cefd9…` 确认两机时长列三态位置一致。 [队列真机回执](../archive/handoffs/2026-12/MUSE-2026-12-17-QUEUE-EDIT-REVERIFICATION.md) [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-17-IPAD-OFFLINE-SUITE-FOLLOWUP.md)

2026-12-14 **音频 AirPlay 切换采样修复候选已验签，真机实声待验**。iOS Debug ZIP `0bc6a309…`、主程序 `f5e89a03…` 已确认编入修复，尚未装机或录音。同一 AAC 的 VLC／系统 AVPlayer 与一条授权网络原始流各录切换后 0–2 秒及稳定 30 秒，按 `playbackGeneration`、`transition` 对齐发送端采样。iPhone 13 为对照基线，原故障 iPhone 18 Pro Max 单列。证据不足先不调整缓冲或采样率。视频 PX-17 另窗。 [签名回执](../archive/handoffs/2026-12/MUSE-2026-12-14-AIRPLAY-AUDIO-CHECKPOINTS-SIGNING.md) · [对齐口径](../archive/handoffs/2026-12/CODEX-2026-12-14-AIRPLAY-AUDIO-CHECKPOINTS.md)

2026-12-14 **音频 AirPlay 采样关联离线通过**。同一端点的类别／路由配置通知保留原切换的 1 秒和 30 秒采样，另一接收端及停播使旧回调失效。iPhone 13 模拟器 13 项单测和 1 项同源 AAC 的 VLC／AVPlayer 串行对照 UI 通过。MacBook 接收端的切换瞬间、连续 30 秒实声与授权网络原始流仍待新签名包真机验收。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-14-AIRPLAY-AUDIO-CHECKPOINTS.md)

2026-12-14 **音频 AirPlay 上一包签名预检**。09:09 的签名 ZIP `471f0d6f…`、主程序 `1fdd7756…` 早于切换采样修复。该轮未覆装、未采实声，原故障 iPhone 18 Pro Max 在读取现装应用时遇 `CoreDevice 4016`。 [历史预检](../archive/handoffs/2026-12/MUSE-2026-12-14-AIRPLAY-AUDIO-REFRESHED-PREFLIGHT.md)

2026-12-14 **音频 AirPlay 真机候选签名预检完成，未装机、未采实声，不关闭杂音问题**。`08:24` 签出基于 A/B 收口节点的 iOS arm64 Debug ZIP `644949c8…`、主程序 `89492012…`（描述文件覆盖 iPhone 13 与 iPhone 18 至 `12-15 18:57:45`）；iPhone 13（`iOS 16.3.1`）USB 配对可用、现装仍为旧包 `987889d1…`，iPhone 18 `unavailable`，MacBook 扬声器静音且无独立近距麦克风，未执行覆装与实声采集。待原故障手机与非静音 MacBook 录音就绪后重建并保数据签装，按同一 120 秒 AAC 对照 VLC／AVPlayer 并单测 1 条授权网络原始流，取三轮 0–2 秒及稳定 30 秒录音与 `playbackGeneration` 日志后再定位；暂不调缓冲、不强设 48 kHz，视频 PX-17 分开验收。 [预检回执](../archive/handoffs/2026-12/MUSE-2026-12-14-AIRPLAY-AUDIO-DEVICE-PREFLIGHT.md) · [收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-AIRPLAY-AUDIO-STATIC-DIAGNOSTICS-AND-AB.md) · [栈列音乐扩面](../archive/handoffs/2026-12/GEMINI-2026-12-14-STACKED-MUSIC-COLLECTIONS-BATCH3.md)

2026-12-14 **iPhone → MacBook AirPlay 杂音候选完成离线加固、待实声对照**。已核无残留 `.allowAirPlay`，独立记录类别/激活、同代次路由与 `startAfter1s/30s` 输出，修复 `AudioVLCOutputTap` 停播死锁并将对照 AAC 扩至 120 秒，新增应用内「诊断日志 → AirPlay 音频 A/B 对照」入口及 3 项单元回归；`NastartTests` `301`（`1` 跳过）、UI `4/4` 与通用 iOS Debug/Release 通过，接收端切换瞬间与连续稳定 30 秒实声及一条授权网络原始流均待 Muse。 [收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-14-AIRPLAY-AUDIO-STATIC-DIAGNOSTICS-AND-AB.md) · [前轮交接](../archive/handoffs/2026-12/CODEX-2026-12-14-AIRPLAY-AUDIO-OUTPUT-AB.md)

2026-12-13 **Apple TV Audio Station 目录分页**。专辑、歌曲、艺术家和歌单支持继续加载。真实授权库待用实体遥控验后页条目、搜索切换及后页选曲，输出和实声判定沿用现有证据。 [本轮交接](../archive/handoffs/2026-12/CODEX-2026-12-13-TV-AUDIO-STATION-CATALOG-PAGING.md)

> 核对基线：`MUSE-2026-12-08-AUDIO-BASICS-AIRPLAY-CARPLAY-READINESS.md`、`MUSE-2026-12-08-TV-AUDIO-DSM-RELEASE-DEVICE-RECEIPT.md`、`MUSE-2026-12-08-AUDIO-FAVORITES-AND-PLAYLIST-COMPETITOR-REVIEW.md`、`MUSE-2026-12-08-AUDIO-FAVORITES-PLAYLIST-DEVICE-RECEIPT.md`、`MUSE-2026-12-08-PLAYLIST-COLLAGE-AND-RECENT-RESELECT-DEVICE-RECEIPT.md`、`MUSE-2026-12-08-AUDIO-PHYSICAL-ROUTE-AND-TIMER-RECEIPT.md`、`MUSE-2026-12-08-IPAD-USB-NAVIDROME-CROSS-DEVICE-RECEIPT.md`、`MUSE-2026-12-08-IOS-PROFILE-RENEWAL-AND-AUDIO-PREFLIGHT.md`、`MUSE-2026-12-08-IPHONE18-SIGNED-UPDATE-AND-DEVICE-VERSION-CHECK.md`、`MUSE-2026-12-08-TV-DUAL-ROUTE-DEBUG-DEPLOYMENT.md`、`MUSE-2026-12-08-TV-ALBUM-AND-SLEEP-TIMER-DEPLOYMENT.md`、`MUSE-2026-12-08-IPHONE18-SLEEP-TIMER-BUILD-SYNC.md`、`MUSE-2026-12-09-TV-VIDEO-QUEUE-PX03-SMB-DEVICE-DEPLOYMENT.md`。  
> 严格按**「已通过、已实现但缺真机证据、未实现」**三栏维护；**任何按钮可见、时钟推进或打开设备列表均不冒充物理扬声器/外放实声**；后续保持按播放代次 `playbackGeneration` 保留脱敏诊断。  
> 末次已知真机包（2026-12-10，北京时间）为 iPhone 13 与 iPad A16 Debug 7ab2f7cf…、Apple TV Debug 47b00ab1…、iPhone 18 e3c66682…。Apple TV 确认普通启动及 DSM F01-19B7，亮屏 DSM 分段耗时、实体遥控及 HDMI 音画继续待验。音频各格仍依据各自的验证包与实测记录。[装机回执](../archive/handoffs/2026-12/MUSE-2026-12-10-TV-DSM-PX12-DEVICE-FOLLOWUP.md)
>
> 早间部署记录（2026-12-09 07:53–07:55）：**iPhone 13**（`07:53:31`、`44` 键一致仅诊断日志滚动）与 **iPad A16**（`07:54:49`、`35` 键一致）已 USB 保数据覆装至基于 `9f6f095c…` 工作树之同源 Debug **`a1a43a65…`**（ZIP `c1f5ea65…`，描述文件至 `12-14 10:29:16`）；**Apple TV 4K**（`07:55:22`、`22` 键一致、截图见启动台、`TVOut` 未确认）已 LAN 保数据覆装同源 Debug **`7078b07e…`**（ZIP `3667940f…` / dylib `0280763f…`，描述文件至 `12-14 10:06:33`）；**iPhone 18 Pro Max** 按用户指示延后更新且不动配对，维持 **`9b37c013…`**（候选 `2f893998…` / ZIP `66f7299b…` 至 `12-15 18:57:45` 待装）。**本轮仅同步部署，不关闭任何音频独立近距实声、休眠定时静音/新回调日志、TV 双栏专辑与 Home/Back 实声、或 Navidrome 双向写入/星标/4 首仅 1 图待验项**，CarPlay 继续禁用，TV Release 维持有效 CloudKit 描述文件门槛。  
> 前序签名与部署回执（2026-12-08 22:03–22:27）：① **iPhone 18 Pro Max**（`iPhone19,7`，`00008160-001468D401A0000A`，`iOS 27.0 / 24A8428`）经用户确认 USB 配对且安装前系统相机正常后，于 `22:27:09` USB 保数据覆装与 iPhone 13 同源码第 3 批收口 Debug **`9b37c013…`**（ZIP `fb2393f2…`，描述文件至 `12-15 18:57:45`）并 `22:27:10` 无参数启动成功（新安装路径与进程已确认），安装前、安装后、启动后 `42` 键偏好整文件字节一致，原 DSM 域名与显式端口保持；**安装未启用远控或采屏，安装后相机未复验，未实测媒体请求实际会话路线，仅登记部署、不关闭休眠定时、实声或 Navidrome 双向联测待验项**；② **Apple TV 4K**（`AppleTV14,1`，`00008110-000235903E99801E`，`tvOS 27.2 / 24K122`）`22:03:52` LAN 保数据覆装同源 Debug **`8c1a751d…`**（ZIP `318f7ae4…` / dylib `f4098a7a…`，描述文件至 `12-14 10:06:33`，`22` 键一致，无参数启动见 `3840×2160` 启动台；外接 `TVOut backlight off`）；③ **iPhone 13**（`00008110-001E543122E0401E`，`iOS 16.3.1`）`22:04:09` USB 保数据覆装同源 Debug **`70a4515d…`**（ZIP `142be9b8…`，描述文件至 `12-14 10:29:16`，`45` 键中除安装窗旧进程 `diagnostics.entries.v1` 滚动外 `44` 键同格式字节一致，启动台见 NAS 状态正常）；④ **iPad A16**（`iPadOS 26.6`）未动，继续保留 `b7307389…` Navidrome 联测基线。以上均仅记部署与普通启动，CarPlay 继续禁用，TV Release 维持有效 CloudKit 描述文件门槛。

---

## 一、已通过（仅限明示设备、版本号与操作边界）

| 优先级 | 能力域 | 已证实设备 / 构建 | 已通过内容（不外推未测设备） |
|---|---|---|---|
| P0 | 播放基础 / 队列 / 旋转 | iPhone 13（`a9f281b1…` / `b77b811c…`）、iPhone 18 Pro Max（`d8e3f706…` / `b77b811c…`）、iPad A16（`eca17be3…` / `b77b811c…`） | Play/Pause、Prev/Next；iPad 播放/暂停下横屏侧栏 ↔ 竖屏 sheet 双向旋转保持同曲、选中态与进度，下滑/主动关闭后旋回不误重开；iPhone 13/18 顶部队列（`82×44` / 辅助字号 `44×44`）与底栏精简保留；iPhone 13 队列关闭保持暂停 `00:15` |
| P0 | 进度条预览与歌词定位 | iPhone 13（`a9f281b1…`） | 《夜曲》拖拽进度实时预览、点击歌词跳时：直通 FLAC `6 / 0 ms`、`320k MP3` `10 / 37 ms`（指标为 `vlcClockSettleOnly`，非物理出声延迟）；iPhone 13/18 顶部固定「封面｜歌词」与 18 pt 短拖不误切、内容区双向横滑、纵滑歌词不误触 |
| P0 | 输出列表打开 | iPad A16（`eca17be3…`）、iPhone 13/18（`d8e3f706…`） | 顶栏快捷 AirPlay 与「更多 → 音频输出」可打开系统输出列表（仅证实入口可达，未验外部设备发声或切回） |
| P0 | AirPlay 路由切换与暂停回切（仅路由与播放状态，不含物理实声与漏音） | iPhone 13（Debug `afee8683…`） | Audio Station《爱的飞行日记》`generation=5` 切换 `Speaker → AirPlay`（`06:36:02` `toRoutes=AirPlay`、`isPlaying=true`、`positionSeconds=56.51`，AirPlay 选择器已勾选 MacBook Air 并显示本曲；`06:36:35` `01:26`、`06:36:55` 暂停、`06:36:56` `01:46／「播放」`）；`06:37:01–06:37:13` 暂停态 `AirPlay → iPhone` 回切（`generation=5`、`toRoutes=Speaker`、`wantsPlayback=false`、`isPlaying=false`），前中后三屏均保持 `01:46／「播放」`、无偷播无跳回（注：`fromRoutes=Speaker` 仅反映通知当步前路由，源端由选择器画面与 `toRoutes` 确认；**物理外放实声与零漏音仍待现声取证**） |
| P0 | 封面兜底与真实锁屏上屏 | iPhone 13（`e0bff609…` / `669f6910…` / `72902c67…`） | 《夜曲》320k 转码同曲文件头封面（`direct-embedded-prefix ext=flac`）与同曲授权缓存；四层流规格独立展示；锁屏短唤醒真实屏幕显示《夜曲》、周杰伦与封面并解锁恢复 |
| P0 | 起播缓冲暂停守卫与 TLS 关联 | iPhone 13（`e0bff609…` / `669f6910…`） | 《蓝色风暴》起播期暂停保持 `00:00` 恢复推进至 `00:03`；DSM `pin_mismatch` 与探针 `206` 带 8 位请求 ID 对齐（`tlsCallback=notObserved` 不放宽或绕过证书） |
| P1 | 休眠定时（单点历史证据） | iPhone 18 Pro Max（历史包，见 `2026-12-08` 就绪清单） | 仅历史记录过「播完当前曲目停止」；iPhone 18 与 Apple TV 完整分钟定时仍缺真机证据 |
| P1 | 休眠定时（15 分钟实屏与时钟通过；不含物理静音） | iPhone 13（Debug `afee8683…`） | `06:37:40`／`06:37:41.432` 在原普通入口开启真实 15 分钟定时并复查保持选中（未注入时钟、不改系统时间或手动暂停）；实屏观察《爱情悬崖》由 `06:52:27.912`（`03:07`／暂停播放中）、`06:52:36.834`（`03:16`／暂停播放中）于 `06:52:45.846` 自动暂停在 `03:21`（主控显示「播放」已暂停），并至 `06:53:04.835` 保持同曲时钟至少 19 秒未推进（注：`playbackGeneration=8` 仅开流/首次时钟、无专用定时回调日志，以实屏与只读时间线核认；**不得标物理静音通过，不覆盖路由/来电不偷播、iPhone 18 或 tvOS 定时**） |
| P0 | 我喜欢（AS 本机 / Navidrome 服务端）与测试歌单新建去重 | iPhone 13（`d69010ba…` / `afee8683…`）、iPhone 18 Pro Max（`d69010ba…` / `afee8683…`） | iPhone 13 AS 顶层「我喜欢」0 首空态→收藏《爱的飞行日记》1 首→全部播放推进→取消回空态（无调 NAS 评分）；新建个人测试单 `Muse UAT 1208 0445` 并验证重复写入去重与「共享歌曲 0 首」音符占位；iPhone 18 Navidrome 原生库《最伟大的作品》服务端收藏 0→1→0 |
| P0 | Audio Station 歌单首页与列表 2×2 拼图 | iPhone 13（Debug `afee8683…`） | 测试单 `Muse UAT 1208 0445` 在进详情前及返回后，首页「我的歌单」与完整「播放列表」均见 2×2 四图；同期脱敏台本确认 `songs=4 candidates=4 filteredMissingAlbumArtist=3 validImages=4`，且「共享歌曲」保持 `songs=0 candidates=0 validImages=0` 占位不借图 |
| P0 | Navidrome 测试歌单新建、4 首刷新与四图拼图（本端） | iPhone 18 Pro Max（Debug `afee8683…`） | 原保存 DSM 域名和显式端口保留；原生库测试单 `Muse Nav UAT 1208 0602` 新建加入 1 首并续加至 4 首，列表显示 `4 首 · 10:39` 与 2×2 四图、重开详情见「曲目（4）」（**仅关闭本端，双向写入与星标跨端同步仍待验**） |
| P0 | Navidrome 测试歌单跨端读取（仅单向跨端读取） | iPad A16（`iPadOS 26.6 / 23G71`，USB Debug `ecd83583…`）与 iPhone 18 Pro Max（`afee8683…`） | iPad A16 恢复 USB 触控并同源保数据覆装 Debug `ecd83583…`（ZIP `f3c9760d…`，覆装后与首次无参数启动后 `35` 个偏好键整文件字节一致）；原生 Navidrome 读到 iPhone 18 所建 `Muse Nav UAT 1208 0602`：列表显示 `4 首`、`10:39` 与 `2×2` 封面，详情见「曲目（4）」（**只关闭歌单跨端读取；不关闭双向写入/实时刷新、服务端星标跨端同步或任何现场音频实声项**） |
| P1 | 最近播放重选普通歌（界面状态与时钟推进） | iPhone 13（Debug `afee8683…`） | 停在 `00:05` 的普通歌《爱的飞行日记》经「最近播放」重选后，主控立即回 `00:00`、无续播提示且显示「暂停」；未点播放自动推进至 `00:01`（`audio_first_clock generation=4 sinceInitMs=957 speakerAudio=manualRecordingRequired`）；最小化迷你条亦保持「暂停」；`00:04` 独立复测自动推进至 `00:02`（**仅关闭界面与时钟项，不关闭物理实声与播客续播**） |

---

## 二、已实现但缺真机证据（已进当前源码 / 离线验证，待 Muse 真机补证）

| 优先级 | 能力域 | 代码位置与当前实现 | 真机尚缺的验收证据（不得跨项替代） |
|---|---|---|---|
| P0 | 物理扬声器 / AirPlay 实声 / 耳机断连 / 来电中断 | [AudioSessionObservability.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioSessionObservability.swift)、[AudioPlayerView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)、[TVAudioPlayerView.swift](../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) | **路由/中断策略未改，已补双口径诊断**：`AudioRouteObservationTracker` 在双端 `audio_route_change` 同时记录系统 `AVAudioSessionRouteChangePreviousRouteKey` 报告的 `notificationPreviousRoutes`（CoreAudio teardown 中间态可能上报 `Speaker`）与 App 稳态 `lastObservedRoutes`；**仍缺 Muse 现场证据**：iPhone 13 `afee8683…` 48s Mac 内建麦采样因 `macOS 输出为静音` 且信号无可确认曲音及播停声学差异，故 **AirPlay 外放 ≥30s 实声、暂停/断连零漏音、拔有线耳机/断蓝牙停播（未执行）、真实来电接挂恢复（未执行，缺该代次 `audio_interruption`）以及重选与常规起播的手机物理扬声器出声**均待另一台独立近距离麦克风现场核实 |
| P0 | Apple TV 后台播放（Home / Back）与实体遥控 | [Info.plist](../../tvos/NastartTV/Info.plist)、[KSOptions.swift](../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/AVPlayer/KSOptions.swift)、[KSPlayerLayer.swift](../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/AVPlayer/KSPlayerLayer.swift)、[TVAudioPlayerView.swift](../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) | **已保数据覆装第 3 批收口 Debug `8c1a751d…`（仅验证装包与启动台，不标实声/遥控/停播已验）**：`22:03:52` 覆装（ZIP `318f7ae4…` / dylib `f4098a7a…`，描述文件至 `12-14 10:06:33`，`22` 键一致，无参数启动见 `3840×2160` 启动台，外接 `TVOut backlight off`），含 `UIBackgroundModes=audio`、`allowsBackgroundPlayback`、双口径路由日志与 `sleepTimerPause`；**仍缺 Muse 现场证据**：TV 实体遥控按 Home 退桌面（确认进入主屏）与 App 内 Back 最小化各自连续近距离出声 ≥30s 现场实录、暂停/主动停/定时停播不偷播（设备截图与 plist 标志不冒充实声）；**TV Release 继续要求有效 CloudKit 描述文件**（现有 TV 描述文件无 CloudKit，不绕过） |
| P1 | 分钟级休眠定时（物理静音与未验机型） | [AudioPlayerView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)、[TVAudioPlayerView.swift](../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) | iPhone 13（旧 Debug `afee8683…`）15 分钟定时**实屏与时钟已过**（`06:52:45.846` 自动停在 `03:21`，≥19s 未推进）；工作树源码已补齐专用定时回调日志（`diagnostics.media.audio_sleep_timer_pause` 与 tvOS `sleepTimerPause` 含 `playbackGeneration`）并通过双端离线单测，且已保数据部署至 **iPhone 13（`70a4515d…`）**、**iPhone 18 Pro Max（`9b37c013…` / ZIP `fb2393f2…`，仅记装包与无参数启动）**与 **Apple TV 4K（`8c1a751d…`）**（**不关闭休眠定时或实声待验项**）；**仍缺 Muse 现场证据**：到点后**物理扬声器从有声到静音实声**、定时停播后路由/来电不偷播验证、新包定时停播专用回调日志实测对照，以及 **iPhone 18 与 Apple TV** 分钟级休眠定时 |
| P0 | Navidrome 双向写入、星标跨端同步与 tvOS 收藏歌单闭环 | [SubsonicClient.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SubsonicClient.swift)、[NavidromeLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)、[AudioStationLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)、[TVAudioStationView.swift](../../tvos/NastartTV/Sources/TVAudioStationView.swift)、[TVNavidromeView.swift](../../tvos/NastartTV/Sources/TVNavidromeView.swift) | Audio Station 2×2 拼图、Navidrome iPhone 18 本端及 iPad（`ecd83583…`）跨端读取 `Muse Nav UAT 1208 0602`（`4 首` / `10:39` / `2×2` / 详情「曲目（4）」）已过；**iPhone 18 现已 USB 保数据更新至第 3 批收口 Debug `9b37c013…`（仅记部署与普通启动；原 DSM 域名与端口保持、42 键一致、安装前相机正常、安装未开远控/采屏且安装后相机未复验）**，可与保持 `b7307389…` 的 `iPad A16` 手动配合联测（iPhone 13 仍仅弹通用「打开媒体串流」）；**仍缺 Muse 真机（不因部署关闭）**：Navidrome **双向写入/实时刷新与测试星标跨端正例**、iPad/tvOS 收藏与建单拼图闭环，以及 **4 首仅 1 张有效图负对照（须逐图核验四首中仅一张有效，不以旧缺陷回执替代）** |
| P0 | Apple TV 舞台、三区等高底栏、专辑详情与长列表遥控焦点 | [TVAudioPlayerView.swift](../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)、[TVAudioStationView.swift](../../tvos/NastartTV/Sources/TVAudioStationView.swift)、[TVNavidromeView.swift](../../tvos/NastartTV/Sources/TVNavidromeView.swift) | Apple TV 4K 已保数据部署同源 Debug `8c1a751d…`（二进制静态可查 `TVAlbumDetailSplitContainer` 等符号，**仅记部署，非运行时证据**；模拟器已完成 `11/11` 离线 UI 与 `123/123` 单元验证：AS 与 Navidrome 双栏左封面信息+全部播放、右 `01..N`/在播/喜欢分离曲目表、`14` 首长列表与长标题省略、`fullScreenCover` 队列切歌 Back 回原行稳定焦点）；**仍缺 Muse 现场证据**：TV 默认左图右词舞台遥控上下选词跳转、随机关回原序/曲终/队尾/连按稳态、真机实体遥控实测新版双栏专辑详情（左右切栏、12+ 首、长标题及队列切换 Back 回原行焦点）、来源区分直达心形与文件来源隐藏验证 |
| P1 | 最近播放播客续播、断网重试与真人 VoiceOver | [AudioRecentPlaybackStore](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioRecentPlaybackStore.swift)、[AudioListResumePolicy](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioListResumePolicy.swift) | 普通歌重选界面/时钟已通过；**仍缺 Muse 现场证据**：播客/有声书保留续播提示真机核对（未找到授权样本，不得写入 NAS 制造样本）、蜂窝/断网后报错重试且不丢队列、**iPhone 13/18 真人 VoiceOver 实际朗读**及跨端现场音频验证 |
| P1 | 私网→4G 自然选路、DSM 耗时归因与冷门/长无损真样本 | [TVDSMClient.swift](../../tvos/NastartTV/Sources/TVDSMClient.swift)、[TVNASViews.swift](../../tvos/NastartTV/Sources/TVNASViews.swift)、[AudioPlayerView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) | **仍缺 Muse 真机**：自然私网条件下的私网→公网/4G 选路（含 TLS 证书拒止）、真实长无损与 `APE/WMA/DSF/DFF/DTS`/非 faststart `M4A` 真样本、真实 TV DSM `加载耗时` 7 阶段与首 PCM 归因；iPhone 18/TV 如遇 `4016` 单记调试链路阻塞，不归类产品失败 |

---

## 三、未实现（第 4 批与 P2，禁止宣称已就绪）

| 优先级 | 能力域 | 当前核实状态 | 上线与验收前置门槛（缺一不可） |
|---|---|---|---|
| **第 4 批（独立）** | CarPlay 原生音频入口 | **未对真机启用**。本轮仅在代码库准备 [CarPlayAudioSupport.swift](../../ios/Nastart/Nastart/Playback/CarPlay/CarPlayAudioSupport.swift) 薄目录适配（只含最近、喜欢、歌单与系统 `CPNowPlayingTemplate` 基本主控，复用 `AppPlaybackHost` 队列，排除账号设置与歌词交互）及 `NASTART_CARPLAY_ENTITLED` 编译门槛与就绪体检。主程序 `Info.plist` 与 `.entitlements` 未写入任何未经授权的场景声明 | 必须全部满足后才可真机验收：<br>1. Apple Developer 账号获批 `com.apple.developer.carplay-audio`；<br>2. 在对应 App ID 开启 CarPlay Audio 能力；<br>3. 重新生成并嵌入包含该 entitlement 的 Provisioning Profile；<br>4. Release/Debug 签名产物 entitlements 与 `Info.plist` 场景声明双核通过；<br>5. 仅在**停车状态真车 / 车机**验有线与无线、断连重连、蜂窝掉线与来电，不得用车载蓝牙放歌或模拟器替代 |
| P2 | 完整音频离线下载库 | **未实现** | 离家/车载稳定缓存需求另开批次 |
| P2 | 音频增益（ReplayGain / 响度均衡） | **未实现** | 播放链路无跨曲目增益平衡实现 |
| P2 | 多段均衡器（EQ） | **未实现** | 音频会话与解码管线未接 EQ DSP |

---

## 四、音频独立分项验收规则（每次真机窗口强制分开记）

1. **AirPlay 独立外放实验**：同一授权曲目在目标可监听设备上需留「路由切换前/后系统端点、曲目/进度、外放 ≥30s 真实录音」三联证；暂停态切换与关闭接收器后不跳回起点、不偷播、不断连公放；**打开列表或时钟推进均记为未证**。
2. **锁屏 / 耳机断连 / 来电恢复 / TV Home**：按音频会话 `playbackGeneration` 分开留 `audio_route_change`、`audio_interruption` 与 `audio_session_lifecycle` 证据，并与真实人耳/近距录音独立核对。

---

## 五、最近离线与模拟器实跑记录（2026-12-08 最终代码改动后，零失败）

- **`NetworkMediaTests`（本轮最终改动后）**：**454 执行 / 6 跳过 / 0 失败**（含 `AudioRouteObservationTracker` 与 `testExtractPlaylistArtworkCandidatesKeepsMissingAlbumArtistAndDedupesSameAlbum`）。
- **iPhone 13 模拟器（`FB419079-E9C7-40A0-97D9-7F884CED5777`，本轮最终改动后）**：`NastartTests` 定向（`AudioLyricsTests` 52 + `AudioPlaylistRecentsCarPlayTests` 7 含 `testSleepTimerPauseLogsDedicatedGenerationAndClearsIntent` + `MediaPlaybackQueueTests` 21 + `MiniPlayerTests` 16）共 **96/96 通过 / 0 失败**；前轮未改动 UI 文件之 `OfflineMediaUITests` 定向基线为 **7/7 通过**。
- **iPad (A16) 模拟器（`E34E8DD8-0C53-4D24-BB2A-E896E7366544`）**：前轮未改动 UI 文件之 `OfflineMediaUITests` 定向基线为 **4/4 通过**。
- **Apple TV 模拟器（`79C34677-305D-44BD-9D8F-61D404FA3C13`，本轮最终改动后）**：`NastartTVTests` **123/123 通过 / `0` 失败**（含 `testSleepTimerPauseRecordsDedicatedGenerationEventAndHostPublishesActiveSongID`）；`NastartTVUITests` 离线音频与专辑 UI 两组共 **11/11 通过 / `0` 失败**（`6/6` + `5/5`，含 `testOfflineAudioStationAlbumGridAndPlaybackOptions` 队列切歌 Back 回原行焦点与 `testOfflineNavidromeLongAlbumScrollingAndLongTitleKeepDurationVisible`）。
- **通用真机 `Release` 编译（`CODE_SIGNING_ALLOWED=NO`，本轮最终改动后）**：`generic/platform=iOS` 与 `generic/platform=tvOS` 均编译通过；继续保持 `Nastart.app/Info.plist` 与 `.entitlements` 不含未授权 CarPlay 声明，`NastartTV.app/Info.plist` 含 `UIBackgroundModes: audio`。[本轮收口交接](../archive/handoffs/2026-12/GEMINI-2026-12-08-TV-ALBUM-DETAIL-AND-SLEEP-TIMER-LOGS.md)

---

## 六、全入口音频真机调试矩阵（2026-12-20 增补）

入口与引擎、历史包及本轮观察见[媒体入口取证索引](MEDIA-ENTRY-EVIDENCE.md)。

状态口径：`U`=未测、`P`=本构建真机实测通过（须含实声证据）、`PART`=仅界面/时钟/路由状态通过（**不含实声**）、`F`=失败、`N/A`=当前不支持。

| 音频入口 | 覆盖设备 | 网络必测 | 格式代表集 | 起播/首声 | 30s 连续 | 拖拽/歌词跳时 | 队列/循环/删除 | 后台/锁屏/休眠 | 断连/来电中断 | AirPlay 实声 | 当前已知缺口 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| **Audio Station**（原生曲库/专辑/歌单/最近） | iPhone 13、iPhone 18、iPad A16、Apple TV | 内网 Wi-Fi、蜂窝 | FLAC 直通、320k MP3 转码、M4A、AIFF/WMA/DTS/DSF | PART | U（缺实声） | PART (13) | PART (13/Pad) | PART (13 锁屏/定时时钟) | U | 用户报告 18→Mac 发闷，待对照 | 全端独立近距实声、18/TV 定时、私网→4G、TV 实体遥控与冷门样本 |
| **Navidrome / Subsonic**（原生库/星标/歌单） | iPhone 13、iPhone 18、iPad A16、Apple TV | 内网 Wi-Fi、蜂窝 | MP3/FLAC/AAC 原流与转码 | U | U | U | PART（18 建单/Pad 跨读） | U | U | U | 双向写入刷新、星标跨端正例、4 首仅 1 图负对照、iPhone 13 原生授权窗口 |
| **设备文件**（DSM File Station 音频文件） | iPhone 13、iPhone 18、iPad A16、Apple TV | 内网 Wi-Fi、移动端蜂窝 | MP3、FLAC、M4A（非 faststart） | U | U | U | U | U | U | U | 电视文件行有独立音频入口；同样本续播、队列与实声待验 |
| **Jellyfin 音乐专辑 / 曲目** | iPhone 13、iPhone 18、iPad A16、Apple TV | 内网 Wi-Fi、移动端蜂窝 | 原流 AAC/FLAC、服务端实际协商音频（若有） | U | U | U | U | U | U | U | iOS 曲目 `contentKind: .audio`，tvOS `route(..., isAudio:)`；实际流编码与输出待采 |
| **网络媒体海报墙**（WebDAV / SMB / FTP / SFTP） | iPhone 13、iPhone 18、iPad A16、Apple TV | 既有路由 | MP3、FLAC | N/A | N/A | N/A | N/A | N/A | N/A | N/A | 海报墙播放门槛为 `file.isVideo`；这里只登记应用的当前入口范围 |
| **Apple TV 音频后台与遥控** | Apple TV 4K | 内网 Wi-Fi | Audio Station / Navidrome | U | U | U | U | U（Home/Back ≥30s 实声） | U（HDMI/AirPlay 切换） | U | 需实体 Siri Remote 验双栏详情、队列切歌焦点、Home/Back 后台连续实声 |

---

## 七、AirPlay 音频投屏专项真机矩阵（含 iPhone 18 Pro Max → MacBook 杂音排查）

> App 内「诊断日志 → AirPlay 音频 A/B 对照」在 Debug 默认生成约 120 秒低频 AAC（44.1 kHz 双声道，主要用于起声与连续性），并已新增可切换的 **多频段 FLAC（48 kHz / 16-bit / 36 秒：500/750、2k/2.3k、6k/6.5k Hz）** 用于发闷排查（iPhone 13 模拟器单测 2/2、UI 1/1 通过，iOS 16.3.1 真机 FLAC 写入与实声待验）。按 `generation` 与 `transition` 关联 `routeImmediate`、`routeAfter1s`、`routeAfter30s`。 [夹具与诊断源码](../../ios/Nastart/Nastart/Features/Launchpad/AudioAirPlayDiagnostics.swift) · [本轮交接](../archive/handoffs/2026-12/ANTIGRAVITY-2026-12-20-AIRPLAY-MULTIBAND-FIXTURE.md) · [本轮测量](MEDIA-ENTRY-EVIDENCE.md#12月20日观察)
> **当前关键问题**：用户实测 **iPhone 18 Pro Max → MacBook 音频 AirPlay 投屏播放不清晰/发闷**；其余接收端与链路组合均未在真机完整验证。**先取证归因，证据不足前暂不盲调缓冲或强设 48 kHz。**

| 用例编号 | 发送端 | 接收端 | 音源 / 引擎对照 | 关键检查点（切后 0–2s + 稳态 30s） | 必填证据 | 当前状态 |
|---|---|---|---|---|---|---|
| A-AP-01 | **iPhone 18 Pro Max**（原故障机） | **MacBook Air**（非静音） | 内置 `synthetic.m4a`（VLC vs AVPlayer A/B） | 对比 VLC 与 AVPlayer 音质差异：判断是 VLC `audiounit_ios` 输出链路还是系统 AirPlay 协商问题 | 3 轮近距录音/听测 + `playbackGeneration` 完整诊断日志 | **U（最高优待复现）** |
| A-AP-02 | **iPhone 18 Pro Max** | **MacBook Air**（非静音） | Audio Station 授权网络原始流，含中高频（FLAC 直通及 320k MP3 各记实际编码） | 切换 0–2s 爆音/截断、30s 持续清晰度、码率/采样率变化 | 同一文件、同一输出条件下的接收端实听或有授权回环，以及 `AudioOutputDiagnostics` 日志 | 用户报告不清晰，本轮原发送端外出 |
| A-AP-03 | iPhone 13（对照基线） | MacBook Air（非静音） | 内置 `synthetic.m4a`（VLC vs AVPlayer A/B）+ 授权网络流 | 与 iPhone 18 Pro Max 同接收端横向对照，排除 iOS 27 / 硬件差异 | 近距录音/听测 + `playbackGeneration` 日志（13 旧窗仅过状态未采实声） | U（缺实声） |
| A-AP-04 | iPhone 18 Pro Max / 13 / iPad A16 | **Apple TV 4K** | Audio Station / Navidrome（FLAC/MP3） | 投屏音质、切歌、歌词/进度同步、音量键同步、暂停/回切本机不偷播 | HDMI 实声听测 + 路由前后日志 | U |
| A-AP-05 | iPhone 18 Pro Max / 13 / iPad A16 | **HomePod / 第三方 AirPlay 音箱** | Audio Station / Navidrome | 如现场有设备则补测：延迟、立体声清晰度、断连停播 | 实声听测 + 路由日志 | U |
| A-AP-06 | iPhone 18 Pro Max / 13 / iPad A16 | **蓝牙耳机 / 有线耳机**（对照组） | Audio Station 授权流 | 播中切换/拔出/断连立即暂停、不误公放、重连不偷播 | 听测 + `audio_route_change` 双口径日志 | U |
| A-AP-07 | iPhone 18 Pro Max / 13 / iPad A16 | MacBook Air / Apple TV | **蜂窝网络**下音频 AirPlay（如拓扑支持） | 切网、弱网缓冲恢复与投屏不中断/不炸音 | `routePrivate=no` 日志 + 实声 | U |
| A-AP-08 | iPhone 18 Pro Max / 13 / iPad A16 | MacBook Air / Apple TV | **休眠定时到点 + 来电中断**（投屏中） | 定时到点接收端静音且不偷播；来电挂断按原意图恢复 | 实声静音确认 + `sleepTimerPause` / `audio_interruption` 日志 | U |

**执行顺序建议**：先跑 **A-AP-01**（iPhone 18 Pro Max → MacBook Air，VLC vs AVPlayer 合成 A/B）与 **A-AP-03**（iPhone 13 同条件对照），快速锁定“iPhone 18 特有 / VLC 专属 / 系统 AirPlay 通用”三选一根因；随后补 **A-AP-02** 与视频 **V-AP-01～03**，再按实测证据做代码级修复。
