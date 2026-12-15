# 2026-12-09 PX-03 固定档、缓冲释放与升档真机复验

接续 [逐门槛诊断、缓冲释放与清晰度恢复](./GEMINI-2026-12-09-PX03-GATE-DIAGNOSTICS-BUFFER-RELEASE-AND-QUALITY-UI.md) 与 [前窗真机回执](./MUSE-2026-12-09-PX03-HLS-CAPACITY-DEVICE-RETEST.md)。所列时刻为北京时间。

## 设备与包

- iPhone 13，iPhone14,5／iOS 16.3.1／USB，UDID `00008110-001E543122E0401E`。完整工作树基于 HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093`，跟踪改动快照 SHA-256 `84a9940cdaa01bbecdf82c500b9dd059cb77af2de393273495821d8add4c131a`，未跟踪文件哈希清单 SHA-256 `6ae23929c04c8187c0e2186df9aac057b8917c9d5902d83cd92a488a049bd468`，无回退、清理或源码改动。
- arm64 Debug 15:42:58 至 15:43:28 编译成功，严格签名校验与 ZIP 内主程序对照成功；现有 iOS 描述文件覆盖目标，至 2026-12-14 10:29:16。
- 主程序 SHA-256 `33a6a083699e65f247d630a828fa174b56575986d0d95dd6f636ba11efee463e`；签名 ZIP SHA-256 `7095303fa64664e8feb82ff8e4f8acdc2024cb7b09b26db8c994cfd74a244425`。
- 15:43:57 保数据覆盖安装，设备路径从 `1D7F36B7-EB90-49A2-8F01-976A2F1D786F` 切换至 `/private/var/containers/Bundle/Application/AAFAC735-CC7D-4ED4-80B7-C188BDEDF869/Nastart.app`；15:43:58 无参数普通启动。安装前、安装后和普通启动后各 45 个偏好键；44 个非诊断键的值一致，只有 `diagnostics.entries.v1` 变化，不称整份 plist 字节一致。
- 只操作 iPhone 13；iPhone 18、iPad、Apple TV 保持既有状态。沿用授权的 Jellyfin 原生库，不更改 NAS、账号、证书、网络配置或播控门槛。

## A：菜单、手动切换与字幕复现

- KSPlayer 和 AVPlayer 播放控制栏均可进入 `playback.qualityMenu`。12 Mbps 网格被菜单滚动视图遮挡时，第一次坐标点按未提交；使用 XCTest `playback.qualityOption.12000000` 的元素点击后，15:46:00.217 收到 `quality_switch_requested`。
- 15:46:38.584 提交 `7EF9D045 → F6906462`（`auto → 12000000`，`parentTraceID=7EF9D045`），15:46:38.585 收到 `quality_switch_ready`，AVPlayer 15:46:39.794 首帧信号。该固定档提交已晚于此窗口撤限。
- 15:46:48.178 请求原画，15:46:54.208 提交 `F6906462 → AC623299`（`12000000 → original`，`parentTraceID=F6906462`）并记录 `quality_switch_ready`，15:46:54.256 KSPlayer 首帧信号且时钟推进。切回自动的后续 WDA 调用超时；不是播放器停播证据。
- **字幕保持失败**：切换前曲目菜单选中中文 PGS `2`，起播原片请求同为 `subtitleStreamIndex=2`。期间没有选择「关闭字幕」，两个手动切档的 Jellyfin 请求却都变为 `subtitleStreamIndex=none`。音轨请求仍为 `1`；UI 初始显示 English / Dolby Digital。代码只读发现 `qualityCallback` 收到带菜单选择的 `runtimeStateForSourceChange()`，但提交时只传其 orientation；后续 `prepareSourceChange` 重采 engine state。请追踪 source ID、ordinal 及 explicit Off，不能用引擎尚无字幕代替用户关闭。

## B：自动降档、缓冲释放、恢复原画

同片从头开播为 Auto，DEBUG 媒体交付限幅 2.4 Mbps（非系统网络配置；20/12 Mbps 指协商档位上限）。本窗从原片字幕关闭开始，不与 A 的中文 PGS 保持失败混淆。

| 时间 | 观测 |
| --- | --- |
| 15:48:40.336 | 原片首帧信号 `DA4D6C7A`，KSPlayer / directPlay / localRangeProxy |
| 15:48:55.651 | `debugThrottleStarted` |
| 15:49:20.920 → 21.061 | `automatic_downshift_requested`，持续缓冲；`playback_downshifted` 选 20→12 Mbps，`DEE0ADD4` 的 `parentPlaybackTraceID=DA4D6C7A` |
| 15:49:30.303 | 提交 `DA4D6C7A → DEE0ADD4`，`parentTraceID=DA4D6C7A`；AVPlayer / localHLS / localRemux，候选预热余量 0.716 秒 |
| 15:49:30.312 → 31.440 | `afterForwardBuffer=3.0`；`afterResume` 的 timeControl=waiting。接手后第一条巡检已经 `preferredForwardBufferSeconds=0.0`；此时短暂缓冲余量 0.207 秒，不能算始终 ≥5 秒。 |
| 15:49:34.810 → 36.624 | 撤限。两容量有数值（3,530,937 / 44,345,985 bps），前向缓冲 10.3466 s；`loadedRangeCount=1`，`nextRangeGapSeconds=none`。 |
| 15:50:21.890 | 冷却结束后 `sustainingHealthWindow`，缓冲 53.0883 s；未单独见到 `dwellNotMet`，此前可见 `recentStallObserved`、`eligibleFalse` / 外层 `cooldownAllowsPrediction=false`。 |
| 15:50:40.902 → 41.061 | `triggered`，健康窗 19.0 s，前向缓冲 50.0997 s，预测容量 62,898,343 bps；随后 `automatic_upshift_requested` 与 `playback_upshifted`，`A4168DCB` 的 `parentPlaybackTraceID=DEE0ADD4`。 |
| 15:50:49.130 | 提交 `DEE0ADD4 → A4168DCB`（`parentTraceID=DEE0ADD4`），回原画时偏好仍在 `auto`，不是手动原画。 |

12 Mbps 的真机媒体段入账为 `recorded`，不是 1 Mbps 小片的 `accumulated → recorded`。B 只用既有单次 DEBUG 脉冲，未发生恢复原画后的第二轮短脉冲＋回落，不能据此关闭 C 的 120 秒防回荡。

- B 三阶段均有实屏画面；复原画截图显示时钟 02:19 继续播放，KSPlayer 的同 trace 巡检持续推进。三阶段播放控制栏均显示 English / Dolby Digital，字幕面板均显示「关闭字幕」已选择；能证明显式 Off 本窗保持，不证明启用字幕、实听语种或 A 的 PGS 问题已解决。

- 撤限后 HLS trace 有 30 条 `networkLoad` 媒体段 `recorded`（4,598,104–5,819,728 B）；例如 15:49:35.857 的 5,456,136 B／984 ms 记录 44,345,985 bps。健康窗 19 条有效巡检无低于 5 秒，`upshiftReserveResetCount=0`；A/B 的完整脱敏 1 Hz 与传输证据均另存。

## A 补窗：先落地固定 12 Mbps，再限流

- `2937281C → 91C41C5C` 于 15:53:16.478 提交，`quality_switch_ready` 同时出现；15:53:38.189 开始限流，15:54:08.279 撤限。在此约 30.09 秒内，固定档保持 `91C41C5C`，无自动升／降档请求及自动切换。限流中的段报 `rejected(debugThrottleActive)`；AVPlayer 播放时钟继续推进，本结论限于本窗，非严重缓冲下的全覆盖。
- 真机还见固定 12 Mbps 的 `networkLoad` 小段 62,471 B／330 ms，`accumulated(segments=1,bytes=62471,activeMs=330)`。下一段 6,740,364 B 已单段达标，源码会清除该 trace 小段桶，所以其 `recorded(85363736bps)` 不是复合累计完成的证明；1 Mbps 小段累计完整链仍待验。

- 补窗 15:54:35.458 提交 `91C41C5C → 9BDD53B4`（固定 12 Mbps → 原画），`quality_switch_ready` 同时出现，KSPlayer 时钟继续推进。原画接手后的 AX / WDA 查询再次超时，未取得同一播放会话「原画 → 自动」的提交回执；B 是另一次从默认自动入口起播，不能替代这项。

## 收尾与未关闭项

15:55:46 已退出所有测试播放进程、去除 DEBUG 注入并无参数普通启动（PID 41757），WDA 本轮 8198 转发已关闭。尝试恢复该剧原选 PGS 的操作同样遇原画交接后的 WDA 查询超时，未确认恢复，不写偏好文件绕过。没有变动 iPhone 18 或其他终端。固定档入口、固定档短脉冲隔离、自动恢复原画均有真机证据；启用字幕保持、同会话原画→自动、1 Mbps 累计入账全链和再次回落后的 120 秒防回荡仍不关闭。
