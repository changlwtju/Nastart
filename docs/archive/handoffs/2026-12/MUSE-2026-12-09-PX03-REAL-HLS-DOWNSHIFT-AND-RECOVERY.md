# PX-03 iPhone 13：真机 HLS 降档落地，恢复后未发起升档

日期：2026-12-09，北京时间。沿用 [部署回执](MUSE-2026-12-09-TV-VIDEO-QUEUE-PX03-SMB-DEVICE-DEPLOYMENT.md) 已装包，无重编、重签或覆盖。现场复核 iPhone 13、iPad A16 及 Apple TV App 路径均与回执一致；iPhone 13 签名包与程序哈希再次匹配。iPhone 18 未操作。

- iPhone 13：iPhone14,5 / iOS 16.3.1 / USB；主程序 SHA-256 `a1a43a65bcecc1d41536a0cda78ef01c8b8a213921607551f6a25c002002cd02`；描述文件有效至 12-14 10:29:16。Apple TV 沿用 `7078b07e…`。
- 定位：XCTest 对聚焦搜索框单独传值后仍读到占位文案。改用 **Jellyfin → 媒体资源库 → 电视剧 →《冰与火之歌S01》→ S1E1《凛冬将至》**，核实详情后从头播放，本次无人工选片。
- 诊断仅限 iPhone 13 Nastart 进程：2.4 Mbps，首媒体数据后 10 秒生效，持续 45 秒；不更改 Wi-Fi、路由器、服务器、证书策略或播控设置。测试结束退出限速进程，普通无参数启动成功；USB WDA 转发与采集已关闭。

| 时间 | 实测事件 |
| --- | --- |
| 09:22:28.808–09:22:29.845 | 原片 KSPlayer / directPlay / localRangeProxy，追踪 `584710D5`，路由 `66348816`；播放器内部首帧计时 1306 ms，另有实屏帧。 |
| 09:22:39.272 | `debugThrottleStarted`：2.4 Mbps。 |
| 09:23:11.696–09:23:11.851 | 原路请求降档，原因为持续缓冲，近期实测吞吐 2,199,136 bps；服务端协商 HLS 的配置上限 20 → 1 Mbps，新追踪 `7311D7F3`，路由 `5079FA03`，localHLS。配置上限不是实测媒体码率。 |
| 09:23:15.908–09:23:16.499 | 旧路记录 replacement_committed；约 34 秒位置，新路记录首帧。后续 AVPlayer 的时钟推进并有实屏。 |
| 09:23:25.527 | `debugThrottleRestored`，实际观察到撤限。不是实测恢复后吞吐的替代。 |
| 至 09:24:50.484 | 撤限后约 85 秒，HLS 仍在播，位置 127.5 秒、提前缓冲约 8 秒、无当次缓冲，cooldownAllowsPrediction/predictiveEligible 已为 true；deliveryCapacity 和 predictiveDeliveryCapacity 仍是 unknown。未见 automatic_upshift_requested、playback_upshifted 或 playback_upshift_failed。 |

原片与降档流的 playbackTraceID **确实不同**，以上通过事件先后、替换提交与约 34 秒的新首帧关联；不声称单 trace。原片日志看见音轨 1、字幕请求 2，降档申请显示 PGS；没有 HLS 之后对用户实际选轨的等价证明。固定画质、防来回跳档及成功升档后的音字幕保持均未验。

**下一步**：核查 AVPlayer / localHLS 媒体响应是否在新 trace 上把真实网络传输样本写入 PlaybackRecentThroughputStore，以及样本有效期、是否误用了缓存或清单流量；记录有效吞吐与健康窗状态，不要为让测试变绿而放宽升档门槛。补充跨路由关联 ID 或明确父子关系，再做固定画质和波动对照。

Apple TV 仍报告外接 TVOut 背光关闭，没有实体遥控及 HDMI 音画证据；四来源队列未判定。SMB 仍仅沿用 loopback 7/7，无独立能验证真实重解析点的隔离服务证据。独立近距实声、Navidrome 双向测试星标及四首一图负对照未验。本窗无生产 NAS 写入或配置修改。

### 原始传输指标补证（同一窗，未重跑）

撤限后，新 trace `7311D7F3` 在已交付脱敏日志中有 21 条上游请求发出、21 条 HTTP 200 响应记录；81 次预测决策全部没有吞吐或运行时需求估算，其中 37 次 `predictiveEligible=true`。最后一条响应距最后一条决策不足 1 秒，故不宜优先拉长现场等待或假设全部事件绑在旧 trace。

另查同一时间窗原始 `proxy_transfer_finished / urlSessionTaskMetrics`（该事件不在已交付节录名单），22 个不同传输记录都已进入新 trace、标明 `hlsRole=segment`、HTTP 200、`callbackAfterClientFinish=false`、`proxyBackpressureMs=0`。上游 body 实际回调累计 **498,952–584,492 字节/段**，fetch 到 response-end **96–185 ms/段**，22 段皆如此。这里的 22 条是完成指标，口径不同于撤限后发起或收到响应头的 21 条，不按时间窗强行一一配对。

当前 `PlaybackRecentThroughputStore.record` 单次要求至少 **1,048,576 字节且 250 ms**。这些分段计数和计时均低于门槛，是比 trace 标记错误或等候不足更直接的解释；还没有 record 入口的拒绝原因日志，不能断言没有其他拦截。旧原流 `584710D5` 的 `completedTransfer` 则给过 2,199,136 bps，适合做正对照，不应复用为恢复后指标。

请先加定向夹具覆盖 0.5 MB / 100–185 ms 的成功分段与有效更长样本，验证传输类型、同 trace、实际字节和有效时间，再定 HLS 专属的证据收集方式（例如在确有连续上游传输时合并多段，或使用独立受控探测）。不得把空闲间隔、清单、缓存、loopback、失败或旧路样本混入，也不要全局放宽阈值。单独验证升档请求和实际切换落地。
