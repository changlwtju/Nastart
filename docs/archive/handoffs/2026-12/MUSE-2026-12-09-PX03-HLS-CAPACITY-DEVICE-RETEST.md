# 2026-12-09 PX-03 新签名包真机复验

接续 [吞吐入账与 Trace 关联修复](./GEMINI-2026-12-09-PX03-HLS-THROUGHPUT-AND-TRACE-LINKAGE.md)。时间为北京时间。结论：**降档与吞吐可观测性通过本窗；未触发自动升档，PX-03 不关闭。**

## 签装

- iPhone 13（iPhone14,5，iOS 16.3.1，USB，UDID `00008110-001E543122E0401E`）。HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加完整工作树。构建时跟踪差异 SHA-256 `3ac4efd31944a26353ec82f7ee8328049888317288a459924420fc4ba371e608`；未跟踪文件哈希清单的 SHA-256 `1bc9cbf49a6f163b4f9edd578f21b9acdf0839e2ee138ef354f549882ceb986b`。构建后未更改产品源码。
- arm64 Debug 构建成功，签名严格核验通过；现有描述文件覆盖设备，到期 `2026-12-14 10:29:16`。签名 ZIP `476827882b45e20b2fb7b4de12a4eb7a757eb3f58c8249db96b439d0f1b20566`，主程序 `34535cdc09b613f949d351ee0a3c957e2ecf4e6051655bf92658c74054f4f377`；ZIP 内主程序与送装主程序哈希一致。
- 11:36:34 保数据覆装成功，设备安装路径从 UUID `65AC7C1B-C3CE-4D0D-90E4-42189AC9DDC2` 变为 `/private/var/containers/Bundle/Application/1D7F36B7-EB90-49A2-8F01-976A2F1D786F/Nastart.app`。11:36:36 无参数启动。覆装前／安装后／普通启动后各 45 个偏好键，只有 `diagnostics.entries.v1` 按正常启动变化，其余 44 个键的值完全一致；整份 plist 非字节一致。

## 自动模式

以 Jellyfin 原生媒体资源库中的电视剧入口选《冰与火之歌S01》S1E1《凛冬将至》从头播放，未依赖人工搜索。仅在测试进程内用已有 DEBUG 开关限流（2.4 Mbps，配置窗口 45 秒）；不更改系统网络或真实服务配置。底层限流是测试进程的媒体交付控制，不是实测 ISP 带宽。20/12 Mbps 为协商档位上限，非实测码率。

| 时间 | 证据 |
| --- | --- |
| 11:37:36.315 | `70E5E366`（route `1CE25A3B`）原片，KSPlayer / directPlay / localRangeProxy |
| 11:37:53.712 | `debugThrottleStarted` |
| 11:38:18.195 → .392 | `automatic_downshift_requested`，持续缓冲；`playback_downshifted` 提案为 **20→12 Mbps**，旧 trace 仍有 42,305,199 bps 合格完成样本；新 trace `77A30E73`，`parentPlaybackTraceID=70E5E366`。本窗不是上轮 20→1 Mbps 的复现。 |
| 11:38:31.505 | `debugThrottleRestored`；跨撤限首段因该段曾经限流仍被排除。 |
| 11:38:33.310 | 新 trace 媒体段 `networkLoad`、`recorded(25585841bps)`，5,456,136 B / 1,705 ms。 |
| 11:38:33.866 → 34.324 | `replacement_committed`：`fromTraceID=70E5E366` / `toTraceID=77A30E73` / `parentTraceID=70E5E366`；候选缓冲 4.77 s。AVPlayer / localHLS / localRemux，首帧事件 PTS 35.501 s，另有实屏画面。 |
| 11:38:35.027 | 两容量首次有数值：`deliveryCapacity=4156625` / `predictiveDeliveryCapacity=25585841` bps。 |
| 11:41:10.197 | 撤限后约 159 s，HLS 播放时钟 191.006 s，容量仍有数值（60,900,366 / 51,501,661 bps）。全窗无 `automatic_upshift_requested`、`playback_upshifted` 或第二次提交；不存在第三条升档 trace。 |

撤限后该 trace 共 41 条 `networkLoad` 媒体段 `recorded`（4,598,104–5,819,728 B），无 `accumulated`；这批单段足够大，不能替代 1 Mbps 小段累计的真机复验。149 条巡检同时有数值。缓冲目标一直 `unknown`，107 条标为 `predictiveEligible=true`，其中 20 条前向缓冲低于 5 秒；同一批 eligible 巡检最长连续满足 5 秒约 **9.524 秒**，达不到 18 秒健康窗。源码中该状态会重置健康计时；这是与现场吻合的可见阻断条件，并非对每次拒绝的唯一归因，需进一步补门槛归因日志。

前后 Jellyfin 请求证据均为音轨 index 1、字幕 index 2，原片记录 AC3 / PGS 与引擎选择；HLS 无独立语种、字幕实际呈现与开启状态三端证据，升档未发生，不能宣称音轨／字幕保持全链已验或 120 秒防回荡已验。

## 固定档位与收尾

- 独立窗口正常出画（trace `4142D1C9`，原片直放）。在已显示音轨和字幕控制的播放页查找「清晰度」未找到，未能选中手动档；随后核对当前 Greenfield 的 KSPlayer / AVPlayer 两个 `SharedBuiltInPlayerView` 入口均传入 `qualityChange: nil`，共享 UI 以非 nil 为清晰度按钮显示条件。**自动路由恰好直放不等同于固定原画；现场固定档位受入口阻塞，未验。**
- 未发生升档，本窗无法验证真实波动下的 120 秒防回荡，也不把未反跳当通过。两窗均关闭测试进程并无参数启动；最终普通启动 PID 41458，临时注入从进程清除，WDA 8198 转发关闭。没有触碰 iPhone 18、修改 NAS/账号/端点或放宽证书与播控条件。
- 后续：对照实际 4–8 秒缓冲波形补 AVPlayer 健康窗归因，证明是瞬态段边界清零还是其它门槛，保持既定门槛与 120 秒限制；恢复真实 Greenfield 固定画质入口或提供受支持的真机验收路径；补同源 1 Mbps 累计正例、升档落地、各阶段音字幕实证与波动对照。TV 四来源队列/片尾/HDMI、隔离 SMB 现场边界与音频现场项不在本窗变更范围。
