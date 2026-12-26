# 媒体入口与投屏取证索引

2026-12-20 核对入口和现场条件。历史判定继续维护在[视频矩阵](PLAYBACK-FUNCTION-MATRIX.md)与[音频矩阵](AUDIO-ACCEPTANCE-MATRIX.md)。这里把入口、可复用的证据和本轮样本关联起来。**历史**指另一个包或窗口，**离线**指合成输入或模拟器，**阻塞**指有明确的设备、控制或现场障碍，**未跑**指尚无本次观察，**不适用**指当前入口没有该动作。

## 12月20日观察

| 现场 | 本轮直接核对 | 媒体与状态 |
| --- | --- | --- |
| iPhone 13 / iOS 16.3.1 | USB 真机截图是系统控制中心，显示未在播放。11:48 独立流程使用 iOS Debug 主程序 5b801398…，有 InstallComplete；工具未记录能和该包绑定的新路径，本轮读取到现装版本 0.1.0 (1) 及新路径。 | 本机 WDA 8168 无可用会话，原 DS One 窗口未接管。无本轮片源、终端业务网络及真实回源。 |
| iPad A16 / iPadOS 27.2.1 | USB CoreDevice 现装路径对应 11:48 回执 2064，Debug 5b801398… 严格验签，已取系统主屏。 | 既有 Nastart 进程仍驻留，触控会话未就绪。缺明确独占的操作窗口。无本轮片源及实际路线。 |
| Apple TV 4K / tvOS 27.2 | 家庭 Wi‑Fi 开发连接，现装路径对应 11:48 回执 3032，Debug 4571f80e… 严格验签。实屏为系统 AirPlay 待机。 | 实体遥控、外接电视声画待现场。开发连接的 Wi‑Fi 不代表媒体回源。 |
| iPhone 18 Pro Max | 用户携带外出。 | 原外地蜂窝及 MacBook AirPlay 缺本轮发送端。 |
| MacBook Air / macOS 26.7 | 本机 Bonjour 广告已解析到 MacBook。CoreAudio 默认内建扬声器，标称 48 kHz 双声道，音量 38%，未静音。 | 本轮只确认接收准备和本机输出参数。未建立媒体流、未改系统音频、未录音。 |

## 视频入口

各行的设备、系统与包见上表。终端 Wi‑Fi／蜂窝与请求实际回源（LAN、公网、HLS 或 Range）分别填写。先跑可恢复原位置的短样片，再做大文件；记录点击至首个可辨画面的实屏上下界、固定 Seek 后的目标帧、连续 30 秒、音轨／字幕、退出与原位置保全。首播和重播固定片源、起点、路线及轨道，分别记连接复用或缓存条件。**本轮真机起播格均阻塞。**

| 编号 / 入口 | 当前实现及首选样本 | 历史证据与判据 |
| --- | --- | --- |
| V01 设备文件 | 四端 File Station 认证原流，进入相应视频宿主。小 H.264/AAC MP4 再对照授权大 MKV。 | 已有旧包小窗出画；实际引擎、可辨首帧与前跳分别量。 [三入口样本](../archive/handoffs/2026-11/CODEX-2026-11-09-IPAD-S19-FIXED-START.md) |
| V02 File Station 海报墙 | 已保存 NAS 匹配后走受支持的认证分段。用同一 MP4 比较海报墙和文件浏览两条入口。 | 既有离线 Range；真机用授权原片核同一文件实际出画与 Seek。 [分段闭环](../archive/handoffs/2026-12/CODEX-2026-12-13-FILE-STATION-PLAYBACK-AND-TV-DSM-STATUS.md) |
| V03 Jellyfin | 四端各记协商原画、认证 Range 或 HLS。普通大文件对照《杀死比尔》《变形金刚》，以实际 M2TS／ISO、选轨和字幕为准。 | 旧 iPhone 13 包 19d2a582… 的家庭 Wi‑Fi 走公网 h2。S19（128.8 GB）首 Range 正文 195／15 ms，首播／重播实屏上界 7.35／10.44 秒。历史家中 4G 的杀死比尔 V7 触发 HLS 12 Mbps；外地蜂窝另列。 [S19 配对](../archive/handoffs/2026-12/CODEX-2026-12-18-IPHONE13-JELLYFIN-PAIRED-RECHECK.md) · [历史 4G](../archive/handoffs/2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-V7-V10.md) |
| V04 Emby | 四端分别记原流与兼容路线。先小 MP4，再核授权长剧后页选集和实屏。 | 历史分页离线通过，旧包未验后页实播。 [长剧预检](../archive/handoffs/2026-12/MUSE-2026-12-13-IOS-EMBY-EPISODE-PAGING-PREFLIGHT.md) |
| V05 Plex | 四端各记直通／兼容。电影和跨页剧集对照首帧、选集和返回位置。 | 旧分页和装机证据。 [Plex 回执](../archive/handoffs/2026-12/CODEX-2026-12-13-ATTENTION-LINK-AND-PLEX-PAGING.md) |
| V06 WebDAV | 四端只读网络媒体 Reader。选小 MP4 和 MKV，核固定 Seek 实屏与实际源类别。 | TV 旧轨道菜单和画面证据。 [TV 截图](../archive/handoffs/2026-10/2026-10-27-TV-WEBDAV-TRACK-MENUS-AND-FRAME-REFERENCE.md) |
| V07 SMB | 四端只读 SMB Reader 和 Range；先小样片，再用与 Jellyfin 同源大文件。 | iPad 旧 S19 的实际卡顿另留记录，分别采 Reader 实收与停顿。 [同落点对照](../archive/handoffs/2026-11/CODEX-2026-11-09-S19-MATCHED-SMB-AND-RANGE.md) |
| V08 FTP / 显式 FTPS / 隐式 FTPS | 四端走网络 Reader；每种已配置协议单列首 Range、TLS 已有策略和目标帧。 | 旧协议回环和部署证据。 [FTP 闭环](../archive/handoffs/2026-11/CODEX-2026-11-30-SFTP-AND-FTP-CLOSURE.md) |
| V09 SFTP | iOS、iPadOS、tvOS 只读 SFTP 子系统已注册。只用已有信任和授权目录核连续画面。 | 旧握手、Range 回环及签装，真实读流起播格仍待。 [SFTP 实现](../archive/handoffs/2026-11/CODEX-2026-11-30-SFTP-AND-FTP-CLOSURE.md) |
| V10 原盘与剧集专项 | ISO/UDF 及队列从对应入口取证。区分 ISO 主标题、多轨与跨集，EOF 后停止和主动重播分别测。 | 变形金刚旧 ISO 出画，旧 iPad EOF 后主动重播有失败。 [ISO 样本](../archive/handoffs/2026-11/CODEX-2026-11-13-TRANSFORMERS-ISO-JELLYFIN-COMPARISON.md) · [片末证据](../archive/handoffs/2026-12/MUSE-2026-12-12-PX17-VIDEO-AIRPLAY-AND-EOF-DEVICE.md) |

「照片」筛选路径按图片扩展名收录，未计作视频或音频起播。 [移动端图片选择](../../ios/Nastart/Nastart/Features/Photos/PhotoSourceAdapter.swift) · [电视照片](../../tvos/NastartTV/Sources/TVPhotosView.swift)

## 音频入口

首声和稳态以物理输出或经授权的接收端回环为准。测连续 30 秒、曲间间隙、暂停及前跳后恢复，记录后台／锁屏、队列和原输出断开。实际授权样本分 FLAC 原流、常用有损和可得的多声道，记容器、编码、实际码率、采样率、声道、轨道及输出。无实际媒体则各字段记未观测，不用选择的画质档替代结果。**本轮全部实声格阻塞。**

| 编号 | 入口、平台与引擎 | 代表性路线、历史证据 |
| --- | --- | --- |
| A01 | iPhone／iPad Audio Station，移动 VLC 音频宿主 | FLAC 原流、服务端 MP3 档、AAC 分测。旧设备有部分时钟和路由。 [音频基线](../archive/handoffs/2026-12/MUSE-2026-12-08-AUDIO-BASICS-AIRPLAY-CARPLAY-READINESS.md) |
| A02 | iPhone／iPad Navidrome / Subsonic，移动音频宿主 | 选同曲原流 FLAC 与实际有损转码，原流与转码 Seek 分开。 [旧跨设备回执](../archive/handoffs/2026-12/MUSE-2026-12-08-IPAD-USB-NAVIDROME-CROSS-DEVICE-RECEIPT.md) |
| A03 | iPhone／iPad DSM 设备文件，标记音频内容 | MP3/M4A/FLAC 同目录、队列及原轨。 [文件请求](../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) |
| A04 | iPhone／iPad Jellyfin 音乐 | 静态 Audio API，按实际宿主和编码报告。 [曲目与专辑](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) |
| A05 | Apple TV Audio Station，电视 KSPlayer 音频宿主 | FLAC 原流、实际转码档，实声与暂停回读另看 HDMI。 [电视音频宿主](../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) |
| A06 | Apple TV Navidrome / Subsonic，电视音频宿主 | 原流与转码 Seek 各记；不能用模型回归关闭电视实声。 [电视曲库](../../tvos/NastartTV/Sources/TVNavidromeView.swift) |
| A07 | Apple TV DSM 设备文件，文件行的音频动作 | 同目录队列，MP3/M4A/FLAC 实际选曲、暂停与复播。 [电视文件入口](../../tvos/NastartTV/Sources/TVNASViews.swift) |
| A08 | Apple TV Jellyfin 音轨条目 | Audio 端点协商，进入 TVUnifiedPlayback，按实跑 plan 核 AV/KS 引擎。 [服务端路由](../../tvos/NastartTV/Sources/TVJellyfinClient.swift) · [统一宿主](../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift) |
| A09 | 四端网络媒体海报墙 | 播放门槛要求 file.isVideo。WebDAV/SMB/FTP/SFTP 海报墙的独立音频项不适用。 [代码门槛](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift) |

## 投屏分项

| 方式 | 现场口径 | 本轮 |
| --- | --- | --- |
| 移动端应用内视频投屏 | 合格 DSM/Jellyfin 原文件 MP4/M4V/MOV，长度已知、偏移为零且由认证代理持有。用小片验证完整本机准备、接收端音画、暂停／Seek、断开及清理。 [投送实现](../../ios/Nastart/Nastart/Playback/VideoAirPlay.swift) | 实际接收阻塞；原片与回退另有离线证据。 |
| 其它来源／格式的应用内视频动作 | MKV、ISO 和其它服务触发不支持提示时核同片返回，独立于系统镜像。 | iPad 旧拒绝路径保存，未在本轮复跑。 [旧回执](../archive/handoffs/2026-12/MUSE-2026-12-12-PX17-VIDEO-AIRPLAY-AND-EOF-DEVICE.md) |
| 移动音频的系统 AirPlay 选择 | 同一文件、同一输出与音量，分别对比手机本机、Mac 本机与 Mac 接收。记路由、0–2 秒切换及之后连续 30 秒，区分闷、失真、断续或音量。 | MacBook/TV 接收待机核对。原发送端不在场，未实听。 |
| 系统屏幕镜像 | 走系统控制中心，确认实际接收画面与镜像音频，切回后回原界面。 | 未操作控制中心，真实镜像阻塞。 |
| Apple TV 实体遥控、HDMI、断开切回 | 实体确认暂停/Seek/Back/Home、界面焦点与 HDMI 或原输出的连续性。 | 系统 AirPlay 待机实屏；需真实遥控和接收端观察。 |
| 可核对的接收端素材 | 同一份带中高频的授权片段或已校验的多频段样本，固定输出进行对照。 | 本机仅解码核对文件，本轮无串流或录音。 [样本与日志](../archive/handoffs/2026-12/CODEX-2026-12-20-MEDIA-MATRIX-AND-AIRPLAY-PREFLIGHT.md) |

记录每行的设备、系统、安装关联与完整包 SHA-256、开始/退出时间、终端网络及真实回源、媒体规格和动作边界。投屏再记录接收端实际输出、画面或声音、路由阶段和断连恢复。音频诊断按同一次 generation、transition 及两端时标对齐。
