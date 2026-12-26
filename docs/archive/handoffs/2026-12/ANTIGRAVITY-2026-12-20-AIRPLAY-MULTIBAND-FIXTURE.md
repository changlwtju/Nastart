# AirPlay 音频 A/B 对照内置多频段 FLAC 素材

2026-12-20（避开 ChatGPT/dot 真机视频播放调试窗口，仅改 Debug 音频对照诊断与测试，未触碰真机、视频播放策略或默认音频路由）。

## 背景

[12 月 20 日前置核对](CODEX-2026-12-20-MEDIA-MATRIX-AND-AIRPLAY-PREFLIGHT.md) 证实原有内置 `synthetic.m4a`（44.1 kHz / 120 秒 AAC）主要由 196–494 Hz 成分组成，4 kHz 二阶高通后 RMS 仅 −110.70 dBFS，适于验证起声与连续性，但不足以在应用内直接排查用户报告的 **iPhone 18 Pro Max → MacBook AirPlay 发闷** 问题。

## 改动

- [AudioAirPlayDiagnostics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioAirPlayDiagnostics.swift)
  - 新增 `AudioAirPlayFixture.Kind`：保留 `.lowBandAAC`（44.1 kHz / 120 秒 / 196/392 Hz 左 · 247/494 Hz 右）为默认项，保持既有接口与 UI 标识兼容。
  - 新增 `.multibandFLAC`（48 kHz / 双声道 / 16-bit FLAC / 36 秒）：0–12 秒 500/750 Hz、12–24 秒 2/2.3 kHz、24–36 秒 6/6.5 kHz（段界 50 ms 淡入淡出，峰值 0.18 避免削波）。
  - `AudioAirPlayComparisonScene` 新增「试听素材」分段切换（播放中禁用），按类别缓存并展示频段说明与 SHA-256，退出时统一清理全部临时目录。
- [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift)
  - 在 `AudioPlaylistRecentsCarPlayTests` 新增 `testAudioAirPlayMultibandFLACFixtureHasHighFrequencyBandAndCleansUp`，校验 48 kHz / 2 ch / 36 秒、64 位 SHA-256、末段 6/6.5 kHz 相对首段的高频差分能量比（> 8×）及目录清理。
- [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)
  - 扩展 `testAirPlayAudioComparisonUsesOneFixtureAndRunsEnginesSeparately`，覆盖切换「FLAC 多频段」后分别以 VLC 与 AVPlayer 起播、时钟推进和停止后摘要不变。

## 验证（仅模拟器）

目标：`Nastart Followup 1218 iPhone 13` 模拟器（iOS 26.5，`F5062185-CDA3-421B-96A3-AD1A88033FB0`），`Nastart.xcworkspace` / `Nastart` Debug，`CODE_SIGNING_ALLOWED=NO`。

- `OfflineMediaUITests/testAirPlayAudioComparisonUsesOneFixtureAndRunsEnginesSeparately`：**Passed**（`.xcresult`: `Test-Nastart-2026.12.20_12-10-19-+0800.xcresult`）
- `AudioPlaylistRecentsCarPlayTests/testAudioAirPlayComparisonFixtureCreates120sStereoAACAndCleansUp`：**Passed**
- `AudioPlaylistRecentsCarPlayTests/testAudioAirPlayMultibandFLACFixtureHasHighFrequencyBandAndCleansUp`：**Passed**（`.xcresult`: `Test-Nastart-2026.12.20_12-14-12-+0800.xcresult`；首轮 `test-without-building` 遇模拟器短暂 `Busy`，终止模拟器旧进程后重试通过）

## 真机部署与现场核对（2026-12-20 12:30–12:32）

按用户指示由本代理直接执行签装与现场核对，不再转交 Muse：

- **新签名构建**：`Nastart.xcworkspace` / `Nastart` Debug（`generic/platform=iOS`，`DEVELOPMENT_TEAM=5436TB5498`），`codesign --verify --deep --strict` 通过；描述文件 `fb879e09-6249-4a51-b1e7-81b43aa828f` 覆盖三台 iOS 设备，有效期至 `2026-12-26 01:58:09 UTC`；主程序 SHA-256 `453b1fcc71ffe4b9eeb74864cb5e7e03e88190eafab41dcca25c092412338844`（替代此前 `5b801398…`）。
- **iPad (A16)（`00008120-000865400C920032` / iPadOS 27.2.1，USB）**：**已保数据覆装并正常启动**。无活跃 WDA，原仅空驻进程 `8538`。安装前已备份偏好至私有目录；覆装回执 `databaseSequenceNumber: 2072`、新路径 `…/682A74B3-5CBC-4A7F-9176-9E645116F5F3/Nastart.app/`；无参数启动成功；偏好前后对照 **`41` 键，`changed keys: []`**（零改动）。
- **iPhone 13（`00008110-001E543122E0401E` / iOS 16.3.1，USB）**：**未覆装（保护活跃调试会话）**。12:30 只读复核 WDA `8168`（会话 `4D0F8CD7-1F05-4D60-B28E-690909FFC34B`）发现前台已从 `SpringBoard` 切至 `Nastart` 并打开 **Jellyfin 首页**（`iphone13-before-check.png`，PID `60286`），正处于 ChatGPT/dot 真机视频调试窗口中。已仅做偏好备份（`48` 键），未发送安装、点击或结束进程指令。
- **iPhone 18 Pro Max（`00008160-001468D401A0000A` / iOS 27.3）**：`devicectl` 与 `xctrace` 均报告 **`unavailable`/离线**，未操作。
- **Apple TV 4K（`00008110-000235903E99801E` / tvOS 27.2，Wi‑Fi）**：在线；本批未改 tvOS 源码，未覆装。

## 第二批加固：WAV 无损回退与发送端实时输出参数（2026-12-20 12:35–12:40）

- **FLAC → PCM WAV 自动回退**：[AudioAirPlayDiagnostics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioAirPlayDiagnostics.swift) 的 `writeMultibandLossless` 在 `kAudioFormatFLAC` 写入失败时自动回退为同规格 `48 kHz / 16-bit` 双声道 PCM WAV（`synthetic-multiband.wav`），并通过 `actualFormat` 在界面如实展示实际格式（`FLAC` 或 `WAV`）。
- **发送端实时输出参数回显**：播放对照页新增 `audio.airplay.comparison.output`，在起播、时钟推进与路由切换时实时显示 `outputPorts`、采样率（Hz）、声道数及 I/O 缓冲（ms）。
- **回归验证**：
  - `NonPlaybackPolicyTests`（iPhone 13 模拟器 `F5062185…`）：**206 通过 / 1 既有跳过 / 0 失败**（确认连续画布与对比度守门无回归）。
  - 定向单测 2 项 + UI 1 项（重启模拟器消除短暂 `Busy` 后，`Test-Nastart-2026.12.20_12-38-38-+0800.xcresult`）：**3/3 通过 / 0 失败**（含 `FLAC/WAV` 格式校验、高频差分能量比及实时输出参数包含 `Hz`）。
  - **`generic/platform=iOS` Release（无签名）**：构建通过（退出码 `0`，零错误；无 Debug 符号泄漏）。
- **新签名构建与覆装**：
  - 增量重签 `Nastart.xcworkspace` / `Nastart` Debug（`generic/platform=iOS`，`DEVELOPMENT_TEAM=5436TB5498`），`codesign --verify --deep --strict` 通过，主程序 SHA-256 `43f51de28e03dad8592423f71530eb22aae3da881979e1b4623d54f4435b37b9`（替代 `453b1fcc…`）。
  - **iPad (A16)**（`00008120-000865400C920032`）：已保数据覆装 `43f51de2…`（`databaseSequenceNumber: 2080`，路径 `…/606FCC26-247E-4D18-A1D4-445D5C3D3436/Nastart.app/`），无参数正常启动成功，**`41` 键偏好零改动**（`changed keys: []`）。
  - **iPhone 13**：12:39 复核仍运行 `com.changliwen.nastart`（PID `60286`），继续避让 ChatGPT/dot 调试会话，未覆装。
  - **iPhone 18 Pro Max**：仍 `unavailable`/离线。

## 第三批：tvOS 音频会话输出指标补齐与 Apple TV 4K 真机签装（2026-12-20 12:50–12:55）

按用户指示继续避让 `iPhone 13`，推进代码优化与 `iPad (A16)` / `Apple TV 4K` 双端真机验证：

- **代码优化（对齐 iOS 输出诊断）**：
  - [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)：新增 `TVAudioPlaybackSession.audioSessionOutputMetrics(...)` 与 `currentAudioSessionMetricsSuffix()`，在 `configureAudioSession()`、前后台生命周期通知与 `handleAudioRouteChange` 日志中补齐 `sampleRateHz`、`outChannels`、`ioBufferMs` 与 `latencyMs`。
  - [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：新增 `testTVAudioSessionOutputMetricsFormatting`。
- **离线测试**：Apple TV 模拟器（`03648080…`，`arm64`）全量 `NastartTVTests`：**145/145 通过，0 失败，0 跳过**（`Test-NastartTV-2026.12.20_12-51-30-+0800.xcresult`）。
- **签名构建与双端真机核对**：
  - `NastartTV.xcodeproj` / `NastartTV` Debug（`generic/platform=tvOS`，`DEVELOPMENT_TEAM=5436TB5498`），`codesign --verify --deep --strict` 通过，主程序 SHA-256 `b0fa06aabdfa7bb1b4005c13abfb95947c2807ad5dcf5bf874ffe250057b59f3`（替代此前 `4571f80e…`）。
  - **Apple TV 4K**（`00008110-000235903E99801E` / tvOS 27.2，Wi‑Fi）：已备份偏好并保数据覆装 `b0fa06aa…`（`databaseSequenceNumber: 3040`，路径 `…/9CEBD361-5F0D-45F7-A830-96BA6074031E/NastartTV.app/NastartTV`），无参数正常启动成功（PID **`3544`**），**`22` 键偏好逐字节一致**（`byte_equal: True`）。
  - **iPad (A16)**（`00008120-000865400C920032` / iPadOS 27.2.1，USB）：复核仍稳定运行 `43f51de2…`（PID **`8552`**，`41` 键零改动）。
  - **iPhone 13**：继续避让 ChatGPT/dot 真机调试，未发送任何操作。
  - **iPhone 18 Pro Max**：仍离线。

## 未完成与下一步

- **iPhone 13 覆装与 iOS 16.3.1 FLAC 写入核验**：待 ChatGPT/dot 释放 `iPhone 13` 窗口后，直接用已验签包 `453b1fcc…` 保数据覆装并进入「诊断日志 → AirPlay 音频对照」核查 `FLAC 多频段` 生成兼容性。
- **iPhone 18 Pro Max 覆装与 AirPlay 实听对照**：待手机回到 MacBook 所在网络且在线后，保数据覆装 `453b1fcc…` 并用「FLAC 多频段」对照 VLC / AVPlayer 本机与 AirPlay 到 MacBook 的实际听感（重点 12–24 秒 2/2.3 kHz 与 24–36 秒 6/6.5 kHz）。
