# Apple TV ISO 播放中切音轨接续

## 真机回执

2026-12-04，Apple TV 4K 第三代，tvOS 27.2（24K122），arm64 Debug，`main@9f6f095c` 加完整工作树。签名 ZIP SHA-256 `1e2d3c5cab84596bd3f0bac5e1867797fd018d267a2642d2b067c4584a33b475`，主程序 SHA-256 `b0a635297b4df6863b9f78011c638ca1d72c0cb381c819da739814bbd80cb141`。保数据覆装，已恢复默认启动。

- 两条夹具均通过 `2.000 s` 暂停切轨、`3.750 s` 无旧位图、`+15` 和目标首帧预览，有实际硬解帧与软件帧证据。真片 ISO 直放路线、时长、`+15` 和返回通过。WebDAV 沿用既有通过记录。
- 天文台锚点 `target=132.409588889 s`、`submittedVideoPTS=732.215411111 s`。关闭→zho 和 eng→zho 同帧复用后均见字幕，首次实屏采样上界分别 674／678 ms。新英轨 `g11/8E5065D7` 首视频包为 `127.377 s`，采样虚拟字节 `386251776–412426368`，首位图 `132.819 s` 晚于锚点。本窗口未观察到清除集。
- 播放中切 AC3 的 `g13/A2C931B7`，选择至 demux 6.256 s、flush 约 1.09 ms、菜单约 6.46 s，退出前未采到目标轨 PCM。切英文的 `g10/EDD4FC25`，demux 638.6 ms、flush 1.11 ms、菜单约 788 ms、首个新轨 PCM 6199.5 ms。后段录屏画面推进，控制栏自动隐藏后无下一秒读数。暂停切英文 `g12/ACEAB3E8` 恢复后 37.3 ms 出队新轨 PCM。实际语言、HDMI／扬声器输出及端到端声音延迟待验。

## 离线对照

tvOS 27.2 模拟器用真实本地 ISO 虚拟范围代理连接回环片源，播放合成 M2TS。全关键帧视频和单线程软件解码用于降低视频解码重排对缓冲对照的干扰。两条 AC3 轨分别是 440 Hz、880 Hz。M2TS SHA-256 `317d3e842bc5ae6fe486474c3a4262a62cd023eabbe112dadde5688a99ee4af6`。夹具运行时按包插入 TS 空包，确保读取离开 FFmpeg 的小范围缓存。

- Range 窗口只在首个 demux Range 注入 650 ms。基线及候选 demux 都约 785 ms，PCM 都约 853 ms。首个 Range 返回后才完成 demux，后段供给与队列恢复约 68 ms。
- 新轨供给窗口保持 Range 正常。首个新轨向解码队列交付前延迟 450 ms，后续数据再暂停 900 ms。基线已具备最少 6 帧与约 0.333 秒数据，仍等到常规 1 秒缓冲条件；两队列已解出的数据因短缺后续供给而未被立即使用。候选在两个队列各有至少两帧且达到 250 ms 的已解码数据后恢复一次，随后按常规策略重新缓冲。只用于 tvOS 的 ISO 播放中切音轨；正常播放起播、普通 seek、暂停切轨沿用原策略。这组人为供给断点可触发短暂再缓冲，时钟和画面在供给恢复后继续推进。

下表以选中动作前的 `audioSelected` 为 0，单位 ms。`firstAudioPacket` 为交付给解码队列前的时刻，`firstFrameReady` 为通过定位过滤后的解码帧，`playbackClock` 同时读引擎时钟与最近一次获输出 API 接受的视频原始 PTS。

| 阶段 | Range 基线 g1/0865791D | Range 候选 g1/BA11ECE2 | 供给基线 g1/484AF86C | 供给候选 g1/1049F295 |
| --- | ---: | ---: | ---: | ---: |
| 首个 Range 发起 → 返回 | 4.5 → 666.8 | 4.5 → 675.6 | 4.2 → 9.9 | 4.7 → 9.3 |
| demux 完成 | 784.1 | 785.7 | 80.3 | 83.2 |
| 菜单选中随 seek 确认 | 784.6 | 786.0 | 83.2 | 85.9 |
| 首音频包交付 | 784.2 | 790.5 | 532.4 | 535.3 |
| 首音频／视频帧就绪 | 784.5／785.0 | 790.7／791.1 | 532.8／533.6 | 535.5／535.9 |
| 队列可播放 | 834.5 | 836.0 | 1481.2 | 584.8 |
| 输出重新拉取与首个新轨 PCM | 853.0 | 853.2 | 1493.3 | 605.1 |
| 首个时钟推进探针 | 1236.2 | 1234.7 | 1982.1 | 977.1 |

候选的供给对照在第二次断供解除前取得首个新轨 PCM，后续引擎时钟和视频提交继续前进。测试也检查 demux 确认后的 PCM 全属所选轨。真片需要按相同边界回查 g13 类等待中的 Range 请求，以及 g10 类等待中的音频首包、解码帧、缓冲与拉取。合成结果未给真片两次慢窗口分配根因。

### 改动与证据

- `TVNASViews.swift` 和 `TVUnifiedPlayback.swift` 接入限于播放中 ISO 切音轨的 seek 恢复和与控制栏无关的时钟探针。`KSMEPlayer.swift` 与 `MEPlayerItem.swift` 负责这次 seek 的恢复预算与代次归属。
- `KSOptions.swift`、`MEPlayerItemTrack.swift`、`MEPlayerItem.swift` 和 `ISOPlaybackAdapter.swift` 提供 Debug 诊断，含首批 Range 起止、首音频包、各媒体首帧、缓冲、拉取及目标轨 PCM。`TVClientTests.swift`、tvOS 项目文件和 `audio-switch-intra.m2ts` 提供两种延迟的回环对照。
- 本机证据目录 `/tmp/nastart-tv-audio-20261204.UQHvRb`，对照见 `single-thread-baseline.log` 与 `candidate.log`。最终 tvOS 回归供给窗 `g1/9F47AB0E` 再次得到 demux 后 521.2 ms 的新轨 PCM。初始夹具曾观察到视频帧尚未产出，随后以全关键帧和单线程软件解码隔离出已解码队列的等待。
- 源码补丁 `iso-audio-switch-source.patch` 已用本轮开工时的完整工作树核对，SHA-256 `f4f545c60d6821edd606334f65cdac1c4887e8bdf46ebbb94412803c6bcf67da`。tvOS Debug 模拟器 `NastartTVTests` 93 项通过，含两条新音轨延迟用例和原暂停 PGS／`+15` 用例。iOS 27.0 Debug 模拟器 `NastartTests` 884 项通过，设备端点和画中画 2 项按环境跳过。结果包为 `final-tv.xcresult` 与 `final-ios.xcresult`。文档、项目文件和 `git diff --check` 通过。

### Muse 复验

从 `/Users/lagransun/workspace/Nastart` 完整工作树签名 tvOS arm64 Debug，记录目标设备、系统、ZIP 和主程序 SHA-256，保数据覆盖安装。两条 `TVISOAudioSwitchDelayTests` 可用 `--offline-ui library` 测试宿主复跑，退回普通入口前清除测试启动参数。

在授权 Jellyfin《变形金刚3》ISO 普通入口加 `--tv-seek-trace`。播放中分别切 AC3 和英文，另采暂停后恢复切轨对照。把每次 `audioSelected`、`seekRequested` 的 `generation` 与 `nativeSeekStarted` 的 `id` 配对，带回同批 `rangeStarted/rangeReturned`（`phase` 与 `request` 对齐）、`demuxSeek`、flush、`seekCompleted`、`firstAudioPacket`、`firstFrameReady`、`playableAfterSeek`、`audioOutputPull`、`firstPCMDequeued` 和 `playbackClock`。控制栏隐藏后继续采集 `playbackClock` 的引擎时钟和 `videoPTS`。同步保存 HDMI／声音录音和可辨识对白，记录实际轨道与端到端出声时刻。遇到超时保留阶段时间和脱敏日志。复核 ISO 直放、时长与退出，结束恢复默认启动。
