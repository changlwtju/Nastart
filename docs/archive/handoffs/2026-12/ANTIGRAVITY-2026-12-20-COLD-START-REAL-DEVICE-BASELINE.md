# ANTIGRAVITY 2026-12-20 冷启 4 点打点真机基线报告

> 脱敏说明：本文档不包含任何真实域名、账号、凭据、token 或完整媒体 URL；仅保留 `traceID`、容器/码率/网络类型/路由及耗时指标。原始 syslog 与截图均保存于仓库外私有证据目录：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-20-coldstart-4pt/`。

## 1. 构建与安装信息

| 项目 | 值 |
| --- | --- |
| 构建时间 | `2026-12-20 22:08`（CST） |
| 工具链 / 配置 | Xcode 26.6 / `Debug` / `generic/platform=iOS`（正常签名，未加 `CODE_SIGNING_ALLOWED=NO`） |
| 签名校验 | `CODESIGN_STRICT_OK` |
| 安装包二进制 SHA-256 | `5a156bcbe7c64b4bfc3b983103771a2d4d26bc3409c18b65fd754943dff40fe6` |
| 二进制大小 | `171,782,496` bytes |
| 主测设备：`iPhone 13` | UDID `00008110-001E543122E0401E` / iOS `16.3.1` / `ideviceinstaller -u ... upgrade` **100% 保留数据覆盖安装成功** |
| 辅装设备：`iPad (A16)` | UDID `00008120-000865400C920032` / iPadOS `27.2.1` / `xcrun devicectl device install app` **保留数据覆盖安装成功**（`databaseSequenceNumber: 2144`） |
| `iPhone 18 Pro Max` | UDID `00008160-001468D401A0000A` / 当前会话未改动（未安装） |
| 禁区与代码边界 | 未使用 `video/downloads/interesting`；未修改任何播放源码；未执行 git commit/reset/clean/revert |
| 蜂窝收尾状态 | 已在 `finally` 中停流并恢复 `CU_2Cmr` Wi-Fi，经系统设置蓝勾及状态栏 Wi-Fi 图标（`99_wifi_restored_final.png`）核验完成 |

## 2. 三类片源 4 点耗时对比表（单位 `ms`）

| 片源类型 | `traceID` | 入口与网络（`entrySource` / `isResume` / `plannedStartSeconds` / `networkType` / `route` / `viaLocalProxy` / `engine`） | `playbackInfoMs` | `t1 - t0` | `t2 - t1`（HLS 分项列出） | `t3 - t2`（含 `t2ReferenceKind`） | `t3 - t0` |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **4K MKV**（指环王1，75.22 Mbps，首段直连） | `C69DE973` | `jellyfin.detail.restart` / `no` / `0.000s` / `wifi` / `direct` / `yes` / `KSPlayer` | `-` | `280` | `direct_range_206` (`206`): `588` | `1232` (`direct_range_206`) | **`2100`** (`pos=0.308s`) |
| **4K MKV**（指环王1，降档触发服务端 HLS 转码） | `CB2A662C` | `bitrateFallback` / `yes` / `4.084s` / `wifi` / `transcode` / `yes` / (未出画) | `639` | `663` | `hls_master` (`200`): `828`<br>`hls_playlist` (`200`): `1252`<br>**`hls_segment` (`200`): `14342`** | 23.4s 窗口内未达 `t3` | 未完结 |
| **1080p MKV**（百变星君，8.31 Mbps） | `10680962` | `jellyfin.detail.play` / `no` / `0.000s` / `wifi` / `direct` / `yes` / `KSPlayer` | `-` | `288` | `direct_range_206` (`206`): `716` | `712` (`direct_range_206`) | **`1716`** (`pos=0.073s`) |
| **TS / BD ISO**（变形金刚，26.25 Mbps，Wi-Fi） | `16F2A721` | `jellyfin.detail.restart` / `no` / `0.000s` / `wifi` / `direct` / `yes` (`proxyKind=iso`) / `KSPlayer` | `-` | `1548` | 未上报（`proxyKind=iso` 未挂 `recordFirstByte`） | `-` (`none`) | **`3213`** (`pos=0.051s`) |
| **TS / BD ISO（附加 4G 实测）**（变形金刚2，25.94 Mbps，4G） | `FA468F1F` | `jellyfin.detail.restart` / `no` / `0.000s` / `cellular` / `direct` / `yes` (`proxyKind=iso`) / `KSPlayer` | `-` | `3734` | 未上报（`proxyKind=iso` 未挂 `recordFirstByte`） | `-` (`none`) | **`7780`** (`pos=0.073s`) |

> 补充采样（意外捕获）：同轮另一条 Wi-Fi 4K MKV（`56.68 Mbps`，`1A99307A` → `F62BEA6C`）也在 `00:00` 直连 `2933 ms` 出画后，于 `3.530s` 触发 `bitrateFallback` 转入 HLS 转码（`playbackInfoMs=329`，`t1-t0=351 ms`，`hls_master=686 ms`，`hls_playlist=1097 ms`）。

## 3. 4G `00:00` 转码准备提示复核结论（`正在准备转码流…` vs `— KB/s`）

- **状态：`待补测（本轮 4G 未命中服务端 HLS 转码流）`**
- **实测证据**：
  1. 本轮 `iPhone 13` 切真实 4G 后（`networkType=cellular` 已由 syslog 证实），因顶部 Hero 轮播切到了《变形金刚2：卷土重来》（`FA468F1F`，TS/BD ISO），实际走了 **`route=direct`**（而非 `route=transcode`），未触发 `hls_master` / `hls_playlist` / `hls_segment`。
  2. 在该直连 4G 起播中，实屏截图 `real4g_t05s.png`（`t=5.0s`）显示 **`— KB/s`** 与「网络待确认」，`real4g_t07s.png`（`t=7.0s`）切为 **`1.0 MB/s`**（状态栏显示 `蜂窝` 图标）。
  3. **Wi-Fi 降档触发的 HLS 转码日志（`CB2A662C`）**已证实三段 `t2_first_byte` 均可正确上报：`hls_master`（`828 ms`）、`hls_playlist`（`1252 ms`）、`hls_segment`（`14342 ms`）。
  4. **待补动作**：下一轮在 4G 下需**显式从搜索/「继续观看」打开《指环王1》**（避免 Hero 轮播偏差），再复核 `00:00` 服务端 HLS 转码下 `正在准备转码流…` 是否保持至首分片到达，以及 `t3_first_frame` 的 `t2ReferenceKind=hls_segment`。

## 4. 脱敏原始日志片段

### 4K MKV — 指环王1（首段直连 `C69DE973` + 降档转码 `CB2A662C`）
```text
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=75218094, container=mkv, entrySource=jellyfin.detail.restart, isResume=no, networkType=wifi, plannedStartSeconds=0.000, playbackTraceID=C69DE973, stage=t0_play_tap, traceID=C69DE973
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=C69DE973, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=280, traceID=C69DE973, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=206, playbackTraceID=C69DE973, responseKind=direct_range_206, stage=t2_first_byte, t2MinusT1Ms=588, traceID=C69DE973
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, playbackTraceID=C69DE973, positionSeconds=0.308, stage=t3_first_frame, t2ReferenceKind=direct_range_206, t3MinusT0Ms=2100, t3MinusT2Ms=1232, traceID=C69DE973

INFO 媒体播放 - diagnostics.playback.next.automatic_downshift_requested | attempt=1, bufferTargetSeconds=4.0, bufferedAheadSeconds=0.708333333333333, deliveryCapacity=37239054, deliveryCapacitySource=bodyWindow, engine=KSPlayer, planID=31884618, playbackTraceID=C69DE973, reason=deliveryBelowSourceBitrate, routeID=2C86D3FF, runtimeDemand=39577500
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=75218094, container=mkv, entrySource=bitrateFallback, isResume=yes, networkType=wifi, plannedStartSeconds=4.084, playbackTraceID=CB2A662C, stage=t0_play_tap, traceID=CB2A662C
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=639, playbackTraceID=CB2A662C, route=transcode, stage=t1_media_url_ready, t1MinusT0Ms=663, traceID=CB2A662C, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=200, playbackTraceID=CB2A662C, responseKind=hls_master, stage=t2_first_byte, t2MinusT1Ms=828, traceID=CB2A662C
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=200, playbackTraceID=CB2A662C, responseKind=hls_playlist, stage=t2_first_byte, t2MinusT1Ms=1252, traceID=CB2A662C
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=200, playbackTraceID=CB2A662C, responseKind=hls_segment, stage=t2_first_byte, t2MinusT1Ms=14342, traceID=CB2A662C
```

### 1080p MKV — 百变星君（`10680962`）
```text
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=8307334, container=mkv, entrySource=jellyfin.detail.play, isResume=no, networkType=wifi, plannedStartSeconds=0.000, playbackTraceID=10680962, stage=t0_play_tap, traceID=10680962
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=10680962, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=288, traceID=10680962, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=206, playbackTraceID=10680962, responseKind=direct_range_206, stage=t2_first_byte, t2MinusT1Ms=716, traceID=10680962
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, playbackTraceID=10680962, positionSeconds=0.073, stage=t3_first_frame, t2ReferenceKind=direct_range_206, t3MinusT0Ms=1716, t3MinusT2Ms=712, traceID=10680962
```

### TS / BD ISO — 变形金刚（Wi-Fi `16F2A721`）
```text
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=26249070, container=ts, entrySource=jellyfin.detail.restart, isResume=no, networkType=wifi, plannedStartSeconds=0.000, playbackTraceID=16F2A721, stage=t0_play_tap, traceID=16F2A721
INFO 媒体播放 - diagnostics.media.iso_prepared | format=m2ts, indexElapsedMs=1115, indexFormat=udf, preparationElapsedMs=1120, proxyElapsedMs=4, segmentCount=1, selectedPath=/BDMV/STREAM/00000.m2ts, titleCount=2, virtualBytes=28241829888
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=16F2A721, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=1548, traceID=16F2A721, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, playbackTraceID=16F2A721, positionSeconds=0.051, stage=t3_first_frame, t2ReferenceKind=none, t3MinusT0Ms=3213, t3MinusT2Ms=-, traceID=16F2A721
```

### TS / BD ISO — 变形金刚2（4G 蜂窝 `FA468F1F`）
```text
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=25935213, container=ts, entrySource=jellyfin.detail.restart, isResume=no, networkType=cellular, plannedStartSeconds=0.000, playbackTraceID=FA468F1F, stage=t0_play_tap, traceID=FA468F1F
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=FA468F1F, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=3734, traceID=FA468F1F, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, playbackTraceID=FA468F1F, positionSeconds=0.073, stage=t3_first_frame, t2ReferenceKind=none, t3MinusT0Ms=7780, t3MinusT2Ms=-, traceID=FA468F1F
```

## 5. 瓶颈初判（不改代码）

1. **最大冷启阻塞段在「FFmpeg 服务端转码首分片等待」（`CB2A662C`：`14,342 ms`）**：
   - `PlaybackInfo` 仅 `329–639 ms`，`hls_master` 与 `hls_playlist` 仅 `0.69–1.25s`，但首个 `hls_segment` 阻塞了 **`14.342s`**。
2. **第二大问题是「高码率 MKV 过早自动降档」（`C69DE973` 与 `1A99307A`）**：
   - 即使在 **Wi-Fi 私有 IP**、`stallCount=0`、`t3=2.10s–2.93s` 正常出画的情况下，仅播放 `3.5s–4.1s` 就因 `bodyWindow` 估算码率低于 `runtimeDemand` 触发 `bitrateFallback`，将原本 2 秒级出画的直连流强行切入 `14s+` 首分片等待的转码流。
3. **直连 MKV 与 BD ISO 的耗时结构差异明显**：
   - 普通直连 MKV（`C69DE973` / `10680962`）：`t1-t0` 仅 `280–288 ms`，`t2-t1` 为 `588–716 ms`，`t3-t2`（解码/渲染首帧）为 `712–1232 ms`，端到端仅 **`1.72s–2.10s`**。
   - BD ISO（`16F2A721` / `FA468F1F`）：`t1-t0` 占比较大（Wi-Fi `1548 ms` 中 `1120 ms` 消耗在 UDF 索引解析；4G 升至 `3734 ms`），且 `proxyKind=iso` 当前未挂 `t2_first_byte` 打点。
