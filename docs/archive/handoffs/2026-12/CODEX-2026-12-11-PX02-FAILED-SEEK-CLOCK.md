# PX-02 定位失败后的时钟与播放状态（2026-12-11）

PX-01 的同版 S01 双入口仍等可读片源。本轮推进 PX-02 的交互定位失败分支。旧代码在 FFmpeg 返回负值后也会把两个媒体时钟及解码丢帧边界推进到请求目标。移动端退出和续播会读取引擎时钟，因此失败请求可能把进度显示与保存位置带到未到达的目标。 [当前需求总账](../../../project/PLAYBACK_EXPERIENCE_PRIORITIES.md)

## 源码

- [MEPlayerItem.swift](../../../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/MEPlayer/MEPlayerItem.swift) 仅在当前定位成功时提交目标时钟并重置主时钟选择。失败保留实际时钟，清理已挂到解码队列的请求目标过滤，后续时钟由实际解码输出推进。
- [KSMEPlayer.swift](../../../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/MEPlayer/KSMEPlayer.swift) 在当前定位失败且仍处于 seeking 时恢复之前的播放或暂停状态。等候期间用户已改变状态时沿用最新选择。过期回调不能执行新的状态恢复。
- [GreenfieldKSPlayerRenderer.swift](../../../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift) 在移动控制层恢复引擎实际位置后结束该次失败的时钟恢复观测，恢复普通控件刷新。现有 seek、缓冲、认证、证书及换流预算沿用。

## 本地验证

[PlaybackNextCoreTests.swift](../../../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift) 通过内存 WAV 自定义只读输入走 KSPlayer 与 FFmpeg 实际定位。20 秒成功，随后分别在暂停与播放时令 160 秒的底层请求返回 -1。暂停分支仍在约 20 秒，两轮保留各自状态，恢复输入后 80 秒定位成功。第一轮夹具以零值返回文件终止，发生回调超时，调整为 FFmpeg EOF 后取得上述结果。夹具验证内部时钟与状态，真实大文件、目标画面、实声及书签仍由 Muse 核对。

空白 iPad A16／iOS 26.5 模拟器的 `PlaybackNextCoreTests` 519 项通过，前批全屏候选用例的 SwiftUI 状态发布警告仍可见。iOS／tvOS 通用 Release 无签名编译通过，源为 HEAD `9f6f095ceeb5` 加当前完整工作树。编译产物与原始结果保存在本机私有证据区。

| 目标 | 程序构建时间（北京） | 可执行文件 SHA-256 |
| --- | --- | --- |
| iOS | 12:46:52 | `a8d8d47a41c1ce0338d4fb0dffd1cf655442434304dc8fddbd9e50b6de883202` |
| tvOS | 12:47:56 | `99cff71e39c3cc395cc1d94d16c1859c802488db6cd306e75a96313a81b0c27f` |

## Muse 下一窗

1. 需要验证本轮源码时，为 iPhone 13／iPad 构建、验签并保数据覆装，正常启动。以已授权且可读的 S03 或 S19 实际 KSPlayer 原画路线，在同版本已知位置做播放中及暂停里的远距离跳转，记录实际目标秒数、同一 trace 的结果、目标新画面和声音。出现自然失败时，保留请求与引擎时钟、播放状态、正常退出后书签及随后一次成功定位的证据。真实输入或网络失败未出现时，保留失败分支真机待验。
2. 本轮补给 PX-02 的 S03／S19 独立窗口。PX-01 继续等待设备文件与 Jellyfin 都可读的同版 S01，并保留物理实声、冷缓存及备用路线。沿用 `daf6d687…` 的前台有缓冲恢复计数、原时长长暂停及早先 PX-12 双请求。
3. 真人点按和原生 VoiceOver、历史 `153E8DA4`、TV F/R/D 与实体遥控／HDMI、活动 PGS Off／恢复、真实 SRT 及 PX-15 各自分窗。保留完整工作树、设备数据、签名、证书、CarPlay 禁用、TV Release CloudKit 门槛及 iPhone 18 原端点与配对。
