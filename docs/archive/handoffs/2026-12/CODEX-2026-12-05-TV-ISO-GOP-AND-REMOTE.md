# Apple TV ISO 关键帧边界和遥控状态同步

Apple TV 4K 第三代，tvOS 27.2（24K122），arm64 Debug，签名 ZIP `24d07d27b688d76926c15acd82c3642ec98969aefe182de312a5e43ace91c78b`。该包的 `TVISOAudioSwitchDelayTests` 真机 7/7，Jellyfin ISO 直放、+15 和 Menu 返回通过。暂停选轨恢复前无新轨 PCM，显式恢复后约 33 ms 出队。

## 真片脱敏日志

| 新轨和代次 | 锚点 / 首读视频包（媒体秒） | seek 后虚拟字节 | 首解码视频 PTS | 可播放时连续解码秒数（音频 / 视频） | 判定 | 选轨至首 PCM |
| --- | --- | ---: | ---: | --- | --- | ---: |
| eng `g8/BE177852` | 122.395 / 122.539 非关键帧 | 365383296 | 122.998 | 0.0008 / 0.667 | 稳态，首视频过晚 | 2.173 s |
| eng `g8/F5207338` | 122.554 / 122.622 非关键帧 | 366163968 | 122.998 | 0.213 / 0.667 | 稳态，首视频过晚 | 3.917 s |
| AC3 `g9/DA67357C` | 137.861 / 137.929 关键帧 | 430650432 | 137.929 | 0.667 / 0.250 | 短缓冲 | 1.153 s |
| AC3 `g9/70A18710` | 138.014 / 138.055 非关键帧 | 431305920 | 138.889 | 2.176 / 0.667 | 稳态，首视频过晚 | 2.290 s |

第二个 eng 窗口的 demux 为 0.581 s，返回至首 PCM 为 3.263 s。四个锚点均不同。表中的连续解码秒数来自可播放判定时的队列，断续的音频 PTS 会缩短连续跨度。日志可识别首视频偏离锚点和实际选中的恢复策略，单次 Range、Range 汇总和菜单勾选无法确定个别等待的原因。PCM 是应用出队时间，HDMI、扬声器和真实语言尚未测。

离线 `player-transport` 的注入在隐藏状态、焦点 `video` 时命中 `playPauseCommand.hidden`，控制栏出现并可恢复。真片同焦点的自动注入走系统 `mediaRemoteCommand=pause`，约 32 ms 到达命令处理器。时钟从 145.877 s 到 145.970 s 后冻结，控制栏未出现，该次无 SwiftUI `playIntent`。其后首次点屏幕播放控件仍发出 `play=false`，证实控件保留了旧播放意图。

## 修正与离线回归

- `TVNASViews.swift` 通过 KS 状态回调和现有刷新同步播放意图。屏幕按钮处理时从当前播放器读取意图。系统命令和 SwiftUI 命令保留各自的控制栏行为。
- `KSPlayerLayer.swift` 让系统媒体播放／暂停处理统一在主线程执行，保留系统命令映射。`MEPlayerItem.swift` 为切音轨记录第一个视频关键包的 PTS、虚拟字节与代次。
- `TVClientTests.swift`、`TVLaunchTests.swift`、tvOS Xcode 工程及 `Tests/Fixtures/audio-switch-long-gop.m2ts` 增加长 GOP 和遥控回归。合成片有两条 AC3 音轨，25 fps、每 75 帧一个 IDR，包含 3.005 s / 6.005 s 两个媒体时间关键点。同一次切轨仍按原代次、新轨及画面门槛判断。
- 后续可比较回读策略。当前候选保留现有 seek 回读位置与 250 ms 门槛。合成片固定 GOP 的结果支持锚点优先复验。

| 合成锚点 | demux 落点 / 首视频包 / 首关键包字节 | 首视频包 PTS | 首带像素帧 PTS | 连续解码秒数（音频 / 视频） | 判定 |
| --- | --- | ---: | ---: | --- | --- |
| 2.820 s | 451584 / 451584 / 487680 | 2.805 s | 3.005 s | 0.508 / 0.520 | 短缓冲 |
| 3.080 s | 495360 / 495360 / 985344 | 3.045 s | 6.005 s | 1.016 / 0.640 | 首视频过晚，走稳态 |

两次实际首读均落在非关键包。跨点后首个视频提交等到播放时钟接近 6.005 s，说明读取、解码与屏幕帧提交的时间边界各自有意义。用例从同一代次日志核查回读和视频提交 PTS，检查首 PCM 及后续 PCM 均来自新轨。

Xcode 27.2 arm64 tvOS 27.2 模拟器上 `NastartTVTests` 101/101，加独立 `testPlayPauseCommandReachesPlaybackWithChromeHidden` 1/1。iPhone 17e iOS 27.0 模拟器上共享时间线、队列与 Range 4/4。MediaRemote 定向项调用系统命令注册所用的处理器，断言 native pause 只调用一次、状态同步、后续屏幕播放只调用一次。独立 SwiftUI 用例从隐藏栏注入，核弹栏、暂停、恢复和自动隐藏。模拟器没有使用实体 Siri Remote。

生成夹具使用 FFmpeg 9.1 的 `testsrc2=size=96x64:rate=25`、440 Hz 和 880 Hz 两个 48 kHz 正弦输入。映射为一个 H.264 视频和两条 96 kbps AC3 音轨。视频 75 帧闭合 GOP，`keyint=75:min-keyint=75:scenecut=0:bframes=0:open-gop=0`，时长 18 s，开启 `mpegts_m2ts_mode`。夹具 SHA-256 `3594720ff024b7cabcf183a8a78bb2182c85b0f0be10455be3d6e952aa987af7`。

## Muse 复验指令

> 在 `/Users/lagransun/workspace/Nastart` 使用完整工作树构建 NastartTV arm64 Debug。核 Apple TV 设备和系统、保数据覆装并记录新 ZIP 和主程序 SHA-256。先跑 `TVISOAudioSwitchDelayTests`（新增两项长 GOP）及 `TVTransportControlTests`。授权 ISO 用 `--tv-seek-trace` 在 eng 两个目标附近与 AC3 137.861 / 138.014 s 两侧重复。回传实际 anchor、generation/native ID、seek 字节、首读视频包/首关键包/首可呈现帧、逐轨连续 PTS、完整 Range 阶段及可播放、首新轨 PCM。补测暂停切轨后再恢复，核 ISO 直放、+15 和 Menu。
>
> 将 `--tv-exit-probe player-transport` 和真片分开。每次等控制栏隐藏、焦点为 `video`，分别跑一次自动注入和实体 Siri Remote。回传按键来源、状态、时钟、控制栏可见性、`mediaRemoteCommand`、`playPauseCommand.hidden`、`playIntent`，并确认系统暂停后屏幕「播放」点一次即可恢复。HDMI 或现场有声录像单独验证实际语言与端到端出声。结束恢复普通启动。
