# 栈列遥控、同数据主题预览与播放器附属面板

2026-12-14 · 工作区 `/Users/lagransun/workspace/Nastart`，基线 `9f6f095c` 加当前完整未提交源码。Codex 使用本机编译、合成媒体和模拟器。真机签装与验收由 Muse 接续。Plus 门控、商品、CloudKit 与多 NAS 产品决策沿用既有交接。

## Apple TV

- Emby 和 Plex 的接入、内容分组、详情操作与返回使用共享分组及来源焦点。Emby 的授权方式、收藏和已看状态暴露持续选中语义，Plex 的搜索和续播分别使用稳定的焦点标识。两者从详情返回目录或续播时保留原项。
- Jellyfin 影片详情演员组与播放器选项使用栈列分组。进入音轨、字幕、列表或更多设置后，Back 首次收起面板并回原按钮，再次 Back 按既有路径离开播放。播放动作、引擎和时间轴沿用现有代码。
- 连接管理、登录面板、帮助与播放器设置接入分组。共享网络库的连接详情明确将「编辑连接」设为电视默认焦点。DSM 和 Jellyfin 原生登录取消与断开确认分别沿用既有表单与确认。影音优先启动台、设备首下至文件与七格分工沿用本轮前实现。
- 软件遥控新增双主题路径使用合成 Emby、Plex 续播卡与影片详情。真实来源、实体 Siri Remote、HDMI 与原生无障碍待现场。

## iPhone 和 iPad

- 「清流／栈列／流光」详情演示同一组示例常用、存储、提醒和两季剧集。可选第二季，返回原剧集再进入时保留选季。宽度允许时栈列并排显示范围与内容，窄窗或辅助字号逐级呈现。流光保留材质区分。申请权益或应用主题仍由原入口处理。
- 音频附属选项沿用已有播放器的歌词显示状态，定时选择显示勾选及无障碍选中态，大字号下以可滚动的大尺寸表单呈现。在选项页或快速歌单页关闭时，恢复各自入口的无障碍焦点。
- Greenfield 的 KSPlayer 与 AVPlayer 复用同一套视频附属面板。字幕调整滚动、编辑行在大字号下纵排，画质与章节标记选中，关闭按钮保留在滚动区域上方。章节跳转、片头片尾草稿和字幕参数沿用原有写入与提交路径。合成视频 UI 使用本机时钟和本地示例，无真实视频流或诊断采样结案。
- Xcode 27.2 已识别 iPhone Duo 设备类型，现场安装的 iOS 运行时为 26.5／27.0，设备类型最低要求为 27.1。窄屏和大字号使用 iPhone 13 与 iPad A16 回归，Duo 折叠和内外屏切换没有对应运行时。

## 模块拆分

- `DevicesView` 将设备概览、服务资源、容器和套件页面移入 `DeviceStatusViews.swift`，文件浏览及代理传输代码留在原文件。
- `LaunchpadView` 将 Jellyfin 图片加载和海报呈现移入 `JellyfinPosterImage.swift`。图片任务只把本次有效请求的结果交给回调，取消的任务不会读取新请求留下的图片。
- `AudioStationLibraryView` 将已播放封面证明、缓存和回退门槛移入 `AudioStationPlayedArtwork.swift`，保持缓存数据格式。音频选项表单移入 `AudioPlayerOptionsPanel.swift`。
- `GreenfieldVideoPlayerView` 将 AVKit PiP 委托和退出解析移入 `GreenfieldPiPDelegate.swift`。新增硬件无关的控制器身份及计划所有权单测。原 AVKit 委托测试遇到构造器返回 `nil` 明确跳过，继续保留设备支持时的完整委托行为断言。
- `TVNASViews` 中现有事项模型、列表和详情移入 `TVTaskViews.swift`。两个工程文件均登记对应编译源。

## 核验记录

- `NastartTests` 全量执行 962 项，959 通过、3 跳过、0 失败。跳过项为需显式配置端点的 `testDeviceEnvironmentPublicEndpoints`，以及需 AVKit 控制器的 `testPiPRetiredControllerCannotStopCurrentPendingRestore` 与 `testPiPRestoreAndCloseHaveDifferentSessionLifetimes`。新的控制器所有权及既有退出状态测试通过。
- iPhone 13 与 iPad A16 各 8 项定向 `OfflineMediaUITests` 经首轮与独立复跑合并通过。覆盖三主题同数据选季返回、大字号音视频附属面板、免费用户门控、两端设置或启动台路径，以及 iPad 横屏大字号收栏和竖屏窄窗。iPad 窄窗首轮等待剧季超时，独立复跑通过。iPhone 大字号剧集路径曾耗时约 205 秒，主线程采样保留在本机。
- `NetworkMediaTests` 在 macOS 470 项全过，6 项 SMB 集成使用本地缓存中的 Python 夹具依赖和 loopback。常规 iOS 构建和测试均通过 `ios/Nastart/Nastart.xcworkspace` 的 `Nastart` 方案运行。
- `NastartTVTests` 最新全量 142 项全过。 `TVLaunchTests` 共 81 个离线路径经分批与定向复跑覆盖全部通过。早期 ISO 音轨夹具启动断言、共享网络库连接详情默认焦点、设备顶栏定位及旧主题夹具失败均保留日志。最新回归验证「编辑连接」默认回焦、清流／栈列遥控和设备首下。
- 以下 16 项历史探针依赖有实际授权或服务清单的普通启动路径，本轮从离线范围排除。清流布局测试已直接指定 `cleanGrid`，免费栈列测试直接指定 `commandCenter`。

<details>
<summary>16 项依赖真实服务的探针</summary>

- `testJellyfinEntryProbe`
- `testConnectionsCompressionProbe`
- `testDockerBackButtonProbe`
- `testSubpageWidthProbe`
- `testFixVerificationDockerAndWidth`
- `testFixVerificationDockerAndWidth2`
- `testFixVerificationWidthOnly`
- `testFixVerificationWidthCleanGrid`
- `testFixVerificationWidthCommandCenter`
- `testFixVerificationWidthGlassDeck`
- `testSheetWidthManageDisplay`
- `testMgmtManageDisplayAcceptance`
- `testMgmtConnectionsAcceptance`
- `testMgmtDebugManageDisplayTree`
- `testPiece03TVServicesAcceptance`
- `testPiece03MineFocusDiag`

</details>

通用构建使用 Xcode 27.2（27B52），均显式指定 `ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`。

| 目标 | Debug | Release |
| --- | --- | --- |
| `generic/platform=iOS` | 通过，`ios-latest-Debug.log` | 默认全模块优化构建通过，`ios-final-Release.log`。末次共享源码核验使用 `SWIFT_COMPILATION_MODE=singlefile` 保持 Release 优化重新构建通过，`ios-latest-Release-per-file.log` |
| `generic/platform=tvOS` | 通过，`tv-receipt-Debug.log` | 通过，`tv-receipt-Release.log` |

原始构建日志、测试结果、失败附件和本地 SMB 夹具留在 Mac 私有目录 `~/Library/Logs/nastart-codex-20261214.WnwdRU`，其中 `source-sha256.txt` 登记本批 26 个源码、工程与测试文件。此批未提供真机签名包。

## 给 Muse

工作区 `/Users/lagransun/workspace/Nastart`，直接取本交接列出的当前完整源码。请逐台现场核对设备型号、系统、标识与已安装包。在签名有效后保留数据覆盖，记录配置、构建和安装时间、二进制 SHA-256 与无参数启动；按本项目真机独占边界执行。

- Apple TV 用实体 Siri Remote，在清流深色和免费栈列分别进入 Emby／Plex 续播或目录的影片详情，两级 Back 回原卡与原服务入口。抽查 Jellyfin 演员组、播放器字幕／更多设置取消回原键、连接管理取消返回原连接项。复核「设备」首 Down 落「文件」和原七格。
- iPhone 13 与 iPad A16 分别核主题预览的同组示例、选季后返回及 iPad 横竖屏宽窄变化。免费用户进入「流光」继续走预览与 Plus 引导。用获准的片源抽查真实大字号下音频选项/歌词/定时，视频字幕/清晰度/章节/片头片尾编辑的最下行可达、关闭后原入口与状态保留。
- 失败回传包哈希、设备系统、主题、方向和字号、操作或按键序列、失焦或裁剪前后截图或录屏及对应时间。涉及保存或连接时附原状态保留证明。Duo 等兼容运行时，Sandbox 购买与 CloudKit、实体 HDMI 输出及 AirPlay 实声各走现有窗口。
