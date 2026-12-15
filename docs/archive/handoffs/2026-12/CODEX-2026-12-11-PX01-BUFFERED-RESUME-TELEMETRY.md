# PX-01 真机证据接收与暂停恢复计数（2026-12-11）

## 真机基线

iPhone 13 与 iPad 已保数据安装同签 Debug `f60c9121…`，普通启动且偏好文件字节一致。原指定 S01《哈尔的移动城堡》设备文件入口显示「暂无文件」，Jellyfin 浏览和中／英文搜索未命中。两入口均未开播，未见自然备用路线。 [Muse 真机回执](MUSE-2026-12-11-PX01-DEVICE-STARTUP-AND-PAUSE.md)

《国王大道》S01E02 的双端并播在实际 Jellyfin 原画、KSPlayer／directPlay／localRangeProxy 上取得约 3／10／30 秒稀疏实屏、时钟、缓冲及供给。暂停按路线分别收录，KSPlayer 原画为 10.960／122.480／513.432 秒，AVPlayer/localHLS 固定 12 Mbps 为 12.184／123.708／453.641 秒。六轮都是前台同一会话且仍有缓存的恢复画面证据。全部保留实声待验，冷缓存和后台／锁屏须独立复测。513.432 秒保留为单列长暂停，若需严格 450 秒对照另开一窗。 [验收矩阵](../../../testing/PLAYBACK-FUNCTION-MATRIX.md)

## 计数修正

- 已装包旧逻辑将任何 AVPlayer waiting 样本直接送进 stall 计数。iPad `290FD5EB`、`152FDDF7` 分别有约 14、11 ms 的恢复过渡，当前位置连续缓冲约 50.3、52.03 秒，后续时钟与画面都推进。短窗的旧计数 1→2 保留为原始诊断。
- [PlaybackDiagnostics.swift](../../../../ios/Nastart/Nastart/Playback/Diagnostics/PlaybackDiagnostics.swift) 仍记录原 waiting、等待原因、缓冲和系统原生计数。实际进入过播放的同一计划在暂停后恢复时，若当前位置有连续缓冲，先暂记此次等待。缓冲失去或等待达到既有 1.5 秒无进展窗口时，从原等待起点计入。播放中进入 waiting、无缓冲恢复、首次起播的计数沿用原有路径。修正作用于采样诊断，播放、缓冲、候选提交和证书策略沿用现有值。
- [PlaybackNextCoreTests.swift](../../../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift) 复现 123.708 秒暂停、52 秒缓冲与 11 ms 的恢复过渡，验证等待与随后推进样本的计数。对照常规在播 waiting、空缓冲恢复及跨过已有无进展窗口的等待仍计入。
- 空白 iPad A16／iOS 26.5 模拟器的播放核心 518 项均通过，零失败、零跳过。播放阶段报告脚本 44 项通过。既有 KSPlayer 全屏候选的 SwiftUI 状态发布警告仍可见。
- iOS 通用 Release 无签名构建通过，HEAD `9f6f095ceeb5` 加当前完整工作树，2026-12-11 11:10:49 CST，主程序 SHA-256 `0bf083212ab6cba02747b192bd6a49fc6dccacf8ed4f0e884c73bc965639d7e9`。包和原始日志留本机私有证据区。

## 真机复验回执

后续同签 Debug `daf6d687…` 已通过 iPad 前台有缓冲恢复计数子项。S01 双入口仍未开播，等待可读同版片源。物理实声和冷缓存恢复继续待验。 [Muse 真机复验](MUSE-2026-12-11-PX01-BUFFERED-RESUME-DEVICE-RETEST.md)

## 原真机复验安排

1. 优先只读定位两入口可打开的同版 S01。《哈尔的移动城堡》（2004）的历史样本约 2.7 GB，MKV／720p／H.264／AC3，旧路径及文件名见样本表。以当前配置核对已授权的设备文件来源、分享目录与 Jellyfin 影片库媒体信息。用文件容量、时长、分辨率、编码和可用轨道匹配实际版本，确认两入口打开同一版后，以同起点、档位、轨道做单设备对照，留可辨画面、声音及 30 秒持续播放。任一路找不到，保留当前只读目录与检索证据。 [S01 历史样本](../../../testing/samples/2026-08-12-PLAYBACK-MATRIX-18-SAMPLES.md) · [历史双入口线索](../2026-10/2026-10-10-SIGNOUT-OWNERSHIP.md)
2. 当前变更源码需要新候选包验证。开窗先核 iPhone 13／iPad 身份、构建与签名，保数据并普通启动。优先用独立近距录音或现场听测补真实声音。在 iPad 以同片 AVPlayer/localHLS 固定 12 Mbps 做一轮前台短暂停，确认同 trace、plan、route 的 paused→waiting→playing、缓冲及恢复后画面和实声。如果仍有短暂 waiting，回传 `stallActive`、`stallCount`、`lastStallDurationMs`、`accessLogStalls`、等待原因、缓冲和推进。已有前台长窗按各自时长保留。
3. 保留 PX-12 双请求已证，真人中央单击与原生 VoiceOver 分别取证，历史 `153E8DA4` 单列。TV 等亮屏采 F/R/D 及实体遥控／HDMI。iPhone 13 双脉冲与 AX 长窗沿用，活动 cue PGS Off／恢复、真实外置 SRT 与 PX-15 四来源继续分窗。完整工作树、设备数据、证书、CarPlay 禁用、TV Release CloudKit 门槛及 iPhone 18 现有端点与配对均保留。
