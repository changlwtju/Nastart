# AirPlay 音频到 MacBook 有杂音：源码排查与复验方案

用户报告 iPhone 经 Nastart 隔空播放音乐到 MacBook，接收端有明显杂音。未采实声、未复现，尚不知道是切路由瞬间还是稳态、哪种源或格式。本轮只读产品源码，不安装、不切路由、不改网络或播放设置。已有 MacBook Air 路由勾选／时钟／暂停回切证据，不覆盖声学质量。

## 已确认代码问题与证据缺口

- `AudioPlayerView.swift:1529,1609–1615,2372–2405`：iOS 音频实际由 MobileVLCKit 3.7.3 输出；`AVRoutePickerView` 只是系统选路入口。首播及 1.5 秒未进入播放的重试都调用 `setCategory(.playback, mode: .default, options: [.allowAirPlay])` 与 `setActive(true)`，两次调用分别用 `try?` 丢弃错误。Apple 的 [allowAirPlay 契约](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/allowairplay) 只允许在 `.playAndRecord` 下显式指定该选项；`.playback` 本身支持 AirPlay。因此参数组合与公开契约不符，且无法观察是否被系统拒绝、是否保留了先前会话配置。不能从静态代码断言系统在用户设备实际返回了错误，或该项已经解释杂音。
- `AudioPlayerView.swift:2200–2237,2299–2325`：路由日志记录 generation、输出端口类型、播放意图与时钟，不记录实际输出 sampleRate、ioBufferDuration、输出延迟、声道或 VLC 输出断续。现有 codec/采样率来自 tracksInformation（媒体音轨信息），不是 AirPlay 输出格式，也不是实际 PCM 样本。Apple [路由变更说明](https://developer.apple.com/library/archive/documentation/Audio/Conceptual/AudioSessionProgrammingGuide/HandlingAudioHardwareRouteChanges/HandlingAudioHardwareRouteChanges.html) 明确提示这些硬件值可随输出变化。暂不能区分源数据、VLC 音频输出、系统选路、传输或 Mac 接收端。
- `VideoAirPlay.swift:12–47,80–145`：视频是独立的 AVPlayer 外部播放会话，要求受支持的原片（Jellyfin 或 DSM 文件，MP4/M4V/MOV、可信代理、已知大小、合法完整字节范围且 AVFoundation 可播），准备成功后才开启外播。不能由音频杂音推断视频、镜像或所有投屏路径同时有问题，也不能把不支持提示当成外播失败。

## 给 Codex 的最小下一步

1. 音频先去掉 `.playback` 上无效的 `.allowAirPlay`，不要为了保留该选项改用录音类别。分开记录 category/activation 成败（只记错误域与码），按同一 generation 记录首播、重试、路由切换前后及稳定后实际 category/mode/policy、端口类型、采样率、I/O 周期、输出延迟、声道和可观察的输出重建/欠载；不把音轨元数据当作输出指标。保持暂停、队列、中断及断连安全。不要先改 VLC、任意强制 48 kHz 或加大 NAS 缓冲。Apple 的 [长时音频建议](https://developer.apple.com/documentation/avfaudio/playing-custom-audio-with-your-own-player) 可作为单独对照；该文还依赖系统缓冲渲染链，不能把 `.longFormAudio` 当作保证 VLC 已具备增强缓冲。
2. 做最小 A/B 候选：同一 iPhone、MacBook、网络、音量与 1×，同一个本地合成 AAC 文件先本机外放，接着走 VLC 与系统 AVPlayer 到同一接收端；区分刚切换的瞬间和切换后稳定 30 秒。再用同一授权曲目的网络原始流作对照；以 Mac 可授权接收端音频或现场实声为准，不用勾选、时钟、解码采样率替代。若本地只有 VLC 路径出现，优先查 VLC 输出/路由重建；若两路都出现，再隔离 Mac／网络；若只有网络源出现，则查供给或转码。避免同时改多项把变量混在一起。
3. 视频另跑 PX-17 的合格 H.264/AAC MP4、同接收器、实际画面和声音、暂停与切回；不扩大格式支持或放宽证书、完整性校验。不改正式 NAS、账号、配对或设备设置。
