# 统一音频架构与三端播放体验设计方案（2026-12-06）

> **状态**：设计草案与实施拆分（待用户确认后开始第 1 批产品代码修改）
> **基线**：`main@9f6f095c` + 当前完整工作树（只读盘点，未改任何产品源码，未动真机、NAS、账号、证书与歌单）
> **设计输入与约束边界**：[音频竞品对照与重构输入](../archive/handoffs/2026-12/MUSE-2026-12-06-AUDIO-COMPETITOR-REDESIGN.md)

---

## 0. 竞品参考与证据边界（严格区分已证与未测）

本方案吸收 [MUSE-2026-12-06-AUDIO-COMPETITOR-REDESIGN.md](../archive/handoffs/2026-12/MUSE-2026-12-06-AUDIO-COMPETITOR-REDESIGN.md) 的结构长处与 Nastart 当前基线能力，同时严守以下原则：

- **报告中标为“未测”的竞品行为，均不作为已证实前提**：
  - iPhone：`音流 1` 的全屏手势滑屏 / 点词跳转 / 定时播放 / 真实出声（未测）；`DS One` 的 iPhone 逐字跟随 / 点词 / 拖条暂停表现 / 真实出声（未测）；`Navid Music` 的点词定位 / 多账号边界（未测）。
  - iPad：`音流 1`（未登录 / 未装）；`音流 2` 的竖屏 / 分屏 / 点词 / AirPlay / 定时（未测）；`DS One` 的竖屏 / 关栏保持意图 / 旋转（未测）；`Navid Music`（未登录未测）。
  - Apple TV：`DS One` 的播放页 / 歌词 / 队列实屏截图（超时未完成）；`音流 2` 的焦点移动 / 点词寻址 / 物理 Siri Remote 实测（未测）。
- 因此，本文所有交互规范（尤其断点续播/跳转保持播放意图、tvOS Focus 返回落点、双端 VoiceOver/Focus 顺序）均以 **Nastart 可验证真机/模拟器结果** 为设计验收准绳，而不是假定竞品在未测项上无缺陷。

---

## 1. 总体信息架构（三入口共享会话与队列、隔离源权限与资产）

### 1.1 共享 vs 隔离边界

| 层次 | 是否共享 | 设计规则 |
| :--- | :--- | :--- |
| **统一音频入口壳与首页结构** | 共享同一套 IA 节奏 | `来源与搜索 → 分类导航 → 真实专辑 → 历史 / 发现`，去掉重复顶栏推荐大卡。 |
| **活动播放会话 (`Active Session`)** | **跨来源共享一个** | 同一设备（iPhone / iPad / Apple TV）同时只维护一个活动音乐会话与一个迷你条/正在播放入口；切去 Navidrome、Audio Station 或设备文件浏览，背景音乐不中断；从任一来源新点播一首（或确认切队列）才原子替换当前会话。 |
| **播放队列 (`Queue`)** | **单队列多来源混排/替换** | 每条入队曲目均带实例唯一 `id: UUID` 与来源快照 (`AudioTrackSourceDescriptor`)；允许从 Audio Station / Navidrome / 设备文件执行「下一首播放」或「添加到队列末尾」，但每条项的 **流地址、TLS 策略、鉴权头、收藏与歌单能力** 各自独立携带，不串号、不越权。 |
| **鉴权 / TLS / 证书 / 账号切换** | **严格按来源 + 授权代次隔离** | `AudioStationSession` (`authorizationGeneration`)、`SubsonicSession` (`endpoint + user`)、`DSMSession` (`fileStationOpenURL + allowsSelfSignedCertificates`) 各自独立鉴权；任一来源切换账号/注销时，仅失效或清理归属该授权代次的曲目操作桥、封面请求与可写能力，不覆盖其他来源凭据，也不改 DSM 域名与端口。 |
| **收藏 / 歌单写入** | **按源能力与权限隔离** | **Audio Station**：`喜欢` 严格标注「仅本机收藏」，不写群晖评分；`加入歌单` 仅列可编辑个人歌单，只读/跨授权明确提示拦截。**Navidrome / OpenSubsonic**：支持服务端 `star` / `unstar` 与可写歌单操作（先能力探针 + 回读校验，只读时退回本地并明示）。**设备文件 (SMB/WebDAV/File Station)**：保留只读目录约定，提供本机收藏，隐藏「加入远端歌单」写入。 |
| **繁简显示与版本匹配** | **展示转换 / 检索原字** | 设定「歌词与曲目文本：随系统 / 简体 / 繁体或原文（默认随系统或保留原文，开关可控）」；仅在最终 UI `Text` 渲染层转换，**严禁** 在 `albumTracks` 精确版本匹配、`getcover` 请求、`Subsonic` 搜索与 `LRCLIBClient` 查询前改写原字或元数据。 |

### 1.2 三来源音乐首页优先级排序

所有音乐首页（iPhone、iPad、Apple TV）从上到下遵循同一信息权重：

1. **第一层：来源切换与全局/当前源搜索**
   - 顶栏左侧：来源胶囊或分页切换（`Audio Station` / `Navidrome` / `设备音乐目录`，显示连接状态与账号摘要；未连源可直接展开登录/认证，不阻断其他已连源）。
   - 顶部紧凑搜索条（支持按歌曲 / 专辑 / 歌手检索，展开键盘时不摧毁底层页面状态；iOS 16 严禁触发 `TabView` root ID 重建）。
2. **第二层：分类快捷导航**
   - `专辑`、`歌曲`、`歌手`、`歌单`、`文件夹`（按源能力启用/禁用，如 Navidrome 无 NAS 原始文件夹则不误显示文件目录；目录浏览沿用已修复的自环/祖先环/同父重复行防护）。
3. **第三层：真实专辑（主角）**
   - 顶部直达行 `我的专辑 · 查看全部`（显示真实数量，一键进完整专辑视图，不再把「曲库」叠一层）。
   - 真实专辑网格/书架（以服务端实际专辑列表、专辑歌手、年份、曲目数为主，无大图暴力裁剪）。
4. **第四层：历史与发现（次席）**
   - `最近播放 / 继续上次队列`（当存在有效断点队列 snapshot 时呈现，可一键恢复或清除）。
   - `发现` 横向封面架（标准触屏/焦点横滑；移动端无当前项彩色描边与强制居中吸附，封面与标题共用同一稳定 ID，短拖 ≥ 阈值不误触发进详情）。

---

## 2. 现有代码盘点与复用 / 重构矩阵

### 2.1 现有播放会话、队列与三源落点盘点

| 模块 | 当前 iPhone / iPad 落点 | 当前 Apple TV 落点 | 当前关键差异与缺口 |
| :--- | :--- | :--- | :--- |
| **全局宿主 (`Host`)** | [AppTabRootView.swift](../../ios/Nastart/Nastart/App/AppTabRootView.swift#L9-L95) 持有 `@StateObject AppPlaybackHost` -> `.folderPlaybackCover(host:)` + `miniPlayer` | **无全局宿主**：[TVAudioStationView.swift](../../tvos/NastartTV/Sources/TVAudioStationView.swift#L721) (`playbackSelection`)、[TVNavidromeView.swift](../../tvos/NastartTV/Sources/TVNavidromeView.swift#L425) (`playback`)、[TVNASViews.swift](../../tvos/NastartTV/Sources/TVNASViews.swift#L1683) (`audioPlayback`) 各自私有 modal，退出页面或关闭 player 即 `.onDisappear { session.stop() }` | **tvOS 致命缺口**：三入口不共享播放会话，关掉全屏播放器音乐直接停播，也没有电视端「正在播放」常驻入口。 |
| **播放会话 (`Session`)** | [FolderPlaybackPresentation.swift](../../ios/Nastart/Nastart/Playback/FolderPlaybackPresentation.swift#L36) (`FolderPlaybackSession`) 管理当前 `AudioPlaybackTrack` + `AudioPlaybackSession` (MobileVLCKit) + `MPRemoteCommandCenter` | [TVAudioPlayerView.swift](../../tvos/NastartTV/Sources/TVAudioPlayerView.swift#L423) (`TVAudioPlaybackSession`) 直接耦合 KSPlayerLayer、Seek 代次状态机 (`TVAudioSeekState`)、歌词、封面和 `MPRemoteCommandCenter` | iOS `AudioPlaybackTrack` 元数据优先读 `AudioStationPlaybackMetadata`，对 Navidrome / 文件源的元数据与操作桥（收藏/歌单）未抽象统一模型。 |
| **队列 (`Queue`)** | [MediaPlaybackQueue.swift](../../ios/Nastart/Nastart/Playback/Core/MediaPlaybackQueue.swift#L20) `OrderedPlaybackQueue<MediaPlaybackRequest>` (`typealias MediaPlaybackQueue`) | 同一 `OrderedPlaybackQueue<TVAudioTrackRequest>` | 1) `append` / `insertNext` 按 `request.id (UUID)` 去重，支持同曲目作为不同实例入队，但 **需要显式「同歌重复实例 ID 生成策略 + UI 以 `instance.id` 为 ForEach 键 + repeat/shuffle 边界覆盖测试」**。<br>2) `OrderedPlaybackQueue` 缺少原生的跨源能力描述与队列表达。 |
| **Audio Station 源** | [AudioStationLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift#L1123) + [AudioStationClient.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift) | [TVAudioStationView.swift](../../tvos/NastartTV/Sources/TVAudioStationView.swift#L714) (`TVAudioStationEntry` + `TVAudioStationStore`) | 已有 `AudioStationPassthroughPreferences`、目录环路防护、`getcover` 空 `album_artist_name` 修正、`AudioStationLocalFavoritesStore`、`AudioStationTrackActionBridge`。 |
| **Navidrome / Subsonic 源** | [NavidromeLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift#L13) + [NavidromeStore.swift](../../ios/Nastart/Nastart/Features/Launchpad/NavidromeStore.swift) + [SubsonicClient.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SubsonicClient.swift) | [TVNavidromeView.swift](../../tvos/NastartTV/Sources/TVNavidromeView.swift#L416) (`TVNavidromeEntry` + `TVNavidromeStore`) | `SubsonicClient` 目前缺少 OpenSubsonic `getLyricsBySongId`、`star`/`unstar`、歌单编辑 (`createPlaylist`/`updatePlaylist`)；队列复用 `playbackHost?.folder` 但 `NavidromeLibraryView` 首页仍走独立布局。 |
| **设备文件源 (SMB/WebDAV/File Station)** | [DevicesView.swift](../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift#L1473) (`prepareFolderPlayback`) + `AudioFolderArtworkMatcher` + sidecar `.lrc` | [TVNASViews.swift](../../tvos/NastartTV/Sources/TVNASViews.swift#L1683) + `TVAudioFolderQueueBuilder` | 已有按目录排队的音频队列、`AudioListResumePolicy` 与同目录封面/LRC 匹配，但缺乏与另两个音源共享的「音乐首页聚合」与统一播放中操作面板。 |
| **歌词与展示文本** | [AudioLyrics.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioLyrics.swift#L185) `AudioLyricsPresentation` + `LRCLIBClient` + `AudioDisplayText` | 共用 `AudioLyricsParser` / `AudioLyricsPresentation` / `LRCLIBClient` | **当前缺陷**：`AudioLyricsPresentation.setLines` 强制执行 `AudioDisplayText.simplified`，无法切回原文/繁体；缺少低置信度（时长/标题/歌手偏差过大）拦截提示。 |
| **音质与格式标签** | `AudioPlaybackTrack` (`AudioTrackMetadata`) + `session.formatLabel` | `TVAudioPlaybackSession.formatBadge` (`item.fileExtension` + `metadata.sampleRate`) | 若直接拼 `metadata.sourceQuality` 或转码目标后缀，可能在转码/回退时造成误导；需区分为「服务端源文件规格」与「实际播放解码流规格」。 |

### 2.2 底层能力复用与重构清单

- **原封不动复用（不可破坏现有已验收路径）**：
  1. **音视频引擎与解码器**：iOS 音频继续复用 `AudioPlaybackSession` (MobileVLCKit)；tvOS 音频继续复用 `TVAudioPlaybackSession` 内部的 `KSPlayerLayer` 与 `TVAudioSeekState`（带代次取消、±15 秒与歌词点击保留播放/暂停意图）；**全部视频与 ISO 原盘路径**（`GreenfieldPlaybackLaunchRequest`、`FilePreviewView` 视频路径、`TVLibraryView`、`TVISO`）**零改动**。
  2. **下载与流策略**：`AudioStationClient.streamURL`（直连 / MP3 / WAV / 蜂窝自动转码策略）、`SubsonicClient.streamURL`、`DSMSession.fileStationOpenURL`、`PlaybackDownloadMeter` 原封保留。
  3. **元数据、封面、歌词解析与存储**：`AudioTrackMetadata.read`、`AudioLyricsParser`、`LRCLIBClient`、`AudioFolderArtworkMatcher`、`AudioNowPlayingBackdrop`、`TVAudioArtworkCandidate`（含严格版本回填门控）、`LocalPlaybackResumeStore`、`PlaybackSleepTimer`。
  4. **网络与认证基座**：`NetworkMediaTLSAnchorRegistry`、`TVAudioMetadataTrustDelegate`、Keychain 存储、DSM 连接地址保持策略（域名＋端口不可擅改内网 IP）。
- **必须新增或轻量抽象的边界**：
  1. **`TVAudioPlaybackHost`（tvOS 全局共享宿主）**：放在 `TVHomeView` / `TVRootNavigationShell` 根环境，使 tvOS `TVAudioStationEntry`、`TVNavidromeEntry`、`TVNASFiles` 播放音频后关闭全屏页面时**继续后台播放**，并在三端入口与顶栏露出「正在播放」快捷返回按钮。
  2. **`AudioTrackCapabilities` & `AudioTrackSourceMetadata`**：统一 iOS `MediaPlaybackRequest` 与 tvOS `TVAudioTrackRequest` 上携带的歌手/专辑/来源音质/收藏能力/可写歌单桥/音源类型，使播放器的「封面 / 歌词 / 队列 / 更多」不区分是哪家 UI 启动的。
  3. **`AudioDisplayPreference`（「随系统 / 简体 / 原文」）**：放入全局播放器设置（独立拆出 **音频设置** 与 **视频设置** 区块），仅作用于展示文本，不改底层查询与匹配。
  4. **`RealStreamFormatEvidence`（实测流证据）**：只有当播放器实际打开流并取得解码器采样率/位深/声道/码率（或确认为转码流后）才更新当前播放格式徽标，与「源文件元数据」字段明显分开标识。

---

## 3. 分端交互与界面设计蓝图

以下针对 **iPhone**、**iPad**、**Apple TV** 分别给出 **5 大核心页面**（音乐首页、正在播放-封面、歌词、队列、更多）的线框布局、控件层级、导航路径、默认焦点与返回落点，以及异常/边界状态矩阵。

---

### 3.1 iPhone 端设计（优先兼容 iOS 16.3.1，单栏触控）

> **关键约束**：严格遵守 [AppTabRootView.swift](../../ios/Nastart/Nastart/App/AppTabRootView.swift#L105) 的 iOS 16 保护：绝不在 iOS 16 下通过递增 `tabRootGeneration` 重建 `TabView` 根节点；`TabView` 底部 `safeAreaInset` 稳定挂载单一 `MiniPlayerBar`。

#### A. 页面线框与控件层级

##### (1) iPhone · 音乐首页
```text
+------------------------------------------+
| < 返回   音乐         [源: AudioStation v]|  <- 顶栏：来源切换胶囊 + 连接状态点 + […] 策略菜单
+------------------------------------------+
| [ 🔍 搜索歌曲、专辑或歌手                ] |  <- 搜索入口（点按展开 inline 输入框，不重建 Tab）
+------------------------------------------+
| [ 专辑 ] [ 歌曲 ] [ 歌手 ] [ 歌单 ] [夹]  |  <- 一级分类横向胶囊栏（按当前源能力显示）
+------------------------------------------+
| ▣ 我的专辑 · 查看全部          128   >   |  <- 直达真实专辑页（整行 ≥ 48 pt）
+------------------------------------------+
| 真实专辑（2 列紧凑卡片 / 按需横架）        |
| +----------------+  +----------------+   |
| | [Cover 1:1]    |  | [Cover 1:1]    |   |
| | 十一月的肖邦    |  | 七里香          |   |
| | 周杰伦 · 2005   |  | 周杰伦 · 2004   |   |
| +----------------+  +----------------+   |
+------------------------------------------+
| 最近播放 / 继续上次队列（有记录时才显示）   |
| | ▶ 继续：夜曲 等 12 首            [×] | |
+------------------------------------------+
| 发现（标准触屏横滑，无彩色描边，不强制吸附）|
| [Cover 1]  [Cover 2]  [Cover 3] ->       |
+==========================================+
| [♪] 夜曲 · 周杰伦          [▶] [≣]      |  <- 共享 MiniPlayerBar（来源透明）
+------------------------------------------+
```

##### (2) iPhone · 正在播放（封面 / 歌词 — 底部同页切换）
```text
        [ 封面模式 ]                              [ 歌词模式 ]
+----------------------------------+     +----------------------------------+
|  v 收起        [来源徽标]   ⋯    |     |  v 收起        [来源徽标]   ⋯    |  <- 顶栏 (44×44 pt 热区)
+----------------------------------+     +----------------------------------+
|                                  |     |   词：方文山  曲：周杰伦          |  <- LyricsCredits
|   +--------------------------+   |     |                                  |
|   |                          |   |     |   一群嗜血的蚂蚁 被腐肉所吸引    |  <- 柔弱态 .53 alpha
|   |      [ 1:1 圆角封面 ]     |   |     | ▶ 我面无表情 看孤独的风景      |  <- 高亮态 + 锚点居中
|   |       (支持轻点切歌词)    |   |     |   失去你 爱恨开始分明            |  <- 点按跳至此句(保播意)
|   |                          |   |     |   失去你 还有什么事好关心        |
|   +--------------------------+   |     |                                  |
|                                  |     |            ...                   |
| 夜曲 (Nocturne)            [♡]   |     +----------------------------------+
| 周杰伦 · 十一月的肖邦             |     | 夜曲 · 周杰伦               [♡]  |  <- 精简为单行以便歌词区更大
| [FLAC · 44.1 kHz · 实测直通]     |     +----------------------------------+
+----------------------------------+     | ───────●─────────────────────── |
| ───────●─────────────────────── |     | 01:12                     03:46  |
| 01:12                     03:46  |     +----------------------------------+
+----------------------------------+     |    |<         [ ❚❚ ]        >|   |
|    |<         [ ❚❚ ]        >|   |     +----------------------------------+
|    ↺                       🔀    |     | [ 封面 | 歌词* ]          [ ≣ ]  |  <- 底部稳定切换器 + 队列
+----------------------------------+     +----------------------------------+
| [ 封面* | 歌词 ]          [ ≣ ]  |
+----------------------------------+
```
*(说明：底部加入显式 `[ 封面 | 歌词 ]` 双态切换胶囊 + `[ ≣ ]` 队列按钮，解决之前仅有右上/右下小图标或纯靠点击封面的可发现性问题，同时保留「点击封面也可翻去歌词」的便捷手势。)*

##### (3) iPhone · 队列 (`Sheet: [.medium, .large]`) & 更多 (`Sheet: [.medium, .large]`)
- **队列 Sheet**：顶部吸顶摘要（`播放队列 · 共 X 首 · [循环模式] [随机] [清空]`）-> 固定格式行（左侧拖动手柄仅编辑态出现 + 序号/正在播放波纹 + 1:1 缩略图/来源角标 + 曲名与歌手 + 右侧固定等宽时长列 `03:46`）。支持「同一首曲目重复出现」按 `instance.id` 高亮当前唯一项，不被误判为多行同时高亮。
- **更多 Sheet**：
  1. 曲目操作区：`喜欢 / 取消喜欢`（按真实来源展示「仅本机收藏」或「Navidrome 已星标」说明）+ `加入歌单…`（下钻二级选单）。
  2. 播控与路由区：`后退 15 秒` / `前进 15 秒`、`音频输出 (AirPlay)`、`倍速 (0.5×–2.0×)`、`睡眠定时（本首结束后 / 15–60 分钟）`。
  3. 音质与词源诊断：`实测流：FLAC · 44.1 kHz / 16-bit`、`源文件：...`、`词源：内嵌 / 旁路 LRC / LRCLIB / OpenSubsonic`、`歌词语言：随系统 / 简体 / 原文`。

#### B. iPhone 导航、焦点与 VoiceOver 返回落点
- **打开播放器**：点击 `MiniPlayerBar` 或列表单曲 -> `.fullScreenCover` 弹出 `DedicatedAudioPlayerView`。
- **VoiceOver / 焦点顺序**：
  - 封面态：`收起 (audio.player.minimize)` -> `更多` -> `专辑封面` -> `曲名/歌手` -> `喜欢` -> `进度条` -> `上一曲 / 播放·暂停 / 下一曲` -> `底部 [封面 | 歌词] 切换器` -> `队列`。
  - 打开队列/更多 Sheet 后关闭，VoiceOver 焦点回到触发按钮（`playback.queue.open` 或 `audio.player.more_menu`）；从全屏播放器点击 `收起` 或下滑关闭后，MiniPlayerBar 仍保持可聚焦并实时更新进度。
- **搜索键盘与竖滑冲突防护**：横滑架 `AudioStationDiscoveryShelf` 与全局竖滚解耦；短拖 `>= 10 pt` 取消点击手势，不误开专辑。

---

### 3.2 iPad 端设计（竖屏紧凑 vs 横屏按需分栏）

> **关键原则**：横屏宽尺寸 (`horizontalSizeClass == .regular && width >= 760 && width > height`) 支持右侧 **按需分栏抽屉 (`无侧栏 / 歌词 / 队列`)**，不强迫常驻；分栏开关、队列编辑或旋转屏幕时，播放/暂停意图与进度条位置完全保留。

#### A. 页面线框与布局模式

##### (1) iPad · 音乐首页（Sidebar + 多列内容区）
```text
+---------------+-------------------------------------------------------------+
| 侧边栏         | 音乐首页 · [来源: Navidrome v]       [🔍 搜索] [↻] [⋯ 策略] |
|  启动台        +-------------------------------------------------------------+
|  设备与文件    | [专辑]  [歌曲]  [歌手]  [歌单]  (横排胶囊 + 数量徽标)        |
|  任务          +-------------------------------------------------------------+
|  我的          | ▣ 我的专辑 · 查看全部                              248  >   |
|               +-------------------------------------------------------------+
|               | 真实专辑（自适应 4~5 列网格，完整 1:1 封面）                 |
|               | [Album 1]   [Album 2]   [Album 3]   [Album 4]   [Album 5]  |
|               +-------------------------------------------------------------+
|               | 历史：最近队列 / 继续播放            发现（标准横滑封面架）   |
+---------------+-------------------------------------------------------------+
|                        [♪] 夜曲 · 周杰伦 · 01:12/03:46     |<  [▶]  >| [≣] |
+-----------------------------------------------------------------------------+
```

##### (2) iPad · 正在播放（横屏三种按需态 + 竖屏单栏态）
```text
【横屏态 A：专注单列（默认/均关闭右栏）】     【横屏态 B：右栏按需展开（歌词 OR 队列）】
+--------------------------------------+     +-------------------+------------------+
| v 收起   [来源徽标]   [歌词] [队列] ⋯ |     | v 收起   [来源]   | [歌词* | 队列 | ×]|
+--------------------------------------+     +-------------------+------------------+
|                                      |     |  +-------------+  | ▶ 我面无表情...  |
|          +----------------+          |     |  |  1:1 封面   |  |   失去你 爱恨... |
|          |    1:1 封面    |          |     |  +-------------+  |   失去你 还有... |
|          +----------------+          |     |  夜曲       [♡]   |   （或实时队列    |
|      夜曲 · 周杰伦 · 十一月的肖邦     |     |  周杰伦 · 专辑     |    支持拖拽重排  |
|      ───────●────────────────────    |     |  ───●───────────  |    与点击切歌）  |
|         |<     [ ❚❚ ]     >|         |     |    |<  [❚❚]  >|   |                  |
+--------------------------------------+     +-------------------+------------------+
```
- **竖屏 iPad (`width <= height` 或分屏半屏 Compact)**：自动降级为单栏触控布局（复用 iPhone 底部 `[ 封面 | 歌词 ]` + `Sheet` 队列/更多），横竖屏旋转或 Stage Manager 拖拽宽度越过 `760 pt` 阈值时平滑过渡状态：**`inspectorMode` (`.none` / `.lyrics` / `.queue`) 保留在会话视图模型状态中**（横屏右栏歌词 -> 旋转至竖屏时平滑切入全屏歌词区，不丢失当前所在状态）。
- **iPad 更多面板**：使用 Popover（紧贴右上角 `⋯` 按钮锚定，不遮挡封面与歌词交互）或在 Compact 宽度自动退化为 `.sheet(.medium, .large)`。

#### B. iPad 导航、状态保持与焦点
- 支持硬件键盘快捷键映射：`Space` 播放/暂停、`←/→` ±15 秒（非文本输入焦时）、`⌘+L` 切换歌词、`⌘+J` 切换队列、`Esc` 关闭 `更多`/侧栏（优先关闭浮层，不误退出播放器）。
- `Navidrome` / `AudioStation` / `设备文件` 在 iPad `AppTabRootView` 使用稳定的非重建容器（iOS 17 及以下 `NavigationSplitView` + `ZStack`，iOS 18 `.tabViewStyle(.sidebarAdaptable)`），MiniPlayerBar 位于 `detail` 底部并跨 Tab 持久显示。

---

### 3.3 Apple TV 端设计（10-foot 焦点驱动 + 电影详情式融底）

> **核心重构**：引入全局 `TVAudioPlaybackHost`，让 TV 端 3 个入口共享同一个长生命周期 `TVAudioPlaybackSession` 与队列；关闭 `TVAudioPlayerView` 时默认**收起回到浏览页并继续在后台播放**（仅在显式点击「停止并清队列」或定时结束后停止）。

#### A. 页面线框与 FocusSection 结构

##### (1) Apple TV · 音乐首页
```text
+------------------------------------------------------------------------------+
| 🎵 音乐中心 · Audio Station [切换源]          [▶ 正在播放: 夜曲]  [🔍]  [⋯]  | <- FocusSection 1 (Top Bar)
+------------------------------------------------------------------------------+
|  [ 专辑 ]   [ 歌曲 ]   [ 歌手 ]   [ 歌单 ]   [ 文件夹 ]                        | <- FocusSection 2 (Categories)
+------------------------------------------------------------------------------+
|  真实专辑（我的专辑 128）                                      [查看全部 >]   | <- FocusSection 3 (Real Albums)
|  +----------+  +----------+  +----------+  +----------+  +----------+        |
|  | 1:1 封面 |  | 1:1 封面 |  | 1:1 封面 |  | 1:1 封面 |  | 1:1 封面 |        |
|  | 十一月.. |  | 七里香   |  | 范特西   |  | 叶惠美   |  | 魔杰座   |        |
|  +----------+  +----------+  +----------+  +----------+  +----------+        |
+------------------------------------------------------------------------------+
|  历史与发现： [▶ 继续上次队列 (12首)]     发现横架：[Album A] [Album B] ...   | <- FocusSection 4 (History/Discovery)
+------------------------------------------------------------------------------+
```
- **顶部常驻 `正在播放` 按钮**（仅在 `TVAudioPlaybackHost.isActive` 时显示）：用户按 `Menu` 退回音乐首页逛别的专辑/歌单时，可随手遥控上移聚焦并按 `Select` 立即回到同一 `TVAudioPlayerView` 全屏舞台，音乐零卡顿、零中断。

##### (2) Apple TV · 正在播放（电影详情式满屏融底 + 双组居中主控）
```text
+------------------------------------------------------------------------------+
|                                                                              |
|            (外围同色提取 + 径向柔化 + 底部强渐暗遮罩)                           |
|                   +-------------------------------+                          |
|                   |       主体封面清晰完整        |  <- 横图按高清阈值铺满   |
|                   |    (方/竖图不暴力裁成16:9；   |     方/竖图居中 + 融底   |
|                   |     低清图禁止超限放大)       |     无图回退主题色       |
|                   +-------------------------------+                          |
|                                                                              |
|   夜曲 (Nocturne)     周杰伦 · 十一月的肖邦       [FLAC · 44.1 kHz]          |
|   =========●=============================================================    | <- Focus: transport.scrubber
|   01:12                                                             03:46    |    (左右 ±15s, 不改播意)
|                                                                              |
|                  [ |< ]        [ ▶ / ❚❚ ]        [ >| ]                      | <- Group 1 绝对居中
|                   (首曲左占位)  (焦点永不偏移)     (尾曲右占位)               |
|                                                                              |
|            [ 歌词 ]             [ 队列 ]             [ 更多 ]                 | <- Group 2 绝对居中
+------------------------------------------------------------------------------+
```
- **构图规则**（继承并固化 [TVAudioArtworkLayout](../../tvos/NastartTV/Sources/TVAudioPlayerView.swift#L1400-L1437) 规范）：
  1. 高清横图（`width / height > 1.25` 且像素足够）：允许铺满屏幕，叠加底部暗色保护层保证底部控件对比度。
  2. 方图 / 竖图：居中放置在控制区上方，圆角 + 边缘软渐变遮罩融入由封面提取的 `AudioNowPlayingBackdrop` 调色板，不暴力裁成 `16:9`。
  3. 低清图（像素宽高过小，例如小于阈值，具体阈值与超限倍率按当前 `min(..., 1.35)` 保守限定不失真放大）：以清晰原尺寸居中卡片展示 + 周边大范围同色柔化延展，不强拉模糊全屏。
  4. 无图 / 404：使用主题底色 + 温和音乐符号占位，无空黑闪屏。

##### (3) Apple TV · 整屏歌词 / 队列 / 更多浮层
- **整屏歌词 (`TVAudioStageMode.lyrics`)**：从 Cover Stage 的「歌词」按钮一键进入。背景渐暗至 `0.78` 不透明度；顶栏标题 + `遥控器上下选词，按确定跳至此句`；左侧竖条 + 居中高亮当前句，遥控器上下聚焦切换可选词行时**暂停自动居中滚回**（避免用户在遥选歌词时被强制拉走），按 `Select` 立即跳词并**严格保持当前播放/暂停意图**。
- **队列舞台 (`TVAudioStageMode.queue`)**：单列清晰行（序号 + 来源小标 + 曲名 + 歌手 + 等宽时长）；聚焦当前播放行 (`queue.<current.id>`)；长按 / 上下文操作支持「移至下一首 / 上移 / 下移 / 从队列移除」；若队列存在同歌多次入队，按行 `instance.id` 独立控制焦点和移除。
- **更多选项 (`playbackOptions` 2 列大按钮网格)**：
  - Row 1：`循环模式 (关/全部/单曲)` | `随机播放 (开/关)`
  - Row 2：`播放速度 (0.5×~2.0×)` | `从头播放`
  - Row 3：`睡眠定时` | `停止播放并清空队列`（因为普通 `Menu` 退出只收起页面保留后台播放，这里必须给用户明确的彻底停止动作）
  - 曲目操作区（受来源能力约束）：`喜欢 / 取消喜欢（标明本机收藏或服务端）` | `加入歌单…`
  - 底部只读信息行：`实测流规格 · 源文件规格 · 词源` + `音频输出请在 Apple TV 控制中心切换 (AirPlay)`。

#### B. Apple TV 默认焦点、方向键流转与 Back / Menu 返回落点表

| 所在舞台 / 浮层 | 进入时默认焦点 (`preferredFocus`) | 上下左右焦点流转 | 按 `Back / Menu` (`onExitCommand`) 返回落点 |
| :--- | :--- | :--- | :--- |
| **音乐首页** | 若有「继续播放」或「正在播放」则落其上，否则落第一个可用分类/首张专辑 | 顶栏 (`正在播放`/`切换源`/`搜索`) ↔ 分类胶囊 ↔ 真实专辑网格 ↔ 历史/发现 | 退出音乐模块返回上一级页面（**若后台正在播放音乐，继续播放不中断**） |
| **封面舞台 (Cover)** | `transport.play`（播放/暂停大键） | `scrubber` (`←/→` ±15秒, `↓`) ↔ **Group 1** (`prev`/`play`/`next`) ↔ **Group 2** (`mode.lyrics`/`mode.queue`/`transport.options`)；`↑` 在无上层控件时不跳出屏幕 | **收起播放器画面退回音乐来源列表，音乐继续后台播放**，焦点回到入口触发卡片或首页 `正在播放` 按钮 |
| **整屏歌词 (Lyrics)** | 若有同步歌词：`lyric.<displayedLyricID>`，否则第一条同步歌词，再无歌词则落 `lyrics.heading` | `↑/↓` 切换可跳转歌词行；`Select` 触发 `seekToLyric` | 关闭歌词回到 **封面舞台**，焦点精确落回 `panelTrigger`（即 **`mode.lyrics`**，防止用户迷失回播放键） |
| **队列舞台 (Queue)** | `queue.<current.id>`（当前播放曲目实例行） | `↑/↓` 浏览队列；`Select` 切歌（同步写入原队列焦点实例 ID）；长按出队列编辑 | 关闭队列回到 **封面舞台**，焦点精确落回 **`mode.queue`** |
| **更多选项 (Options)** | `transport.repeat` | 2 列网格自然方向漫游 + 曲目操作区 | 关闭选项回到 **封面舞台**，焦点精确落回 **`transport.options`** |
| **子面板 (歌单选择 / 睡眠定时)** | 第一个可用歌单 / 当前激活定时项 | 列表纵向 `↑/↓` | 回到 **更多选项**，焦点落回 **`transport.addPlaylist`** 或 **`transport.sleepTimer`** |

---

## 4. 异常与边界状态矩阵（无图 / 无歌词 / 只读 / 断线）

| 异常/边界场景 | 音乐首页行为 | 封面舞台行为 | 歌词面板行为 | 队列 & 更多行为 |
| :--- | :--- | :--- | :--- | :--- |
| **1. 无图 / 404 / 解码失败** | 展示统一柔和底纹 + `music.note` / `square.stack` 占位卡片，文字标题/副标题仍左对齐；保留单行缓存诊断状态（Debug 可查 404/未回填原因），不显示裂图。 | 使用 `AudioNowPlayingBackdrop` 默认温和渐变色主题；居中显示清晰音符卡片（iOS/iPadOS）或纯净背景+可读文字（tvOS）；**绝不拿不匹配歌手/版本的他盘图片强行填充**。 | 背景保持稳定主题色，文字与高亮句对比度 ≥ 4.5:1。 | 队列缩略图显示简洁音符占位块，行高不变避免列表抖动。 |
| **2. 无歌词 / 无时间戳 / 低置信** | 不受影响。 | 底部「歌词」按钮保持可用（不隐藏），点击仍可进入解释原因，避免点不到而疑为失效。 | **2a. 加载中**：显示骨架/轻量菊花（可点击背景返回封面）。<br>**2b. 无歌词**：居中提示「当前曲目暂无歌词 · 已支持内嵌/LRC/在线匹配」。<br>**2c. 纯文本无时间戳**：完整展示文本（不居中逐行高亮，禁用点击跳转，明确提示「纯文本歌词（无时间轴）」）。<br>**2d. 低置信拦截**：当 `LRCLIBClient` 返回候选与原歌名/歌手/时长偏差超出安全门限时，拒绝直接乱挂，改提示「在线歌词匹配差异较大，已跳过展示」防止唱错歌。 | 更多菜单「词源」明确显示 `无歌词` / `内嵌纯文本` / `旁路 LRC` / `LRCLIB（已校验）` 等实情。 |
| **3. 只读权限（不支持喜欢或写歌单）** | 浏览正常；曲目上下文菜单若账号只读，禁用或标明受限。 | 封面心形或更多里区分处理。 | 不受影响。 | **Audio Station**：`喜欢` 文案固定为「喜欢（仅本机收藏）」+ 脚注声明不回写 NAS/评分；`加入歌单` 只列出 `playlist.isEditable(in: session) == true` 的个人歌单；若账号全只读或中途切换授权，明确显示「当前账号为只读权限或授权已切换，无法写入歌单」。<br>**设备文件**：隐藏远端歌单写入入口，保留本机收藏。 |
| **4. 断线 / 会话过期 / 弱蜂窝超时** | 顶栏来源胶囊标黄/红点显示「已断开/需要重新验证」，保留已有界面结构与手动「重试/重新连接」，**不清空用户保存的首页地址/域名**，**不把域名偷偷改成内网 IP**。 | 缓冲超时或流失败时顶部悬浮非阻塞胶囊提示（如「网络连接超时，点击重试」+ `重试` 按钮）；不自动丢失当前队列和已保存断点，等待恢复后从断点续播。 | 歌词请求失败静默降级为本地内嵌/旁路 LRC 或提示「无法连接歌词服务」，不影响音频解码本身。 | 加入歌单写入若因断线/401 失败，保留选择弹窗并提示具体失败原因，支持点击重试而不丢失目标选区。 |

---

## 5. 核心功能语义与质量准绳

1. **连续操作下保留播放/暂停意图（iPhone / iPad / Apple TV 全端一致）**
   - 用户处于 **暂停态** 时：点击歌词行跳转、拖拽/松手进度条、连续快点多次 `±15 秒`、在队列切回首末位置或旋转 iPad 分栏，**完成后必须仍保持暂停态**，绝不因为底层 seek 完成回调而自动偷播。
   - 用户处于 **播放态** 时：上述全部操作完成后继续恢复播放，并由最新操作代次 (`generation`) 裁决，旧的过期寻址回调全部丢弃。
2. **重复队列项、列表循环与随机独立验证**
   - `OrderedPlaybackQueue` 允许将「同一首原始歌曲（如同一 `song.id` 或 file path）」多次入队为多个独立队列实例（每次入队分配新 `instanceID: UUID`）。
   - UI 列表高亮、队列编辑删除、当前焦点定位只认 `instanceID`，不认 `song.id`，防止删/点其中一行导致重复项一起变化。
   - **随机 (`Shuffle`)** 仅重排未来待播顺序并将当前播放实例置首（不丢掉重复实例），取消随机时回到用户调整后的原始顺序（`requests`），**单曲循环 / 列表循环 / 关闭循环** 与随机模式形成正交 3×2 矩阵独立可测。
3. **跨端格式徽标「实际流证据」原则**
   - 严禁把「用户选择的设置（例如选择 Direct 或 320k 转码）」或「文件扩展名」直接当作正在播放的实测规格展示给用户。
   - `AudioFormatEvidence` 明确拆两段（无证据则省略，不伪造）：
     - `实测流`：来自 MobileVLCKit / KSPlayer 实际打开渲染器后回报的编码/采样率/位深/声道（如 `FLAC · 44.1 kHz` / `MP3 · 320 kbps`）。
     - `源文件`：来自 Audio Station / Subsonic 原始曲目记录（如 `源文件 ALAC 96 kHz · 当前蜂窝自动转码 MP3`），只有当转码与源不同且服务端提供真实值时并排辅以说明。
4. **音频 / 视频设置分层拆分**
   - 在 iOS [PlayerSettingsView](../../ios/Nastart/Nastart/Features/Mine/MineView.swift#L886) 与 tvOS `TVPlayerSettingsView` 内，将原有混在一起的播放设置拆分为 **视频播放**（硬解、缓存、字幕、画质等）与 **音频播放**（音频直通与蜂窝转码策略、繁简歌词/曲目文本开关 `随系统/简体/原文`、单曲续播策略区分长音频/短歌、后台与锁屏默认行为）两组互不干扰。

---

## 6. 分阶段实施与验收拆分

> 以下每一阶段结束均单独交付：改动文件清单、可编译候选、隔离测试结果（含模拟/UI 测试关键截图），真机实测与实物验收交给 **Muse** 签装后执行，不混报结果。

### 第 0 批：设计确认（本阶段 · 无代码修改）
- **交付**：本设计文档（iPhone / iPad / Apple TV 五页线框、焦点表、边界矩阵、代码盘点与分批拆分）。
- **准出条件**：用户确认布局方向、底部封面/歌词切换交互、tvOS 后台续播 `Host` 模型与繁简策略后，解锁第 1 批编码。

### 第 1 批：跨来源共享音频宿主骨架 + 播放 UI 核心交互对齐
- **改动范围**：
  1. **tvOS**：抽离独立 `TVAudioPlaybackHost` 注入 `TVHomeView` 根环境；让 `TVAudioStationEntry`、`TVNavidromeEntry`、`TVNASFiles` 全部接入同一共享宿主；退出全屏播放器保持后台播放并在首页/各音乐列表顶栏显示「正在播放」回访按钮；确认 `Menu/Back` 精确归还焦点到 `panelTrigger`（`mode.lyrics` / `mode.queue` / `transport.options`）。
  2. **iOS / iPadOS**：`DedicatedAudioPlayerView` 底部落位清晰可触及的 `[ 封面 | 歌词 ]` 双态切换控件与 `队列` 按钮；iPad 横屏分栏维持 `inspectorMode` 状态保持；严格验证 iOS 16.3.1 下 `TabView` 不重建。
  3. **队列与播控语义**：为同歌多实例入队（`instanceID`）补齐隔离单测；统一验证「歌词点按 / 拖条 / 连续 `±15 秒`」在播放态与暂停态均保持原始意图；完善 3×2 循环/随机状态机测试。
- **阶段验收（先离线/模拟器，再 Muse 真机）**：
  - *离线 / 模拟器*：`iPhone 13 (iOS 16+ 语义兼容)`、`iPad` 横竖屏切换、Apple TV `TVClientTests` Focus 返回状态与同曲多实例队列单测全部绿灯 + UI 前后截图。
  - *待 Muse 真机*：iPhone 13 (iOS 16.3.1) 点词/滑条/连跳保持意图；Apple TV 实体 Siri Remote Back 焦点返回与后台切页继续出声。

### 第 2 批：统一音乐首页壳、跨源元数据/歌词/封面严谨化与歌单权限对齐
- **改动范围**：
  1. **音乐首页重组**：统一 `AudioStationLibraryView` / `NavidromeLibraryView` / TV 对应视图层级为 `来源切换+搜索 → 分类导航 → 我的专辑·查看全部 + 真实专辑 → 历史 / 发现`；保持三个源鉴权、TLS 策略与凭据绝对隔离，不修改 DSM 地址。
  2. **繁简开关与歌词校验**：在 `PlayerSettingsView` / `TVPlayerSettingsView` 新增「音频文本显示（随系统 / 简体 / 原文）」，剥离 `AudioLyricsPresentation` 强转耦合；为 `LRCLIBClient` 与原曲目引入合理时长/名目置信度门槛，新增纯文本与低置信降级提示。
  3. **Navidrome / OpenSubsonic 能力补齐**：按能力扩展 `SubsonicClient` 歌词 (`getLyricsBySongId`)、`star` / `unstar`、可写歌单接口及只读报错处理；保留 Audio Station「仅本机收藏」显式披露。
- **阶段验收**：
  - *离线 / 模拟器*：HTTP Mock 夹具覆盖繁简切换（不污染原请求参数）、Navidrome 星标/歌单写与只读降级、低置信歌词拦截、无图/404/断线不丢地址。
  - *待 Muse 真机*：真实 Audio Station / Navidrome 歌单增删回读、不同账号权限切换与三张已知专辑封面实测。

### 第 3 批：全曲库连续切歌、主页面高频控件直出、Seek 状态机与多格式解码测试（移动端已落地）
- **已完成核心优化（2026-12-07，iOS / iPadOS + 共享核心）**：
  1. **全曲库连续上下曲切换 (`AudioQueueSwitchingScope` / `AudioLibraryQueueBuilder`)**：在 `PlayerSettingsView` -> `音频播放` 增加「上下曲切换范围（按整个曲库 / 仅当前专辑列表）」，默认按整个曲库串联：从专辑（含单曲专辑）、歌手、搜索或全部歌曲起播时，保持专辑曲序紧邻，并在前后自动接入全曲库曲目与近队尾分页续载；显式进入歌单/文件夹仍保持列表作用域。同步补齐 `SubsonicClient.librarySongs` 与 `NavidromeCategoryTab.songs`。
  2. **播放页主界面高频控件直出**：在 `DedicatedAudioPlayerView` 标题行右侧直接露出「喜欢 / 取消喜欢」（通过 `AudioPlaybackSongActions.favoritesSyncToServer` 严格区分 Navidrome 服务端同步与 Audio Station 本机收藏）及快捷「加入歌单」按钮（直达可写歌单列表）；主控行对称接入「随机」「上一曲」「播放/暂停」「下一曲」「循环模式」，底栏保留 `[封面 | 歌词]`、快捷 `AirPlay` 路由按钮与「队列」。
  3. **Seek 状态机、纯音频缓冲调优与多格式离线测试矩阵**：新增 `AudioSeekCoordinator`（乐观进度与歌词高亮立即锁定 + 异步时钟落地耗时统计 `diagnostics.media.audio_seek_settled`），精确定位改用 `player.time` 毫秒级寻址并将纯音频 `:network-caching` / `:file-caching` 调至本地 `250 ms` / 内网 `400 ms` / 公网 `800 ms`。新增 7 种合成音频格式（`WAV`、`MP3`、`M4A-AAC`、`ALAC`、`FLAC`、`OGG`、`OPUS`）本地 HTTP Byte-Range 解码与 Seek 回归基准。
- **第 3B / 后续收口项**：
  1. **实测流规格徽标 (`RealStreamFormatEvidence`) 与 tvOS 同源对齐**：待 Apple TV 开发连接恢复（当前 `4016` 阻塞）后补齐三入口真机遥控、实声与 TV 设置端同步。
  2. **真机高码率/冷门格式补充**：使用真实 NAS 上的 `APE`、`WMA`、`DSF/DFF`、`DTS` 与无 `faststart` 原生直链/转码流复核跨端定位延迟。

### 第 4 批（独立评估排期）：CarPlay 音频接入
- **复用基础**：直接复用 `FolderPlaybackSession`、`AudioPlaybackSession`、`PlayerNowPlaying` 与 `MPRemoteCommandCenter` 单会话骨架。
- **前置前提**：需申请并配置 Apple `com.apple.developer.carplay-audio` Entitlement 与对应 Provisioning Profile 后，再新增 `CPTemplateApplicationSceneDelegate`、`CPNowPlayingTemplate` 与音乐列表浏览模板。
