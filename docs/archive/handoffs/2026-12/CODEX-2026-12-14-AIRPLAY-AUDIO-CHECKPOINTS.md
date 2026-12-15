# 音频 AirPlay 同一输出端点的采样关联

## 复现与范围

- 当前基线为 `9f6f095c` 加完整工作树，承接 iPhone → MacBook 杂音的 A/B 采集。上一签名候选 ZIP `471f0d6f…` 已通过签名预检。 [Muse 回执](MUSE-2026-12-14-AIRPLAY-AUDIO-REFRESHED-PREFLIGHT.md)
- 离线反例为扬声器切到 AirPlay 后，系统继续报告同一输出端点上的类别或路由配置变化。当前代码为每次通知重新编号，并重排 `routeAfter1s` 和 `routeAfter30s`，会使原切换对应的采样失效。期望保留原切换的时间锚点，同时记录同一端点上的配置通知。
- 变更限于 iOS 发送端诊断。端点实际改变或会话停止后，旧采样必须失效。同端口类型下更换另一实际接收端也视为端点改变。离线验证模拟通知与延迟回调，验证阶段、切换编号、旧回调失效和现有路由策略；声音和接收器表现由 Muse 独立验收。 [A/B 验收方案](GEMINI-2026-12-14-AIRPLAY-AUDIO-STATIC-DIAGNOSTICS-AND-AB.md)

## 源码与证据

- [AudioAirPlayDiagnostics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioAirPlayDiagnostics.swift) 对同一端点上的 `categoryChange` 和 `routeConfigurationChange` 记录 `routeOutputUnchanged`，沿用当前切换编号与原定采样时间。采样前后都核对活跃会话与编号。内部使用端口类型及稳定标识识别端点更换，导出仍使用脱敏端口类型。
- [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift) 注入采样调度器，直接触发 1 秒和 30 秒回调。旧逻辑在一次切换和两条同端点配置通知后，排队回调从预期 4 个增为 8 个，执行最初切换的回调时两项采样均缺失。`before.xcresult` 保留该唯一回归用例的 6 条失败断言。
- Xcode 27.2 的独立 iPhone 13／iOS 26.5 模拟器，修复后 `after.xcresult` 为 14/14，包含 13 项诊断、路由与播放状态单测，以及 1 项同一 AAC 串行运行 VLC／AVPlayer 的 UI 对照。确定性回归用同类型不同端点、停播核对旧采样失效。模拟器已清理，原始证据留本机私有目录。
- 通用 iOS arm64 Debug／Release 无签名构建通过。Debug 于 11:32:04（北京时间）完成，最低 iOS 16.0，主程序 SHA-256 `20e6b4a14d4a873522e57dec7bbd7a6897834c57176172a6ba93cbfe2b177014`。Release 于 11:35:19 完成，主程序 SHA-256 `2f77d712af5a55ce95bda9fde3a801bd39cffc3e8e5da23ac5c2ea57e2ed3eba`。两个主程序均已核对 `routeOutputUnchanged`。项目设置 `ENABLE_DEBUG_DYLIB=NO`，本轮诊断编入主程序。产物和构建日志位于本机私有证据区。

## Muse 独立窗口

Muse 已用工作区 `/Users/lagransun/workspace/Nastart` 完整源码重建并验签 iOS Debug，ZIP `0bc6a309…`、主程序 `f5e89a03…`，确认 `AudioAirPlayDiagnostics.swift` 已编入。该候选尚未装机或采声。待同一 MacBook 接收器可外放、独立近距录音就绪后，先核设备、当前源码、候选签名和现装身份，按需保数据覆盖并无参数启动。iPhone 13 用作基线，原故障 iPhone 18 Pro Max 单独核包和记录。 [签名回执](MUSE-2026-12-14-AIRPLAY-AUDIO-CHECKPOINTS-SIGNING.md)

按同一 120 秒 AAC 依次跑 VLC 与 AVPlayer，再用一条授权网络原始流。各轮回传签名 ZIP 和实际二进制哈希、手机型号和系统、曲目 SHA-256 或脱敏格式及来源、切换后 0–2 秒及稳定 30 秒录音、播放代次与 `transition` 对应的 `routeImmediate`／`routeAfter1s`／`routeAfter30s`。遇同端点配置通知保留 `routeOutputUnchanged`。采样缺失或不适用时保留原始脱敏日志和中途重切、停播或超时证据。收尾停播并恢复原输出。视频 PX-17 使用独立窗口。 [现场预检](MUSE-2026-12-14-AIRPLAY-AUDIO-REFRESHED-PREFLIGHT.md)

### 录音与日志对齐

- 按设备、运行场次、`playbackGeneration` 和 `transition` 核对每轮记录。用切换标记与 `routeImmediate` 对齐起点，核对同编号 `routeAfter1s`、`routeAfter30s` 的采样时间。`routeOutputUnchanged` 仅在收到同端点配置通知时出现，仍归原切换编号。
- 以录音判断 0–2 秒切换瞬态与稳定 30 秒内是否持续出现杂音。录音未取得、日志缺字段、或中途切换／停播导致延时采样失效时，写明具体缺口或原因。证据不足时先不调整缓冲或采样率，视频 PX-17 沿用独立验收。
