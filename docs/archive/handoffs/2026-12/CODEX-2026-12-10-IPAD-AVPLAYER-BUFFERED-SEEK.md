# iPad 固定 12 Mbps 候选对时修复（2026-12-10）

## 真机对照

同一 iPad A16、iPadOS 26.6、Debug `ac2f9ade…`，Jellyfin《国王大道》。A/B 为同片不同时间段。旧包另一个 1.25×＋锁横屏窗口曾提交 12 Mbps，但播放位置约 92.63 s。固定档和倍速的同段对照留给新包。 [Muse 真机回执](./MUSE-2026-12-10-IPAD-AVPLAYER-CONTROLS-DEVICE-RETEST.md) · [早一轮回执](./MUSE-2026-12-10-TV-DSM-PX12-DEVICE-FOLLOWUP.md)

| 窗口 | 预热与对时 | 结果 |
| --- | --- | --- |
| A，仅切 12 Mbps，`8A2899EA → 23A8F17D` | 1,771 ms 解出 PTS 75.659 s。11,213 ms 对时，候选／原流 75.663／75.586 s，item ready、非空，连续加载范围 72.072–128.003 s | 14:45:04.678 提交 AVPlayer/localHLS。两次坐标单击均唤出真实控制栏，AX 值切为已显示，`playback.episodeMenu` 可见。 |
| B，1.25×＋锁横屏，`153E8DA4` | 6,176 ms 已解出 PTS 242.701 s。8,195 ms 的候选和原流为 242.703／242.773 s，但 item 仍为 `.unknown` 且报告空缓冲。9,739 ms 依据 240.240–246.041 s 的加载范围发出第二次精确 seek，目标 245.039 s。 | 第二次 seek 没有完成事件。后段加载范围清零，候选时钟移到 245.038 s，原流继续至 282.716 s。AV access log 末样有 36 个媒体请求和 193,909,968 B，仍无可用范围或 seek 后解码帧。14:51:05.443 在原 40 秒预算到期，固定档未提交。 |

`bufferedSeek` 阶段原先的 `seekResult=true` 读取的是首次 seek 回调。第二次精确 seek 依赖的旧加载范围在 item 未就绪且解码缓冲为空时仍可存在。字节继续进 AVPlayer，现场资料不足以判定服务端为何在该片段晚供给，以及新包同段恢复效果。B 的 KSPlayer 触控和 C 未进入剧集均保留各自结论。A 的坐标触控独立于 VoiceOver 原生 AX 激活。

## 修复范围

- [候选对时策略](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift) 要求候选 item ready 且缓冲非空，才允许依据候选范围做那一次精确纠偏。否则沿用已有的持帧／静音追赶，后续以当时的加载范围重新判定。保留 40 秒 HLS 总预算、一次纠偏、原流保留和提交所需的 100 ms 对时、150 ms 帧差、0.5 s 连续前向储备。
- [候选路径与诊断](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 独立记录 `initialSeekResult` 和 `bufferedSeekResult`，`seekResult` 反映最近发出的那次 seek。第二次 seek 时清除旧帧。`candidateBufferAheadSeconds` 按候选时钟所在的连续加载区间计算，同时保留加载范围、状态、帧 PTS、两个时钟与媒体请求计数。已有 AVPlayer 触控与 AX 修复继续使用。
- [回归测试](../../../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift) 重放 `153E8DA4` 的具体位置、范围和倍率，验证未就绪时拒绝第二次 seek，就绪后仍可使用同一范围，旧帧或空范围均无法提交。既有实际解码用例同时核对两次 seek 回调归属。

## 本地验证

- HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加完整工作树，Xcode 27.2（27B52）。空白 iPad A16 模拟器（iOS 26.5 / 23F77）上 `PlaybackNextCoreTests` 为 517 通过、0 失败、0 跳过。另跑两项定向及一项回环 HLS 对照，均通过。
- 本机 HLS 两轮请求同一个 `seg060.ts`（起点 240 s），首次目标同为 242.7045 s。用受控原流时钟复现落后后追赶，1×／1.25× 的纠偏均返回 `true`，新帧 PTS 分别为 244.958／245.000 s。对时时钟差 85／78 ms，连续前向储备 54.920／54.878 s。此窗验证真实 AV 解码和候选对时，实际 Jellyfin 供给与最终提交留给真机。
- iOS 通用 Release（关闭签名）完整构建通过，主程序时间 15:21:49（UTC+8），SHA-256 `b362a8c9bfc3608c8b870bdff8d2787fb1a89ebc74025c55844662e6c7ee0154`。构建、日志、回环复现和 XCTest 结果位于本机私有目录 `~/Library/Logs/nastart-px12-seek.55Q76w`。

## 转交 Muse

1. 在 `/Users/lagransun/workspace/Nastart` 的完整工作树构建签名 iPad Debug。现场核设备和安装身份，记录源码、配置、时间、包和二进制 SHA-256，保数据覆装并无参数启动。保持证书策略、CarPlay 禁用、TV Release CloudKit 门槛及 iPhone 18 原 DSM 端点和配对。
2. 使用《国王大道》，在约 03:53 的相近播放时钟分别做固定 12 Mbps 的 1× 对照及 1.25×＋锁横屏复验。先核 `replacement_committed` 和落地 AVPlayer/localHLS 同 trace，再做人工中央单击、单独 VoiceOver 原生激活、非默认设置跨季保持和快速连点。保留实际出画、两个时钟、前后 AX 值、控制栏和选集，以及新旧 trace。失败回传脱敏候选逐秒、两次 seek 回调、范围／预热帧 PTS、AV 状态、媒体段接收和画面。无候选提交的回合保留为预热／对时结果。
3. Apple TV 沿用 `47b00ab1…`，`F01-19B7` 是已有启动批次。亮屏后采独立 F/R/D、旧值归属、脱敏错误码和 `system_info`／`directory_shares` 的连接／首字节／总耗时，再开实体遥控／HDMI 四来源队列窗口。
4. iPhone 13 保留已通过的双脉冲与回 Auto 后 26 次 AX。剩余验同一活动 PGS cue 的 Off／恢复、授权外置 SRT 和 PX-15 四个真实来源的真实章节与配对可见首帧。收尾恢复普通启动。
