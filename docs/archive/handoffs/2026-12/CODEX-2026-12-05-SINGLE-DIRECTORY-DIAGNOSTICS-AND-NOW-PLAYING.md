# WebDAV 单目录诊断与音频「正在播放」

## WebDAV 单目录诊断

入口只编入 Debug。启动参数加入 `--debug-webdav-directory`，直接进入「只读图片诊断 · Debug」。从本地索引选中现有 WebDAV 库，再输入片名或文件名，从 MP4 条目中选中准确文件。在确认页对照文件路径，按「确认发起只读诊断」才读取。真实缺图锚点为《斗破苍穹剧场版 双帝之战》，当前原索引只有文件名识别，海报和横幅均无引用。第二张卡等明确片名或截图。结束后移除参数，恢复默认启动。

`NastartApp.swift` 与 `NastartTVApp.swift` 解析独立入口。`WebDAVDirectoryDiagnosticView.swift` 只读取现有的本地索引快照，避开普通媒体库启动时的旧连接迁移，也不进入海报墙或详情。确认后从库绑定的已有连接读取原凭据，旧格式独立库使用自己的原凭据。`WebDAVDirectoryDiagnostic.swift` 只读该 MP4 父目录的 Depth 1 清单，校验精确目标存在，使用 `LocalArtwork.swift` 中生产规则分别选择最多一张海报和一张横幅。`WebDAV.swift` 回传该请求的 HTTP 状态。鉴权挑战可以重复访问同一 URL。生产规则的顺序保持文件主名、唯一展示名、单作品目录通用名。报告按角色输出脱敏的父目录标识、清单视频／图片数、命名候选数、命中规则、图片哈希、HTTP 状态、缓存绕过和解码结果，缩略预览仅保存在内存。

该入口独立于详情、扫描和缓存，不打开 NFO、不读取 MP4 内容、不递归子目录、不向真实服务器发写请求，也不写本地索引或图片缓存。显示路径只用于确认，交接只回传哈希和计数。已有 TMDB 开关和凭据均就绪时，可以在同一确认页勾选 TMDB。`TMDBMetadata.swift` 无缓存运行普通搜索及详情，显式查命中项的 `/images`，并把输入的可选编号作为独立对照。Muse 现场可手填 `1599184`，该值从未进入匹配规则。真实授权搜索、同目录文件名和第二张缺图卡仍待现场。

`TransportIntegrationTests.swift` 本机服务器用带中文、空格和百分号的目标验证仅一次成功 Depth 1，随后两个同目录命中 GET。断言 NFO、视频、未命中图、子目录和库外目标零请求，预置索引与生产缓存哨兵字节未变，目录无新文件。海报 PNG 成功，横幅 GET 200 后解码失败。401／403 也只在这一隔离服务器验证。`TMDBMetadataTests.swift` 核普通搜索与对照详情、`/images` 请求顺序及零缓存写入。独立 App 夹具记录打开、确认前无结果、确认后两张预览。

## 音频「正在播放」

| 平台 | 原结构 | 本轮候选 |
|---|---|---|
| Apple TV | 顶部封面、歌词、队列页签，默认歌词预览和格式，底部独立长控制栏 | 封面与曲名、进度、主控合在一个视觉区。歌词、队列、更多为同行小入口。默认焦点为播放，向上到进度，向下返回播放，左右定位 ±15 秒。Menu 从歌词／队列／更多返回各自触发点，再退出播放器 |
| iPhone | 顶部标题和 AirPlay，主页常驻歌词提示和音质、±15 控件 | 封面点按及有 VoiceOver 标签的按钮打开歌词，内容淡入淡出。进度和主控位置固定，队列抽屉打开时定位并高亮当前曲。更多内有输出、格式、倍速、定时和 ±15 |
| iPad | 横屏始终分出歌词栏及占位 | 默认居中单区。主动打开歌词或队列时横屏才分栏，底部控制固定。竖屏仍用手机层级与队列抽屉 |

`TVAudioPlayerView.swift`、`AudioPlayerView.swift` 更新全屏呈现。两端共享 `AudioNowPlayingBackdrop.swift`，用当前封面的放大模糊图、封面色和独立的低帧率光晕生成背景；暂停、后台或系统减少动态效果时停住光晕。封面和歌词切换只淡入淡出内容，背景持续使用同一份封面。没有封面时回落到主题色和音符。`FolderPlaybackPresentation.swift` 与 `NowPlayingListView.swift` 接音频抽屉／分栏，并定位现有队列当前项。播放引擎、Audio Station 首页和专辑详情沿用现有实现。TV 音频输出继续用系统控制中心，移动端沿用 AirPlay 路由控件。公开设计参考来自 [Spotify TV 介绍](https://newsroom.spotify.com/2023-11-09/find-your-favorite-audio-more-easily-with-the-redesigned-spotify-on-tv-experience/)。

## 证据

- macOS `NetworkMediaTests` 共 435 项，429 通过、6 个 SMB 环境跳过。tvOS Debug 编译和 `NastartTVTests` 首轮 101 通过、1 个 Keychain 环境跳过。隔离遥控回归通过上下进度、方向键跳转、歌词面板内 Play/Pause、循环、随机、倍速、定时、队列切歌与两段 Menu。续播及 Debug 打开库但未读目录也分别通过。
- iPhone 17e 模拟器额外通过一首、缺封面、不可定位场景。iPhone 13 模拟器（iOS 26.5）、iPhone 18 Pro 模拟器和 iPad A16 模拟器通过多曲长标题、拖动、歌词点行、抽屉／分栏关闭保留曲目和时间、收起重进、前后台及下一曲。iPad 同一会话从横屏转竖屏，暂停位置保留。首轮歌词点按确实按既有行为继续播放，修正回归先确认歌词恢复，再暂停建立队列不重置时钟的基线。
- `dec05-audio-regression-unit.xcresult` 包含 21 条歌词、5 条音频／相册和 17 条队列测试，43 项全部通过。队列定时结束覆盖停在当前曲且不推进顺序。`dec05-audio-tv-focus-recording.xcresult` 对应 94.79 秒模拟遥控录像，断言右键使进度前进、下键返回播放，并逐段核对两次 Menu 的落点。
- 最终独立 WebDAV 入口在 iPhone 模拟器确认前无结果，确认后海报和横幅均有预览。tvOS 模拟器通过遥控选库和回退，真机仍待 Muse 定点执行。两个 iOS 保存凭据的隔离回归通过。
- 本机证据位于 `/tmp/nastart-webdav-followup.1olLoO/`。`audio-player-comparison/` 有 Apple TV 前后对比、遥控录像、iPhone 13、iPhone 18 Pro 及 iPad 横竖屏。电视前图从历史 `tv-final.xcresult` 导出，两张电视对比使用同一无封面夹具。移动设备与 iPad 使用有封面合成曲。`diag-confirmation-after/webdav-debug-preview.png` 是隔离诊断预览。真实 iPhone 13 iOS 16.3.1、iPhone 18、iPad 与 Apple TV 的同歌对比、实体遥控、实际输出切换和播放流畅度仍由 Muse 验收。本轮无真机覆装。
