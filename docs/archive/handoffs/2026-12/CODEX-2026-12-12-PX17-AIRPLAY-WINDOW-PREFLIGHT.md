# PX-17 视频 AirPlay 现场前核对

对当前完整工作树与最近签装 Debug 的构建快照进行只读比对。HEAD 一致，132 个已跟踪非文档差异块、19 个未跟踪非文档文件的内容均一致。留档 App 严格深度验签通过，主程序 SHA-256 `b01c18eac6a1f50b77a999d7682fb7bc87969c8ad5ca23850e90626c1823e712`，ZIP SHA-256 `cfc44179db54eb17095ff0e28d36fdca2582cbde30c9eb8830a9d4f821a20620`，均与回执一致。此为本机产物与源码核对。真机开窗时由 Muse 核对目标设备与现装身份，匹配时沿用原包。 [签装回执](MUSE-2026-12-12-PX05-PX07-PIP-DEVICE.md)

## 片源与接收器

- 设备文件候选为「设备 → 文件 → 已有 DSM 影视来源」中的《斗破苍穹剧场版 双帝之战》。已有 MP4、DSM 原画 `directPlay / localRangeProxy` 和真实本机出画，trace `1A94E94E`。该窗未确认原片的 H.264／AAC、已知完整长度及 AirPlay 原片准备结果，保留为候选。 [设备文件回执](MUSE-2026-12-12-PX05-PX07-PIP-DEVICE.md)
- Jellyfin 暂无回执确认可用于本轮的合格 MP4。《国王大道》的历史不支持提示只作入口对照。S19 设备文件回执为 MKV 匹配的 HLS，沿用画中画结论。 [AirPlay 回执](MUSE-2026-12-12-PX17-VIDEO-AIRPLAY-AND-EOF-DEVICE.md) · [S19 回执](MUSE-2026-12-12-PIP-DSM-FILE-AV-DEVICE.md)
- Apple TV 曾被 Bonjour 发现，实际接收器窗口仍待现场。合格片源以已有授权库的原片信息和面板准备结果确认。首选 H.264／AAC MP4，有完整长度、可定位、原画通过本机认证 Range 代理。准备阶段会读取整部文件，样本大小需匹配设备剩余空间。 [首版准入](../../../../ios/Nastart/Nastart/Playback/VideoAirPlay.swift)

现场分别从 Jellyfin 与设备文件进入同版原片或两个各自合格的原片。先在本机非零位置取播放意图、实际路线和短实屏，再经「视频 AirPlay → 准备原片」选择同一接收器。每条路线记录电视画面与物理实声，暂停后在系统路由选回本机，核同一文件、位置和暂停意图。另补一次准备中取消或失败，并核恢复。接收器未就绪时可单采合格源准备和取消，整项仍保持待验。 [现有实现与取证字段](CODEX-2026-12-12-PX17-VIDEO-AIRPLAY-AND-EOF.md)
