# iPad PX-12 真机分项与快连点取证（2026-12-10）

## 已有真机证据

iPad A16、iPadOS 26.6，Debug `ec9848f6…`，安装 UUID `B1559510-178E-4C03-A27A-D0394E657450`。18:33:19 保数据覆装，18:33:20 普通启动。测试结束恢复普通启动。 [Muse 回执及完整包身份](./MUSE-2026-12-10-IPAD-AVPLAYER-BUFFERED-SEEK-DEVICE-RETEST.md)

| 真机窗口 | 结果 | 仍需证据 |
| --- | --- | --- |
| 《国王大道》1×，`1FAC396A → 54338AAD` | 实际请求点 242.1 s，固定 12 Mbps 提交，AVPlayer/localHLS 有真实画面与进度。首次 seek=true，未发第二次 seek。 | 历史失败 `153E8DA4` 附近的独立同段对时窗口。 |
| 同片 1.25×＋锁横屏，`94645874 → 771778F5` | 实际请求点 247.1 s，固定 12 Mbps 提交，AVPlayer/localHLS 有真实画面与 1.250 时钟推进。首次 seek=true，未发第二次 seek。 | 实际请求点相差 5.0 s，也有别于历史约 03:53。第二次 seek 路径在此窗未执行。 |
| 控制栏与选集 | 固定档落地后坐标唤显、AX 显隐值和选集入口有回执。 | 手持中央单击与独立 VoiceOver 激活。 |
| 同季再跨季 | S01E03 `A5C7ADC6`、S02E01 `8A6E7C49` 实际出画，均保留 12 Mbps／1.250 并从新集 0 s 提交。 | 横屏画面已见，设置页的「锁定横屏」选中值需在换集后独立核实。 |
| 快连点 | 18:40:28.935 提交 S02E02 选择，1.205 s 后尝试重开。S02E03 未成为可点目标。S02E02 按单请求提交 `89D96706`。 | 双请求重叠尚未构成，最后目标唯一提交仍待真机验收。 |

## 源码与取证

- 控制器选集行提交后会收起面板。重开时列表会滚到当前在播集，第二目标需按最新面板与视口定位。单个 `playback_preparing` 只证明已开始准备该集，无法观测仍在协调器等待的第二目标。 [选集面板](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)
- Debug 记录 `episode_selection_submitted` 的季集号、`disposition`、`attemptID`、提交前的 `inFlightAttemptID` 和单调时钟。`episode_attempt_finished` 记录单次尝试的终态、后继 ID 与来源／落地 trace。只记格式化季集号和本地尝试编号。对时、40 秒预算、提交门槛和协调器行为沿用原实现。 [协调器调用处](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)
- 「更多播放控制」的方向选项暴露当前选中 trait。`playback.orientation.landscape` 直接对应「锁定横屏」，可与 `automatic` 和 `portrait` 对照。此值与设置页高亮同源，也与实屏方向证据各自记录。 [方向设置](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)

## 离线验证

- 新建空白 iPad A16 模拟器（iOS 26.5 / 23F77），`PlaybackNextCoreTests` 517 项全部通过。Xcode 27.2 的 iOS 通用 Release 构建通过。关闭签名的主程序时间 18:50:33，SHA-256 `aab68fce12623406ad55a7dbd7bd0e629e903ef3be82112ec46320fe09652a39`。
- 本机回环 HLS 使用合成三集，通过实际播放器的选集面板点选、重开并点第二目标。首候选加载在测试中受控延后。S02E02 的尝试 1 进入后 0.698 s，S02E03 以 `replaces` 指向仍在途的尝试 1。日志证实尝试 1 `abandoned`、尝试 2 `committed`，只有 S02E03 的 trace 落地。换集前后都从设置页读到 `playback.orientation.landscape` 为选中。该模拟窗验证产品 UI、协调器与取证链，真实 Jellyfin 的重叠请求和 VoiceOver 保留真机待验。
- XCTest、脱敏尝试日志和编译产物保存在本机私有目录 `~/Library/Logs/nastart-px12-episode.6tsOfl`。临时回环测试入口和 UI 测试源码已从工作树移除。

## Muse 现场续验

1. 用完整工作树构建新签 Debug，按设备身份、构建输入、包及主程序 SHA-256 现场核对后保数据覆盖 iPad。普通启动。维持证书策略、CarPlay 禁用、TV Release CloudKit 门槛、iPhone 18 原 DSM 域名和端口及现有配对。
2. 固定 12 Mbps 的 AVPlayer/localHLS 真实落地后，分别取真人中央单击和原生 VoiceOver 激活，均从自动隐藏状态开始。记录截图、按钮值、选集入口和同 trace `controls_toggle` 的 `input=touch`／`accessibility`。在已确认换集后的设置页核 `playback.orientation.landscape` 的选中状态，配同窗 12 Mbps／1.250 遥测及实际在播集。
3. 聚焦快连点时先核 S02E01 正在播放，预看重开面板的滚动落点，找两条不同且在视口内可点的候选，优先 S02E02 和 S02E03。从同一在播集选第一目标，在第一尝试完成前重开并完成第二选择。有效窗口需 `start` 先入、另一目标 `replaces` 的 `inFlightAttemptID` 指向前者，且第二请求的单调时钟早于首尝试结束。随后核第一尝试 `abandoned`、最后目标 `committed`，从同一来源 trace 只有最终目标落地，实屏和「在播」一致。若第二目标仍不可点或只得到一个请求，保留当前树、视口和时序，维持待验；可另开一个起点和两条目标均已确认可见的窗口。
4. 如需关闭 `153E8DA4` 历史对时复验，独立做同片近原窗口的两轮。以约 232.8 s 的旧暖机起点定位，记录两次 `quality_switch_requested.positionSeconds` 和差值，再对照首次回调、连续前向加载、帧 PTS、候选／原流时钟、是否发第二次 seek 与实际提交。仅用预览画面的时间不足以证明选档请求发生在同一时刻。 [原失败与门槛](./CODEX-2026-12-10-IPAD-AVPLAYER-BUFFERED-SEEK.md)
5. Apple TV 沿用 `47b00ab1…`，等亮屏独立采 F/R/D、旧值、脱敏错误码、核心端点分段耗时，再开实体遥控／HDMI 四来源队列窗口。iPhone 13 已完成双脉冲和 26 次 AX，保留活动 PGS 同 cue Off／恢复、真实外置 SRT 和 PX-15 四真实来源章节／配对首帧。
