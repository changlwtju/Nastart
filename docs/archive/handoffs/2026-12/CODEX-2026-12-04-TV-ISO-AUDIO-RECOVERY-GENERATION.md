# Apple TV ISO 音轨恢复代次与遥控接续

## 真机基线

Apple TV 4K 第三代，tvOS 27.2（24K122），arm64 Debug。签名 ZIP SHA-256 `318005e1569a25ffd544673d705785aeca0176fc27e708719afc10a8cf049afe`。两条 `TVISOAudioSwitchDelayTests` 真机通过，延迟 Range 和延迟供包的首个新轨 PCM 分别约 801 ms、601 ms。Jellyfin ISO 走 `ksPlayer + directPlay + localRangeProxy`，Menu 返回详情正常。

| 播放中切轨 | 锚点 | demux | 后续边界 | 首 PCM |
| --- | ---: | ---: | --- | ---: |
| eng `g9/E80B01CF` | 122.317 s | 970 ms | 首音频包 1166 ms，首解码视频帧 1771 ms，2184 ms 有帧仍等待，2870 ms 可播放 | 2920 ms |
| AC3 `g10/F00A41B0` | 137.709 s | 1170 ms | 1772 ms 以约 0.292 s 聚合缓冲转入可播放 | 1820 ms |

g9 的阶段用时约为 demux 后 1950 ms，其中已有解码帧的等待记录至可播放约 686 ms。g10 的 demux 后约 650 ms 取得 PCM。回执尚缺每轨解码帧区间、目标 PTS 匹配及每阶段完整 Range 汇总，现有聚合缓冲量不足以判定阻塞的是哪条队列。

暂停对照 `g2/DEB7A6B8` 恢复前无新轨 PCM，应用收到恢复后约 51 ms 首次出队。另一次控制栏自动隐藏后，遥控 Play/Pause 注入未见 `playIntent`，使用屏幕按钮完成了对照。遥控路由作为独立问题。音频实声、实际语言、电视输出延迟待验。

## 脱敏日志复查

首帧和 PCM 使用减去源起始 PTS `600 s` 后的媒体秒数。下表括号内为相对该代次锚点的偏移。

| 代次和目标轨 | 目标 PTS | 首解码音频帧 | 首解码视频帧 | 旧包可见的缓冲证据 |
| --- | ---: | ---: | ---: | --- |
| `g9/E80B01CF` eng 轨 1 | 122.317178 s | 122.347500 s（+30.3 ms） | 122.997878 s（+680.7 ms） | 等待时聚合 0.166833 s／4 帧，可播放时 1.001000 s／16 帧 |
| `g10/F00A41B0` AC3 轨 2 | 137.708778 s | 137.696000 s（−12.8 ms） | 137.929456 s（+220.7 ms） | 等待时聚合 0.166833 s／4 帧，可播放时 0.291958 s／7 帧 |
| `g2/DEB7A6B8` 暂停选 eng 轨 1 | 9.161567 s | 9.174167 s（+12.6 ms） | 9.551211 s（+389.6 ms） | 先达到可播放，收到屏幕恢复指令 50.8 ms 后才取到首 PCM |

两条播放中切轨的首视频包均为非关键帧。eng 的已知首解码视频 PTS 超出候选的 250 ms 近锚点窗口，AC3 的首解码视频 PTS 在窗口内。旧日志缺每路连续储备和帧尾 PTS，无法确认 AC3 的首音频帧是否覆盖锚点，也无法归因旧包两次可播放决策。eng 初期两次播放时钟采样已前进，最近提交视频 PTS 仍相同，此后两者皆推进。

两条慢窗及暂停对照各阶段仅有六次 Range 发起样本，含五次返回和一次无分类失败。旧包 `nativeSeekStarted → demuxSeek` 分别为 943、1168、1187 ms。这些是完整的 native demux 窗口。阶段内的全部请求数、请求耗时和失败原因没有历史证据。

## 实现与验证边界

- 播放中 ISO 选轨带目标 FFmpeg 音轨 ID 进入同位置 seek。音视频数据附带本次 native UUID。恢复短缓冲要求当前代次带像素的视频和正确新轨 PCM 在锚点邻近组成连续区间，并有时间重叠。正常门槛保留用于首帧过晚或区间不足，短缓冲只影响当前切轨启动。PCM 拉取过滤上一代及其他音轨。播放器在同步 seek 时重新进入加载，沿用用户最新播放／暂停意图。
- `audioSwitchBufferWait`、`playableAfterSeek` 同时记录目标锚点、每路帧数、当前代次匹配帧数、包队列、连续 PTS 区间和解码秒数、是否覆盖目标、短缓冲阻塞与实际判定。时钟探针保留停滞采样与最近提交的原始视频 PTS，控制栏隐藏时仍工作。
- `rangePhaseSummary` 的 `phaseMs` 是 native 开始至 demux 返回、以及 demux 返回至首 PCM 或阶段提前结束的单调时钟跨度。`sumRequestMs` 是该阶段起始的全部请求耗时之和，允许并发重叠，晚返回仍归原阶段。汇总全部发起数、完成数、未完数、任务取消、URLSession 取消、超时及其他安全错误代码。每阶段只展开前六条样本。资源释放、监听失败或新 seek 结束当前汇总。阶段内请求类目可以重叠执行，整段墙钟还包含其他工作。
- 控制栏独立用离线 XCUITest 等待实际自动隐藏，再注入 Play/Pause，观察暂停和恢复意图。模拟器成功；设备回执的注入缺失仍待复现。SwiftUI 按键到达记录在 `tv-transport-interaction-debug.json`，KS 系统媒体命令额外记录 `mediaRemoteCommand`。两条路径分别取证。
- 音频测到的是新轨 PCM 出队。视频测到的是解码或提交的 PTS。真实 HDMI／扬声器出声、语言及端到端耗时仍待现场采集。

## 模拟器阶段对照

tvOS 27.2 模拟器（24K150），本地 M2TS 经真实 ISO Range 代理和 KSPlayer。各列从选轨开始计时，单位毫秒。

| 夹具与代次 | demux | 首新轨包 | 首解码视频帧 | 可播放 | 首新轨 PCM |
| --- | ---: | ---: | ---: | ---: | ---: |
| 延迟首 Range，`g1/F6EEC4A7` | 758 | 758 | 759 | 808（普通缓冲） | 823 |
| 延迟新轨供包，`g1/96A62DDF` | 114 | 566 | 568 | 616（短缓冲） | 631 |
| 首视频解码延后约 650 ms，`g1/CC2A828D` | 151 | 163 | 816 | 853（短缓冲） | 871 |

延迟 Range 这一窗 demux 汇总 20 个请求、757 ms 阶段墙钟、734 ms 请求耗时之和。供给期为 2 个请求、66 ms 墙钟、8 ms 请求耗时之和。供包慢窗 demux 汇总 21 个请求、114 ms 墙钟及 87 ms 请求耗时之和，供给期只有 2 个请求、517 ms 墙钟及 5 ms 请求耗时之和。首视频延迟夹具在 `presentableVideoMissing` 时已有 0.501 s 新轨解码、5 个视频包、0 个带像素帧。随后两路各有 0.501 s 与 0.420 s 连续解码才出队。纯策略对照验证 681 ms 晚起点、PTS 不连续和音轨连续区间不足均拒绝短缓冲。

暂停对照在队列已可播放时仍没有 PCM，显式恢复后约 25 ms 出队。连续两次切轨只观察到第二代正确轨道 PCM。注入超时与两类取消的汇总单测覆盖样本上限之外的请求和跨阶段完成，实际模拟网络请求未出现 URLSession 超时。控制栏用例确认自动隐藏后焦点为 `video`，首个 Play/Pause 到达隐藏状态，第二个到达显示状态。

## 本地编译和回归

使用 Xcode 27.2（27B52）和 arm64 模拟器。tvOS 最终源码 `NastartTVTests` 98 项通过，另有 `TVLaunchTests/testPlayPauseCommandReachesPlaybackWithChromeHidden` 通过。全套包括既有的暂停 PGS、空档、+15 和首帧用例。本轮真机 WebDAV 回归沿用原结果。

iOS 27.0，`NastartTests` 全量 884 通过、2 跳过、0 失败。跳过的是需要显式设备端点的用例和模拟器无法创建 PiP 控制器的用例。全量运行起步早于最后一处 Debug 诊断锁改动，最终源码重新编译并通过共享队列快照、整块 Range 读取、释放取消三项。日志和 xcresult 在本机临时证据目录 `/tmp/nastart-tv-generation-20261204.FonI91`。

## 修改文件

- KSPlayer 恢复、输出标识与测试钩子。`MEPlayerItem.swift`、`KSMEPlayer.swift`、`MEPlayerItemTrack.swift`、`Model.swift`、`CircularBuffer.swift`、`KSOptions.swift`。
- tvOS 意图与按键分路取证。`TVNASViews.swift`、`TVViews.swift`、`NastartTVApp.swift`、`KSPlayerLayer.swift`。
- Range 阶段诊断和测试。`ISOPlaybackAdapter.swift`、`TVClientTests.swift`、`TVLaunchTests.swift`。
- 进度、当前交接、架构、开发状态、验收矩阵及本文件。

## Muse 真机复验指令

> 在 `/Users/lagransun/workspace/Nastart` 使用完整当前工作树构建 NastartTV arm64 Debug。核对 Apple TV 4K 第三代的连接及 tvOS 构建号，记录源码、签名 ZIP 和主程序 SHA-256，保数据覆装。Codex 已在离线 tvOS 模拟器通过两项原切轨夹具、首帧滞后、用户暂停、代次覆盖、PTS 对齐与独立遥控用例。
>
> 先在真机运行 `TVISOAudioSwitchDelayTests`。再用 `--tv-seek-trace` 打开授权的 Jellyfin《变形金刚3》ISO，保持 `ksPlayer + directPlay + localRangeProxy`。播放中在约 122.3 s 切 eng、约 137.7 s 切 AC3，分别至少两次。按 generation、native ID 与目标流保存 `nativeSeekStarted` 至 `firstPCMDequeued`、两段最终 `rangePhaseSummary`、首包、首解码帧、逐轨 PTS 和 `audioSwitchBufferWait`／`playableAfterSeek`。同时采 `playbackClock` 和原始视频 PTS。无法命中同一画面时记录实际锚点；采 HDMI 或现场有声录像验证实际语言和端到端延迟，保留 PCM 与声音各自的时间点。最后用显式恢复重跑一次暂停切轨，核对恢复前无 PCM、恢复后时钟及画面正常。
>
> 独立使用 `--tv-exit-probe player-transport`，并在授权片的正常播放界面分别验证。等待控件消失，记录焦点，再各按一次真实 Siri Remote 与自动化注入的 Play/Pause，每次保留按前／按后的画面、时钟、焦点及实际播放状态。采缓存的 `tv-transport-interaction-debug.json`、SwiftUI `playIntent` 与系统 `mediaRemoteCommand`，区分命令未到达、另一条渠道处理或收到后状态未变。遇到失败保留代次和脱敏时序。核对一次 ISO 时长、+15 和 Menu 返回，结束恢复普通启动。沿用已通过的 WebDAV 遥控和 PGS 真机验收。
