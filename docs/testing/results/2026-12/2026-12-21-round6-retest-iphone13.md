# 2026-12-21 第 6 轮修正复测报告（iPhone 13，`d6af0c46…`）

## 1. 实测环境与安装包核对

| 项目 | 值 |
| --- | --- |
| 目标设备 | `iPhone 13`（UDID `00008110-001E543122E0401E`，iOS `16.3.1`，WDA `8168`） |
| 实测安装包 SHA-256 | **`d6af0c46cd2c35a0941dcd101e4e43aaf5e62afe9a60af2e77aed394415c578c`**（`164 MB`，`Dec 21 19:53`） |
| 对照旧包 SHA-256 | `1672d8e318152e0090ad9423b34eafa475cf224709a9057a3b9ae6259071bdf0`（Round 6 基线） |
| 蜂窝收尾 | 测完自动结束 App 并恢复 `CU_2Cmr` Wi-Fi；`r6r_99_wifi_restored.png` 已核实 **蓝色对勾 + 右上角状态栏满格 Wi-Fi 图标** |
| 禁区与脱敏 | 未使用 `video/downloads/interesting`；未退出 Tailscale；未修改代码；未输出域名、凭据、`sid`、完整 URL 或敏感路径 |
| 原始日志（仓库外） | `~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-round6-retest/` |

## 2. 逐项验收结论总表

| 复测项 | 结论 | `traceID` | 关键指标 / 与基线对照 | 备注 |
| --- | --- | --- | --- | --- |
| **1a. `player.dsmFile` `[杀死比尔] -> BDMV -> STREAM -> 00001.m2ts`（Wi-Fi）** | **BLOCKED（环境阻塞）** | — | 未采到 | `iPhone 13` 当前 Wi-Fi IP 被群晖 DSM 自动封锁（提示：`这台设备的 IP 已被 DSM 封锁。请在 DSM 的“控制面板 → 安全性 → 账户 → 自动封锁”中解除后重试。`）；未擅自重试登录或修改 NAS 配置 |
| **1b. `player.dsmFile` `MI7 49 GB MKV`（Wi-Fi）** | **BLOCKED（环境阻塞）** | — | 未采到 | 同上，需解除 DSM IP 自动封锁后补跑 |
| **1c. Jellyfin《指环王1》Wi-Fi 对照 + 纯自动画质 UI + `seek15`** | **PASS（UI 与标识）** / 注：本轮走转码 | `EA5C0EBF` | `route=transcode`、`engine=AVPlayer`、`playbackInfoMs=152ms`、`t1-t0=298ms`、`hls_master=729ms`、`hls_playlist=826ms`、`hls_segment=6607ms`、`t3-t2=4717ms`、`t3-t0=11622ms`、`stallCount=2`；`AVPlayer` 未输出 `displayFPS`/`droppedVideoFrames` | `r6r_lotr1_hud.png` 确认 **无手动清晰度切换按钮**；**`playback.seek.forward15=True`、`playback.seek.backward15=True`** |
| **2. WebDAV 4G《杀死比尔》（31.61 GB H264+LPCM M2TS）续播首帧** | **PASS（`t0` 断点上报修复）**<br>⚠️ **FAIL/WARN（首帧慢与 `windowBytes=0` 仍在）** | `0BB5AC79` | `isResume=yes`、**`plannedStartSeconds=51.525`**（旧包 `29D8A2D1` 误报 `0.000`）；首帧落点 **`positionSeconds=51.640`**；`t1-t0=53ms`、`t2-t1=3247ms`、`t3-t2=19808ms`、`t3-t0=23107ms`（旧包 `16512ms`）；**`windowBytes=0 / transferEnd` 出现 6 次**（旧包 3 次）；`displayFPS` 前 13 次 `0.0`，随后 `2.5 → 22.1 → 20.7 → 17.3`；`dropped=8`、`maxBuf=5.63s`、`stall=1`、`bytesRead=23.9 MB`、`audioBitrate=4614400` | `t0` 已准确反映真实断点秒数；但 M2TS 续播 `t2→t3` 反复出现空窗关闭/重连导致首帧仍需 `19.8s` |
| **3. DSM 方括号/中文目录列表最小回归** | **BLOCKED（环境阻塞）** | — | 未采到 | 同 1a/1b，受 DSM IP 自动封锁影响 |

## 3. 新旧包对比（WebDAV 4G《杀死比尔》续播）

| 指标 | 旧包 `1672d8e3…`（`29D8A2D1`） | 新包 `d6af0c46…`（`0BB5AC79`） | 变化说明 |
| --- | --- | --- | --- |
| `isResume` | `yes` | `yes` | — |
| `plannedStartSeconds` | `0.000`（错误） | **`51.525`**（真实断点） | **已修复** |
| 首帧落点 `positionSeconds` | `41.669` | `51.640` | 与 `plannedStartSeconds` 吻合 |
| `t1 - t0` | `54ms` | `53ms` | 持平 |
| `t2 - t1` | `2768ms` | `3247ms` | 4G 波动 |
| `t3 - t2` | `13691ms` | **`19808ms`** | 仍偏慢（主要耗时段） |
| `t3 - t0` | `16512ms` | **`23107ms`** | 仍偏慢 |
| `windowBytes=0 / transferEnd` 次数 | `3` | **`6`** | 未消除 |
| `droppedVideoFrames` | `38` | `8` | 本轮采样时长内丢帧更少 |
| `displayFPS` 稳态 | `1.6–18.7`（末值 `12.5`） | `2.5 → 22.1 → 20.7 → 17.3` | 出画后回升更快，但前 13 次采样为 `0.0` |

## 4. 脱敏关键日志摘录

```text
# WebDAV 4G Kill Bill resume (0BB5AC79) — t0 fix verified, t3-t2 slow + 6x windowBytes=0
Dec 21 20:07:10.980292 Nastart[62830] <Notice>: [2026-12-21 20:07:10] INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=unknown, container=m2ts, entrySource=network.file.play, isResume=yes, networkType=cellular, plannedStartSeconds=51.525, playbackTraceID=0BB5AC79, stage=t0_play_tap, traceID=0BB5AC79
Dec 21 20:07:11.095907 Nastart[62830] <Notice>: [2026-12-21 20:07:11] INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=0BB5AC79, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=53, traceID=0BB5AC79, viaLocalProxy=yes
Dec 21 20:07:14.360787 Nastart[62830] <Notice>: [2026-12-21 20:07:14] INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=206, playbackTraceID=0BB5AC79, responseKind=direct_range_206, stage=t2_first_byte, t2MinusT1Ms=3247, traceID=0BB5AC79
Dec 21 20:07:32.795925 Nastart[62830] <Notice>: [2026-12-21 20:07:32] INFO 媒体播放 - diagnostics.playback.next.video_decoder_selected | engine=KSPlayer, mode=ffmpegVideoToolboxEligible, planID=734FD632, playbackTraceID=0BB5AC79, routeID=8FE7CB2F
Dec 21 20:07:34.094038 Nastart[62830] <Notice>: [2026-12-21 20:07:34] INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, playbackTraceID=0BB5AC79, positionSeconds=51.640, stage=t3_first_frame, t2ReferenceKind=direct_range_206, t3MinusT0Ms=23107, t3MinusT2Ms=19808, traceID=0BB5AC79

# 6x windowBytes=0 / windowClosedBy=transferEnd during t2 -> t3 (20:07:18–20:07:32)
Dec 21 20:07:18.372963 ... chunks=0, consumerWaitMs=662, deliveredOffsets=none, dominantWait=unattributed, pendingWait=consumer, pendingWaitMs=662
Dec 21 20:07:26.611608 ... chunks=0, consumerWaitMs=303, deliveredOffsets=none, dominantWait=unattributed, pendingWait=consumer, pendingWaitMs=303
Dec 21 20:07:27.992058 ... chunks=0, consumerWaitMs=630, deliveredOffsets=none, dominantWait=unattributed, pendingWait=consumer, pendingWaitMs=630
Dec 21 20:07:28.791904 ... chunks=0, consumerWaitMs=0, deliveredOffsets=none, dominantWait=reader, maxReaderWaitMs=733
Dec 21 20:07:31.898657 ... chunks=0, consumerWaitMs=0, deliveredOffsets=none, dominantWait=reader, maxReaderWaitMs=717
Dec 21 20:07:32.209290 ... chunks=0, consumerWaitMs=321, deliveredOffsets=none, dominantWait=unattributed, pendingWait=consumer, pendingWaitMs=321

# Jellyfin LOTR1 Wi-Fi control (EA5C0EBF)
Dec 21 20:06:03.082741 ... t0_play_tap | bitrate=75218094, container=mkv, entrySource=jellyfin.detail.restart, isResume=no, networkType=wifi, plannedStartSeconds=0.000, traceID=EA5C0EBF
Dec 21 20:06:03.363583 ... t1_media_url_ready | playbackInfoMs=152, route=transcode, t1MinusT0Ms=298, traceID=EA5C0EBF, viaLocalProxy=yes
Dec 21 20:06:09.939862 ... t2_first_byte | httpStatus=200, responseKind=hls_segment, t2MinusT1Ms=6607, traceID=EA5C0EBF
Dec 21 20:06:14.661687 ... t3_first_frame | engine=AVPlayer, positionSeconds=0.501, t2ReferenceKind=hls_segment, t3MinusT0Ms=11622, t3MinusT2Ms=4717, traceID=EA5C0EBF
```

## 5. 后续建议
1. **环境解除后补跑 DSM 两项**：请在群晖 DSM「控制面板 → 安全性 → 账户 → 自动封锁」解除 `iPhone 13` 当前 Wi-Fi IP 后，再补跑 `player.dsmFile` 的 `00001.m2ts`、`MI7 49 GB MKV` 与方括号目录回归。
2. **代码侧下一优先级**：`t0` 断点打点已准确，下一步可直接针对 **WebDAV 4G M2TS 续播 `t2→t3` 之间 6 次 `windowBytes=0 / transferEnd`（`t3-t2=19.8s`）** 排查兼容传输代理的 Range 跳转与窗口关闭/重连机制。
