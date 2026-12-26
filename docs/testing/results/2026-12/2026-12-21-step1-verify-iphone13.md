# 2026-12-21「第 1 步：最小确定性修正」真机复测报告（iPhone 13）

## 1. 实测包与设备身份核对

| 项目 | 值 |
| --- | --- |
| 目标设备 | `iPhone 13`（UDID `00008110-001E543122E0401E`，iOS `16.3.1`，WDA `8168` 就绪） |
| 实测新包 SHA-256 | `6322f4926fa3a6aa3e84b125b9775f060755c212bc381a01f9e1a512c5100ba6`（`171,786,336` bytes，精确匹配） |
| 基线包 SHA-256 | `5a156bcbe7c64b4bfc3b983103771a2d4d26bc3409c18b65fd754943dff40fe6` |
| 涉及设备范围 | 仅 `iPhone 13`（不涉及 `iPhone 18 Pro Max`） |
| 蜂窝收尾状态 | 已停流并恢复 `CU_2Cmr` Wi-Fi，经系统设置蓝勾及状态栏 Wi-Fi 图标核验完成 |
| 证据目录（仓库外） | `~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-step1-verify/` |

## 2. 三组样本复测汇总与基线/竞品对比表（单位 `ms`）

| 场景 | 结论 | `traceID` | 路线 / 引擎 | `t1 - t0` | `t2` / `t2 - t1` | `t3 - t2` (`t2ReferenceKind`) | `t3 - t0` | `bitrateFallback` | `stallCount` | 对比基线 / 竞品 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **《指环王1》Wi-Fi `00:00`** | **PASS** | `9E371762` | `direct` / `KSPlayer` | `268` | `direct_range_206` (`206`): `649` | `803` (`direct_range_206`) | **`1720`** | **否（0 次）** | **`0`**（30s `bufferedAhead=14.375s`） | 基线 `C69DE973` `2100 ms` 后于 `4.084s` 误切转码 `CB2A662C`（`hls_segment=14342 ms`）；**新包已彻底修复** |
| **《碟中谍5》Wi-Fi `00:00`** | **PASS** | `3A5FB71D` | `direct` / `KSPlayer` | `219` | `direct_range_206` (`206`): `417` | `2134` (`direct_range_206`) | **`2770`** | **否（0 次）** | **`0`**（30s `bufferedAhead=11.261s`） | 私有路由稳定直连，无误降档 |
| **《变形金刚》BD ISO Wi-Fi `00:00`** | **PASS** | `22B146AE` | `direct` (`proxyKind=iso`) / `KSPlayer` | `2064` | **`direct_range_206` (`206`): `487`** | `1719` (**`direct_range_206`**) | **`4270`** | **否（0 次）** | **`0`**（`bufferedAhead=13.104s`） | 基线 `16F2A721` 为 `t2ReferenceKind=none`（`3213 ms`）；**新包已正常上报 `t2_first_byte`** |
| **《碟中谍5》真实 4G `00:00`** | **部分通过 / 观测到新现象** | `5463EFBF` | `transcode` (`localHLS`) / `AVPlayer` | `3153` (`playbackInfoMs=419`) | `hls_master`: `-`<br>`hls_playlist`: `-`<br>**`hls_segment`: `15883`** | `2248` (**`hls_segment`**) | **`21284`** | **否（0 次）** | `1`（出画后 `bufferAhead=45.4s`） | 首段直接进入 `AVPlayer` `2 Mbps` 转码（未走 `bitrateFallback`）；`hls_master`/`hls_playlist` 早于 `t1` 上报导致 `t2MinusT1Ms=-` |
| **《变形金刚2》BD ISO 真实 4G `00:00`** | **PASS** | `ED54E706` | `direct` (`proxyKind=iso`) / `KSPlayer` | `6577` | **`direct_range_206` (`206`): `1783`** | `3902` (**`direct_range_206`**) | **`12262`** | **否（0 次）** | **`0`**（`bufferedAhead=2.878s`） | 基线 `FA468F1F` 为 `t2ReferenceKind=none`（`7780 ms`）；**新包已正常上报 `t2_first_byte`** |
| **《指环王1》真实 4G `00:00`** | **PASS**（含 `正在准备转码流…` 实屏确认） | `B9A3ECD7` | `transcode` (`localHLS`) / `AVPlayer` | `5143` (`playbackInfoMs=569`) | `hls_master`: `-`<br>`hls_playlist`: `-`<br>`hls_segment`: `2937` | `2421` (**`hls_segment`**) | **`10502`** | **否（0 次）** | `1`（稳态 `bufferAhead=94.4s`、`accessLogStalls=0`） | `t=10s` 实屏确认顶部与中央均显示 **`正在准备转码流…`**（无 `— KB/s`）；`4 Mbps` 转码稳态远超弱网直连稳定性 |

## 3. 脱敏关键 syslog 片段

```text
# wifi-lotr1 (9E371762)
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=75218094, container=mkv, entrySource=jellyfin.detail.restart, isResume=no, networkType=wifi, plannedStartSeconds=0.000, playbackTraceID=9E371762, stage=t0_play_tap, traceID=9E371762
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=9E371762, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=268, traceID=9E371762, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=206, playbackTraceID=9E371762, responseKind=direct_range_206, stage=t2_first_byte, t2MinusT1Ms=649, traceID=9E371762
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, playbackTraceID=9E371762, positionSeconds=0.052, stage=t3_first_frame, t2ReferenceKind=direct_range_206, t3MinusT0Ms=1720, t3MinusT2Ms=803, traceID=9E371762

# wifi-tf1 BD ISO (22B146AE)
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=26249070, container=ts, entrySource=jellyfin.detail.restart, isResume=no, networkType=wifi, plannedStartSeconds=0.000, playbackTraceID=22B146AE, stage=t0_play_tap, traceID=22B146AE
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=22B146AE, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=2064, traceID=22B146AE, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=206, playbackTraceID=22B146AE, responseKind=direct_range_206, stage=t2_first_byte, t2MinusT1Ms=487, traceID=22B146AE
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, playbackTraceID=22B146AE, positionSeconds=0.094, stage=t3_first_frame, t2ReferenceKind=direct_range_206, t3MinusT0Ms=4270, t3MinusT2Ms=1719, traceID=22B146AE

# 4g-mi (5463EFBF) - note hls_master/playlist arrived before t1_media_url_ready
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=55832935, container=mkv, entrySource=jellyfin.detail.restart, isResume=no, networkType=cellular, plannedStartSeconds=0.000, playbackTraceID=5463EFBF, stage=t0_play_tap, traceID=5463EFBF
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=200, playbackTraceID=5463EFBF, responseKind=hls_master, stage=t2_first_byte, t2MinusT1Ms=-, traceID=5463EFBF
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=200, playbackTraceID=5463EFBF, responseKind=hls_playlist, stage=t2_first_byte, t2MinusT1Ms=-, traceID=5463EFBF
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=419, playbackTraceID=5463EFBF, route=transcode, stage=t1_media_url_ready, t1MinusT0Ms=3153, traceID=5463EFBF, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=200, playbackTraceID=5463EFBF, responseKind=hls_segment, stage=t2_first_byte, t2MinusT1Ms=15883, traceID=5463EFBF
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=AVPlayer, playbackTraceID=5463EFBF, positionSeconds=0.501, stage=t3_first_frame, t2ReferenceKind=hls_segment, t3MinusT0Ms=21284, t3MinusT2Ms=2248, traceID=5463EFBF
```

## 4. 新发现（供下一步微创优化参考）

1. **第 1 步 3 项修正已真机验证生效**：
   - Wi-Fi 私有路由误降档彻底消失（`9E371762`、`3A5FB71D` 均 30s `stallCount=0`、0 次 `bitrateFallback`）。
   - `proxyKind=iso` 双端（Wi-Fi `22B146AE` + 4G `ED54E706`）均已正常上报 `t2_first_byte`（`direct_range_206`）。
2. **两个值得关注的次生问题**：
   - `4g-mi`（`5463EFBF`）中 `hls_master` / `hls_playlist` 的 `t2_first_byte` 先于 `t1_media_url_ready` 发出（导致 `t2MinusT1Ms=-`），且首段直入 `AVPlayer` 转码时 **`hls_segment` 仍阻塞 `15,883 ms`**（总计 `21.28s` 出画），与 `DS One`/`Lenna` 4G 直连 `6–10s` 出画差距明显。
   - `4g-tf2`（`ED54E706`）的 **`t1-t0=6577 ms`**（Wi-Fi `22B146AE` 为 `2064 ms`），说明 **BD ISO 的 UDF 索引准备时间在弱蜂窝下被明显放大**。
