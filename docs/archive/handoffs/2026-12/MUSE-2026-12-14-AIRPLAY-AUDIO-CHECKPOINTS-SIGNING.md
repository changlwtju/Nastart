# 音频 AirPlay 切换采样修复：签名候选回执

- 源码：`9f6f095ceeb536ad1a2071d2000c45e148f57093` 加完整未提交工作树。构建前后已核对 tracked 差异清单 SHA-256 `2f58d542d39d625d436207063f839d4ce25ca1a58419d8ca1a7952746eae4ac1`、未跟踪文件哈希清单 SHA-256 `e95089aa9711d00b9fd0d93d0bfedc82fe0a437ad4c79f6bd91f306f82d46165`。`AudioAirPlayDiagnostics.swift` 已编入主程序，二进制含 `routeOutputUnchanged`。
- 2026-12-14 约 11:41（北京时间）重新构建 arm64 iOS Debug 成功，最低 iOS 16.0。签名和嵌套组件通过严格验证，ZIP 内二进制与签名主程序校验一致。签名配置覆盖 iPhone 13，有效至北京时间 12-15 18:57:45，未启用 CarPlay。候选和原始构建清单留在本机私有证据区。
- 签名 ZIP SHA-256：`0bc6a309b299a26c4e256914f286a033022f00b288a073f62eb9e7858822de02`
- 签名主程序 SHA-256：`f5e89a0305243661943a5d3da376e16f3cd57130f9d552d5a26b996dec516eb0`

iPhone 13 已从 USB 确认 iOS 16.3.1；MacBook 仍静音，未确认独立近距录音就绪。未覆装、未发声、未修改原路由或音量，暂无装机偏好对比和实声结论。iPhone 18 Pro Max 是原故障机，另开验证窗，iPhone 13 仅作对照。旧包 `471f0d6f…` 不作本修复现场证据。

现场先核候选、设备和现装身份，保数据更新后无参数启动，核偏好。沿用[源码回执](CODEX-2026-12-14-AIRPLAY-AUDIO-CHECKPOINTS.md)与[三轮实声方案](GEMINI-2026-12-14-AIRPLAY-AUDIO-STATIC-DIAGNOSTICS-AND-AB.md)：同一 AAC 的 VLC／AVPlayer、授权网络原始流；每轮留切换后 0–2 秒与稳定 30 秒的独立近距录音，按 `playbackGeneration` 和 `transition` 核 `routeImmediate`／`routeAfter1s`／`routeAfter30s`。同输出端点通知保留 `routeOutputUnchanged`。采样缺失须标明实际情况，不能以路由勾选或播放时钟代替。结束停播恢复原输出；视频 PX-17 另测。
