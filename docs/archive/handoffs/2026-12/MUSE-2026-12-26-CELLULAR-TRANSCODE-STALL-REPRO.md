# Nastart 复现报告 — 蜂窝「正在准备转码流…」卡顿 vs 十几 MB/s 流畅（2026-12-26）

- 用户报告（iPhone 18 蜂窝）：图一 09:31《指环王1》00:02 显示「正在准备转码流…」，随后吞吐几 MB/s、偶尔几百 KB/s 甚至几十 KB/s、卡顿；图二 09:34 同片 02:43 速度 13.8 MB/s 流畅（仍有缓冲圈）。
- 复现：iPhone 13（iOS 16.3.1，域名+端口发夹 Wi-Fi 弱供给，Route=external），现装包与 07:31 装机记录一致（pid 71797 为该包进程；二进制 `65ce7754…`、174,076,656 字节、UUID `594354AD…`，本轮未重建未重装）。工作树 HEAD `840cbbfa`，dirty 开工 213 项，无 git 写操作、未删 SourcePackages、未动 Tailscale/路由器/NAS。单次正常鉴权窗：各 check auth_bad 均 []，诊断无 responseStatusCode=401/407，未输凭据、未用禁区样本。证据：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-26-cellular-transcode-stall/`（iphone13/repro*.log、repro8.json、diag-iphone13-all.txt 权限 600）。

## 结论先行

1. **「正在准备转码流…」不是一种播放模式，而是无供给的症状标签。** 代码 `PlaybackDownloadRateSampler.displayText/isPreparingTranscodeStream`（`LaunchpadPlaybackCore.swift:201-231`，文案 `player.status.preparing_transcode`）：仅当请求是服务端转码流（URL/扩展名为 m3u8，`MediaPlaybackRequest.isServerTranscodeStream`）且（未起播，或缓冲中且尚未观察到活跃播放/有待 seek）**且实测吞吐为 0/nil** 时才显示。只要有 >0 的实测吞吐，标签立刻换成速率。所以「提示时吞吐低、不提示时吞吐高」有一半是标签定义本身造成的必然相关；另一半是真实的供给差异（见下）。
2. **转码有两条触发路径，图一更像起播前协商，13 复现到的是播放中降档，两者供给形态相同。**
   - 起播前协商（`LaunchpadView.playbackRequest` 约 9950-10380 行 + `PlaybackRouteDecisionPolicy`，`PlaybackPlanningPolicy.swift:2080-2162`）：公网路线先看路线容量证据（`PlaybackRouteCapacityPolicy`，证据有效期 600 秒）对原画码率的判定 `originalVerdict`：源码率 ≤ 容量×1.5 试原画；容量是双边估计且明显不足（measuredInsufficient）或只有下限且源 > 下限×3（lowerBoundTooFar）则直接走服务端转码，起始档 `startupBitrate` = 阶梯中 ≤ min(天花板, 容量×0.5) 的最高档；**无容量证据时用网络类型保守默认：蜂窝 2 Mbps**（`PlaybackNetworkObserver`：cellular cap 12 Mbps（expensive）/16 Mbps，fallback 2,000,000；constrained 6/2.5 Mbps）。音频需转码、字幕烧录、大文件远程风险、直连路线不可用也会落到转码（`automaticFallbackReason`）。
   - 播放中降档（`GreenfieldVideoPlayerView` 约 400-760 行 + `adaptiveFallbackRequest`）：原画供给不足时反应式触发——空供给（body 停滞 ≥4 秒 / 低于需求且低储备 ≥3-6 秒）、持续重缓冲（连续 ≥8 秒或 30 秒内 ≥3 次起卡或 60 秒内累计 ≥12 秒）、预测供给低于源码率/储备耗尽。降档目标 `PlaybackAdaptiveBitratePolicy.target`（容量×0.5、蜂窝未知容量上限 4 Mbps）再经 Wi-Fi 保守修正 `conservativeWiFiRendition`（≤12 Mbps、预算容量×0.45）；蜂窝不走 Wi-Fi 保守修正，但受蜂窝 cap 与阶梯约束。强制转码请求带 `forcedServerReason=bitrateFallback`。
3. **同片同网络两次逻辑不同，是证据时序问题，不是随机。** 容量证据由三类样本拼成且 600 秒过期：原画持续交付（双边估计）、起播前测速探针（蜂窝 1 MB、Wi-Fi 4 MB，`measureMaximumBitrate`；蜂窝探针只算下限不算双边）、转码分段交付（只算下限）。探针在 TCP 慢启动/蜂窝抖动下可读低数倍；探针等待有上限、慢探针转后台不挡首帧，于是同一次起播可能在探针回来前用旧证据/无证据（→2 Mbps 转码）或探针回来后用新证据（→原画或高档）。上一次播放留下的原画交付证据若在 600 秒内且覆盖 75 Mbps×/1.5，则下一次直接原画；证据过期或上次是转码（只有下限、源 75 Mbps > 下限×3 时仍判 lowerBoundTooFar）则继续转码——**转码证据无法自证路线能跑原画，这是粘性的来源**。服务端转码缓存（已转分段）只影响供给速度，不影响选路判定本身（未证实服务端缓存跨会话保留时长）。
4. **转码供给只有几十 KB/s–几 MB/s，主因是服务端产出速率 + HLS 分段节奏，客户端整形是次因。** 转码档位本身封顶：蜂窝起始 2 Mbps（0.25 MB/s 媒体量）至 cap 12/16 Mbps（1.5/2 MB/s）；4 秒 TS 分段（`vlcPlaybackProfile` segmentLength=4、minSegments=1、H.264/AAC）逐段产出，NAS 对 4K HEVC HDR 源实时转码产出若慢于实时，分段到达间隔 >4 秒，1 秒采样窗的速率标签就在「段到达瞬间几 MB/s」与「段间 0/几十 KB/s」之间跳。客户端侧：转码走 AVPlayer + 本地 HLS 代理（`AuthenticatedMediaStreamProxy`，鉴权头注入/播放列表缓存/首段预热），Wi-Fi 转码储备目标被整形到 5 秒（`shapesWiFiRendition`→preferredForwardBufferDuration=5），蜂窝为 0（AVPlayer 自适应）；原画走 KSPlayer 本地 Range 代理 + 读包整形（`pacesPublicReadAhead` 仅公网 Wi-Fi 原画）。即转码时客户端不会也无法把吞吐拉到十几 MB/s——服务端没产出的分段下不下来。
5. **13.8 MB/s 基本可判定不是蜂窝转码稳态，而是原画直连（或转码已缓存分段的瞬时爆发）。** M-01 原画 128.8 GB / 3:48:18，源码率 75.22 Mbps ≈ 9.4 MB/s；13.8 MB/s = 110 Mbps，高于源平均码率（Range 预读/突发读包可短时超过），更远高于蜂窝转码 cap 12/16 Mbps。单帧 13.8 也可能是已缓存的 4 秒分段（12 Mbps 档一段约 6 MB）在 1 秒采样窗内下完的爆发；区分靠持续性：若十几 MB/s 持续数十秒且位置推进正常，必为直连；若只是偶发一帧后回落到 ≤2 MB/s/已缓冲，则是转码分段爆发。图二仍有缓冲圈与直连供给略低于/接近需求（75 Mbps 需求 vs 蜂窝供给波动）一致。**未证实**：两图是否同一会话（00:02→02:43、09:31→09:34，媒体推进 161 秒/墙钟约 180 秒，既可为同一会话卡顿中推进，也可为退出重进新协商）；若同一会话，中途自动升回原画的门槛极高（`upgradeTarget` 需容量证据 ≥ 源×1.35 ≈ 101 Mbps 且容量×0.5 > 当前档，转码分段下限证据给不出），更可能是转码分段供给恢复后的爆发读数；若退出重进，则是新协商走了直连。需 18 诊断（mode/playMethod/maxBitrate/negotiatedVideoBitrate）定案，本轮无 18 证据。

## iPhone 13 复现数值（发夹 Wi-Fi，非蜂窝；偏差见下）

### A. F-06《碟中谍6》自动续播（02:06:43 起，73.92 GB/147 分钟≈67 Mbps）
- 09:38:23 速度标签 7.4 / 7.7 / 10.1 MB/s（直连原画形态），09:40:11 位置 2:10:43、5.6 MB/s。无「准备转码流」。
- 附带发现：F-06 深段续播两次 App 退出到桌面（09:28 起播后约 09:33、09:42 起播后约 09:44，pid 71797→72161→72375），WDA 同期无响应数十秒。未定性（崩溃/Jetsam/探针 tap 误触均未证实），诊断 1000 条上限已滚动、旧启动事件不可见。建议单独立项查崩溃日志。

### B. M-01《指环王1》自动从头（01:40:18 断点→从头，75.22 Mbps）
- 09:48 采样位置 65→106（约 50 秒墙钟推进 41 媒体秒），速度 2.3–9.5 MB/s 后「已缓冲」。诊断：09:48:13 `automatic_downshift_requested reason=deliveryBelowSourceBitrate deliveryCapacity=46.3 Mbps runtimeDemand=32.7 Mbps bufferedAhead=2.77s`；替换清单准备 13.9 秒；09:48:42 降档提交，AVPlayer `indicatedBitrate=12000000`、`accessLogThroughputMbps=15.5`、`accessLogStalls=88`、`bufferAheadSeconds≈1.0`、`likelyToKeepUp=no`。

### C. M-01 续播长播（00:04:21 起，完整复现降档全过程）
| 时刻 | 位置 | 速度标签 | 说明 |
|---|---|---|---|
| 09:54:54–09:55:19 | 275→292 | 11.6 / 8.5 / 7.6 / 9.1 / 8.6 / 7.3 MB/s | 直连原画，推进慢于实时 |
| 09:54:58 | 约 279 | — | 诊断 `automatic_downshift_requested reason=sustainedRebuffering deliveryCapacity=72.3 Mbps runtimeDemand=85.7 Mbps bufferedAhead=0.29s`；直连 bytesRead 09:54:35→09:54:57 增 174 MB/22 秒 ≈7.9 MB/s=63 Mbps < 需求 75–86 Mbps，储备在 0–0.75 秒间锯齿 |
| 09:55:09–09:55:23 | 286→295 | — | 替换候选清单准备 9.7 秒；downloadedMediaSeconds 4.0（elapsed 18.8 秒）→8.0（20.9 秒），accessLogStalls 累计 49；09:55:23 降档提交 |
| 09:55:23 | 295 | **正在准备转码流…** | 提交瞬间新转码请求缓冲中且吞吐为 0，标签按定义出现 |
| 09:55:26–09:58:45 | 298→494 | 5.2 MB/s 后以「已缓冲」为主，爆发 71 KB/s–7.4 MB/s | 转码稳态：位置推进约 1.0× 实时，速率呈分段爆发/段间归零形态，与用户图一「几 MB/s、偶尔几百K/几十K」同形态（本机档位 12 Mbps 故爆发上限更高） |

- 三次降档（09:48/09:50/09:54）目标均为 12 Mbps（Wi-Fi 保守上限），requested→committed 24–29 秒，期间旧直连继续卡顿；提交后储备仅约 0.8–1.3 秒、likelyToKeepUp=no，转码供给仍贴着实时线。
- 手动切 2 Mbps/12 Mbps 档未完成：设置面板内清晰度区在滚动区深处，探针拖动未露出 `playback.qualityOption.*`（记 U）；自然降档已给出同路径证据，蜂窝 2 Mbps 起始档为代码推导、未真机实测。

## 方法偏差
- 13 在家 Wi-Fi 发夹（域名+端口）模拟弱供给，非真实蜂窝：网络类型为 wifi，cap/fallback/保守修正与蜂窝不同（本机降档 12 Mbps，蜂窝未知证据起始 2 Mbps、cap 12/16 Mbps）；未改路由器/NAS 限速。蜂窝专属路径（1 MB 探针下限、cellular VOD 首段预热 `prewarmVODPlaylist` 仅蜂窝从头、expensive cap）为代码核查结论，未真机验证。
- 速度标签为 1 秒采样窗瞬时值，AX 采样间隔约 3 秒且 HUD 隐藏时缺测；位置推进与诊断事件为同窗对照。
- 设置面板拖动 8 次（600,260→90）未露出清晰度区；音量原回读 6% 本轮未复读，记 U（未用面板竖拖手势测播放，拖动发生在设置面板打开时）。

## 断点副作用
- F-06：02:06:43 → 02:11:51。M-01：01:40:18 → 从头播放 → 00:08:18。iCloud 新增 Nastart-Diagnostics 15.txt（全时段导出）及覆盖 Nastart-Diagnostics.txt（33 条新启动导出）。13 结束停诊断页、Nastart 前台 pid 72375。

## 修复方向 / Codex 指令要点（不改代码，仅要点）
1. **选路证据**：蜂窝无证据起始 2 Mbps 过保守且转码下限证据形成粘性陷阱（源 > 下限×3 永远 lowerBoundTooFar）。考虑：蜂窝探针加大/多次取中位、探针未回时先试原画有界探索（explore 路径扩到蜂窝）、转码下限接近 cap 时触发原画试探、证据过期后首播并行探针+原画竞速（已有 originalRouteWarmup 可复用）。
2. **降档时延**：requested→committed 24–29 秒（清单准备约 10–14 秒 + 候选对齐），期间旧流继续卡。考虑：降档决策提前（储备锯齿 0–0.75 秒已可预测）、候选清单/首段预热前置、提交门槛放宽（candidateBufferAhead=0 仍等对齐）。
3. **转码供给**：12 Mbps 档提交后储备约 1 秒、likelyToKeepUp=no，服务端产出贴实时线。考虑：降档目标再降一档换供给余量（renditionShare 0.5 对转码产出速率无建模）、分段长度/预热段数、服务端转码速度诊断字段（首段产出耗时、段到达间隔）入诊断。
4. **升档**：转码后升回原画需容量 ≥ 源×1.35，下限证据永不满足——同会话内基本不可逆。考虑：转码稳态后周期性原画探针/影子 Range 测速给升档证据，或明确产品语义为会话级粘性并在 UI 明示当前模式（自动·转码/直连徽标已有，速度标签旁可加档位）。
5. **标签语义**：速度标签在转码段间归零显示「已缓冲」、起播零吞吐显示「准备转码流」，用户易误读为模式切换。考虑：标签加模式/档位后缀（如「转码 12 Mbps · 已缓冲」），或速率改滑动窗平均。
6. **附带**：F-06 深段续播两次退出 App 单独立项（崩溃日志/内存），与本问题分开。

## 未证实项
- 18 两图是否同一会话、图二是否直连（需 18 诊断 mode/maxBitrate 定案）；服务端转码缓存跨会话保留与产出速率上限（无服务端日志）；蜂窝 2 Mbps 起始档真机形态；手动档位切换对照；F-06 退出根因；13 音量回读。
