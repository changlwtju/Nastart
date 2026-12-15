# iPhone → MacBook 音频 AirPlay 杂音 A/B 候选

接 [Muse 源码初排](MUSE-2026-12-14-AIRPLAY-AUDIO-STATIC-TRIAGE.md)。从 `/Users/lagransun/workspace/Nastart` 当前完整工作树制作移动端 Debug。现场问题仍由 MacBook 接收端实声判定。

## 改动与诊断口径

- 正常 `AudioPlaybackSession` 在首播和原有首播重试中用 `.playback`、`.default` 和空显式选项。`setCategory`、`setActive` 依原先顺序各自调用，每次记录 `operation`、`phase`、`generation`、单调时间与成功状态，失败只记错误域／码。原暂停、队列、中断、输出移除时的暂停和连接安全沿用。 [Apple 类别选项](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/allowairplay)
- `audio_output_snapshot` 记录 iPhone `AVAudioSession` 当前输出端口类型、`sampleRateHz`、`ioBufferDurationMs`、`outputChannels`、`outputLatencyMs`、类别、模式和共享策略。切换前使用播放期间最近一次采样与通知所带旧路由匹配，记录样本单调时间和年龄。旧路由缺失或未采到时单独标明。相同端口的值按采样时间理解。切换当下及后一秒、三十秒取样，后两点要求同一代次、同一路由、没有较新的切换；已停止或已换源时旧点自然丢弃。保密字段只有本机内存中的端口身份比对值，日志仅保留端口类型。AVPlayer 对照另记录 `externalPlaybackActive` 的观测变化。 [Apple 路由变更说明](https://developer.apple.com/library/archive/documentation/Audio/Conceptual/AudioSessionProgrammingGuide/HandlingAudioHardwareRouteChanges/HandlingAudioHardwareRouteChanges.html)
- 两个 Debug 模式都可收 `VLCAudioOutput` 的固定事件。VLC 只在其库日志真正出现 AudioUnit 打开、模块移除、打开失败、路径回调或欠载时发事件；同类消息限频，欠载只记已报告字节。结束播放后移除本批监听。它是现有 VLC 库的输出事件证据，要求同一时段仅运行一首诊断音频。音轨元数据继续留在原 `audio_stream_decoded`。iPhone 系统会话指标和 VLC 事件均没有 MacBook 实际输出格式或声学结果。 [VLCKit 日志接口](https://videolan.videolan.me/VLCKit/interface_v_l_c_library.html) · [VLC AudioUnit 输出](https://raw.githubusercontent.com/videolan/vlc/3.0.x/modules/audio_output/audiounit_ios.m) · [VLC 欠载报告](https://raw.githubusercontent.com/videolan/vlc/3.0.x/modules/audio_output/coreaudio_common.c)

## Muse 同签现场步骤

1. 核实际接收杂音的 iPhone、同一 MacBook、签名包和现装身份，保数据签装并正常启动。确认实声录制途径可用，维持同一网络、接收器音量和发送端音量。重复 A/B 时按同一顺序和播放位置切路由。转发时只给脱敏日志与有权分享的实声样本。
2. Debug 用 `--debug-airplay-audio-compare` 启动隔离对照。页面只生成一份本地合成 AAC-LC M4A（44.1 kHz 双声道、75 秒），VLC 和系统 AVPlayer 两个按钮使用同一文件并各从头以 1× 播放。拍下两轮同一个 SHA-256 与各自播放代次。开始 VLC，先核 iPhone 本机外放，再在播放中用同一系统路由选择器切到 MacBook。记录路由动作后的约 0–2 秒瞬间，另录稳定连续 30 秒。若异常未稳定，也保存完整窗口。停止、恢复回本机且确认前一轮结束，再从头用 AVPlayer 同法做对照。
3. 判定时对齐实声录音的切换时刻、对应代次的 `routeBefore`／`routeImmediate`／后续采样和实际观察到的 VLC 事件。区分短暂切换噪声、持续杂音、断续与未出声。接收器勾选、端口类型或时钟推进只用来对齐操作。
4. `--debug-airplay-audio-trace` 走普通播放器，用一条已有授权的网络原始流在 1× 复测。确认实际为原始供给，记录原片格式和真实路线，按相同方式分别记录切换瞬间与稳定 30 秒。优先同编码；若编码不同，将该差异留在回执里。停止本轮播放和采集，恢复原路由与普通无参数启动。

本批未修改产品播放引擎选择、采样率偏好、NAS 缓冲、端点、凭据、配对、证书、CarPlay 或 TV Release CloudKit。视频 PX-17 继续使用自己的合格原片和实际音画窗口。

## 构建与离线证据

从 `9f6f095ceeb5` 加完整工作树，Xcode 27.2 通用 iOS arm64 Debug（最低 iOS 16.0）无签名编译通过。北京时间 07:47:31 本机候选 `/Users/lagransun/Library/Logs/nastart-airplay-audio.zB5nh7/iOS-unsigned/Nastart.app`，主程序 SHA-256 `d20086bb46fd0490e246eb8ce1bbea649968ee707fca64bae1357532d9ad52b9`。真机签装和接收端现场未执行。

iPhone 13 iOS 26.5 模拟器 `testAirPlayAudioComparisonUsesOneFixtureAndRunsEnginesSeparately` 通过。同一个合成文件 SHA-256 保持一致，两种引擎各自推进本机时钟、停播并交还入口。`local-output-summary.log` 显示 VLC `generation=1`、AVPlayer `generation=2` 的 `setCategory`、`setActive` 分别成功，均有系统会话输出采样，VLC 另有 `audioUnitOpened`。启动采样时 VLC 所在会话为 48,000 Hz／10.000 ms，随后 AVPlayer 所在会话为 44,100 Hz／10.884 ms；这两笔是串行模拟器启动采样，未选接收器，不能用来判断 MacBook 的音质、输出格式或杂音根因。

4 项既有回归通过，覆盖旧路由观察、断连与中断规则、音频定位／暂停／停止／自然结束书签，以及队列独立进度和自动下一首（`route-policy.xcresult`）。
