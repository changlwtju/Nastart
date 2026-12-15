# Gemini 2026-12-07：Apple TV 后台播放、三区静态舞台与专辑草图、DSM/点播慢分层诊断交接

接续 [MUSE-2026-12-07-TV-AUDIO-FOLLOWUP-AND-DSM-TRIAGE.md](MUSE-2026-12-07-TV-AUDIO-FOLLOWUP-AND-DSM-TRIAGE.md)，保留完整未提交工作树，未自动覆装真机，未修改真实 NAS 文件、歌单、凭据、端点与证书策略。三项工作独立交付如下：

## 1. Apple TV 后台播放（仅对音乐实例放行，不全局改视频）

### 根因与改动
- **缺口 1**：[Info.plist](../../../../tvos/NastartTV/Info.plist) 原未声明 `UIBackgroundModes: audio`，按系统 Home 退后台会被系统挂起音频会话。已补入 `<key>UIBackgroundModes</key><array><string>audio</string></array>`，并保留既有 `.playback` 音频会话策略。
- **缺口 2**：[KSOptions.swift](../../../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/AVPlayer/KSOptions.swift) 与 [KSPlayerLayer.swift](../../../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/AVPlayer/KSPlayerLayer.swift) 原在 `didEnterBackground` 时仅看全局静态 `KSOptions.canBackgroundPlay`（默认为 `false`）统一暂停。现新增实例级 `open var allowsBackgroundPlayback = false` 与纯函数 `KSPlayerLayer.shouldPauseOnBackground(globalCanBackgroundPlay:instanceAllowsBackgroundPlayback:)`；`enterBackground()` / `enterForeground()` 仅在音频播放层按实例配置放行，视频播放器保持全局默认不变。
- **中断与防偷播**：[TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) 仅在 `TVAudioPlaybackSession` 的 `KSOptions` 启用 `allowsBackgroundPlayback = true`，接入 `AVAudioSession.interruptionNotification` 并由 `shouldResumeAfterInterruption(wasPlayingBeforeInterruption:isStopped:pausedBySleepTimer:shouldResumeOption:)` 严格守卫；原本已暂停、主动停止、睡眠定时停播或未获 `.shouldResume` 的系统中断均不偷播。`KSPlayerLayer` 同步增加 `interruptedWhilePlaying` 守卫。

### 本轮验证（真机仍待 Muse）
- `NastartTVTests` 新增 `testTVBackgroundPlaybackPermitsPerInstanceAudioAndGuardsInterruptions` 通过；既有 `TVAudioPlaybackHost` 最小化 / Home / Back 与主动停止生命周期回归通过。
- `NastartTV` 通用 `Release (generic/platform=tvOS)` 编译通过，且实查构建产物 `NastartTV.app/Info.plist`（`plutil -p`）明确包含 `"UIBackgroundModes" => [0 => "audio"]`。
- **仍交 Muse 真机验收**：Apple TV 实体遥控 Home 键切回桌面与 App 内 Back 最小化退底后持续发声与连续 >=30 秒扬声器实录、系统中断后按规则恢复/不偷播。

## 2. UI 调整与 Apple TV 专辑详情草图

### 改动说明
- **iPhone / 紧凑 iPad（[AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)、[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)）**：
  - 将 `playback.queue.open` 移至顶栏（紧邻 `airplay_quick` 与 `⋯`，`>=360pt` 非辅助字号显示「队列」胶囊，窄屏与辅助大字号自动折叠为 `44x44` 图标），移除原先的底栏第二排扩展入口，底栏仅保留主控（上一曲/播放暂停/下一曲）与播控模式（随机/循环）。
  - 保留已通过的 `《夜曲》` 顶部居中「封面｜歌词」、内容区双向横滑手势、iPad 横屏歌词/队列侧栏及旋转状态保持。
- **Apple TV 默认左图右词静态舞台与对齐控制坞（[TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)、[TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift)）**：
  - 默认切回平静静态渐变背景（暂退满屏粒子与放大铺底），采用左完整不裁切封面与曲目信息、右直出可遥控焦点选中并跳时的滚动歌词（无歌词保持清晰空态提示）。
  - 独立全宽进度条独占一行；下方三区控制按钮（左：`更多` + 条件直达心形；中：`上一曲`/`播放暂停`/`下一曲`；右：`歌词`/`队列`）将聚焦胶囊提示标签（`TVDockFocusLabelPill`）移到 `Button` 布局与无障碍盒之外，确保三区所有按钮中心严格同高（实测 `frame.midY` 对齐），普通态简洁图标，聚焦态高对比白底/外框加短胶囊标签。
  - **来源感知直达心形与边界提示**：引入 `TVAudioSongActions` 与 `TVAudioTrackActionOverlay` 通用授权动作载荷；Audio Station 明确标注本机收藏（不写入服务端）、Navidrome 在校验 `session != nil` 与 `authGeneration` 一致后执行真实 `star`/`unstar` 并区分标示服务端同步、普通目录文件（如 `TVNASViews`）保持 `songActions = nil` **绝不显示假心形按钮**。
- **Apple TV 专辑详情草图（[TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) `TVAlbumDetailSketchView`、`TVClientTests.testRenderTVAlbumDetailSketch`）**：
  - 产出 `1920x1080` 草图 `yequ_tv_album_detail_sketch.png`（左：专辑封面 + 专辑信息 + 「全部播放」；右：垂直曲目列表含曲序、曲名、歌手、右对齐时长、当前在播/焦点标记，保留专辑原曲序、整张入队与 `Back` 返回焦点说明）。

### 本轮截图与测试
- `NastartTVTests` `testTVSourceScopedFavoriteAuthorizationAndNilOnUnsupported`、`testRenderTVAlbumDetailSketch` 通过；`NastartTVUITests` 中 11 项离线 UI/焦距/对齐/文案用例全过（含三区 `midY` 对齐与不支持来源无假心形校验）。
- iPhone 13 模拟器 `OfflineMediaUITests` 定向 9 项全过（覆盖标准字号与辅助大字号下顶栏队列、底栏纯净主控+模式、零重叠与封面大小）；iPad A16 模拟器 4 项（含旋转与侧栏）全过。
- **仍交 Muse 补验**：iPhone 13/18 VoiceOver 实际读屏、iPad 新版真机触控与旋转、Apple TV 实体 Siri Remote 焦距/清晰度与左右切曲。

## 3. DSM 慢与点播/切歌延迟分层诊断（不预先改播放缓冲）

### 改动说明
- **DSM 分阶段与独立重试（[TVDSMClient.swift](../../../../tvos/NastartTV/Sources/TVDSMClient.swift)、[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)）**：
  - 新增 `TVDSMDiagnosticStage`、`TVDSMPhaseOutcome`、`TVDSMPhaseDiagnostic`、`TVDSMDiagnosticsLogger`，分别计量与区分 `session_restore`、`system_info`、`utilization`、`storage_catalog`、`storage_info`、`directory_shares`、`service_discovery`。
  - `TVNASOverview` 在 `loadCoreSystemSnapshot()`（`10s`）返回核心系统信息后立即解除阻塞转圈并渲染；可选指标 `loadUtilizationWithDiagnostic()` 与 `loadStorageWithDiagnostics()`（各自独立 `6s` 短超时）并发异步拉取，失败不阻断目录浏览，并提供独立非阻塞重试入口（「重试资源/存储」「重试服务发现」）及「加载耗时」核对带；明确注记 CoreDevice `4016` 属调试链路问题，非产品 DSM 故障。
- **点播/切歌各阶段首音诊断（未改缓冲策略）**：
  - [KSOptions.swift](../../../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/AVPlayer/KSOptions.swift) 新增发布安全 `audioFirstPCMRendered`，[MEPlayerItem.swift](../../../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/MEPlayer/MEPlayerItem.swift) 在首个非空 `AudioFrame`（`frame.numberOfSamples > 0`）渲染时一次性触发（`didReportFirstAudioPCM`）。
  - tvOS [TVAudioPlaybackSession](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)、[TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)、[TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift) 与 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 记录按单调 `playbackGeneration` 隔离的 `TVAudioStartupTrace`（`tap -> queueBuiltMs -> teardownOldLayerMs -> streamOpenMs -> demuxReadyMs -> firstPCMMs -> firstClockMs`，另将 `tagsMs`、`lyricsMs`、`artworkMs` 独立计时，并显式标示 `speakerAudio=manualRecordingRequired`）。
  - iOS [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) `AudioPlaybackSession` 保持既有 `150/250/500 ms` 音频缓冲不变，新增按 `playbackGeneration` 区分的 `diagnostics.media.player_started`、`diagnostics.media.player_ready`、`diagnostics.media.audio_first_clock` 日志。

### 本轮编译与全量测试结果（全部于最终代码定稿后实跑）
- `NastartTVTests`：120 tests executed, **0 failures**（含 DSM 分阶段超时独立重试、后台放行与中断守卫、三端心形鉴权与 `nil` 隐藏、`TVAudioStartupTrace` 切歌代次与首 PCM 追踪、`TVAlbumDetailSketchView` 渲染）。
- `NastartTVUITests`（Apple TV 模拟器 `79C34677-305D-44BD-9D8F-61D404FA3C13`）：11/11 定向通过，0 失败。
- `NastartTV` 通用 `Release (generic/platform=tvOS)`：编译通过，且实查包内 `Info.plist` 确认包含 `UIBackgroundModes: ("audio")`。
- `NastartTests`（iPhone 13 模拟器 `FB419079-E9C7-40A0-97D9-7F884CED5777`）：921 tests executed, **2 skipped（设备专用历史跳过：`testDeviceEnvironmentPublicEndpoints` 与 `testPiPRestoreAndCloseHaveDifferentSessionLifetimes`）, 0 failures**。
- `OfflineMediaUITests`：iPhone 13 定向 9/9 通过（0 失败）；iPad A16 模拟器（`E34E8DD8-0C53-4D24-BB2A-E896E7366544`）4/4 通过（0 失败）。
- `Nastart` 通用 `Release (generic/platform=iOS)`：编译通过。
