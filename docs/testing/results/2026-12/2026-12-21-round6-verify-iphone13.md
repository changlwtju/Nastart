# 2026-12-21 第 6 轮设备文件（DSM File Station）与回归真机复测报告（iPhone 13）

## 1. 实测环境与安装包核对

| 项目 | 值 |
| --- | --- |
| 目标设备 | `iPhone 13`（UDID `00008110-001E543122E0401E`，iOS `16.3.1`，WDA `8168` 就绪） |
| 实测安装包 SHA-256 | **`1672d8e318152e0090ad9423b34eafa475cf224709a9057a3b9ae6259071bdf0`**（`171,944,416` bytes，精确匹配） |
| 测试网络 | Wi-Fi（私有 IP 直连）；未切蜂窝 |
| 跳过目录（非缺陷） | `好东西`（已由用户确认删除）；`碟中谍3 4K原盘REMUX [杜比视界]...`（已确认 NAS 真实空目录） |
| 禁区与脱敏 | 未使用 `video/downloads/interesting`；未退出 Tailscale；未输出凭据、`sid`、完整路径或域名 |
| 证据目录（仓库外） | `~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-round6-verify/` |

## 2. 逐项验证结论总表

| 复测项 | 结论 | `traceID` | 关键耗时 / 帧率 / 丢帧 / 卡顿 | 关键截图 / 备注 |
| --- | --- | --- | --- | --- |
| **1a. `设备文件` `movie -> [杀死比尔]`（含方括号）→ `BDMV -> STREAM` 列表与 `00001.m2ts`（29 GB）起播** | **PASS（列表与起播）**<br>⚠️ 留意 `displayFPS` 偏低 | `0239384D` | **`STREAM` 完整列出全部 13 个 `.m2ts`**（`00001.m2ts` 29 GB … `00013.m2ts` 175 MB）；<br>**从头播放（`isResume=no`，`00:00`）**：`t1-t0=0ms`, `t2-t1=695ms` (`206`), `t3-t2=3058ms`, **`t3-t0=3753ms`**, **`stallCount=0`**, `bufferedAhead=19.92s`；<br>片头 `t=18s` 时 `displayFPS=0.9–1.4`, `droppedVideoFrames=31` | `kb_stream_list.png`（13 个文件清晰可见）<br>`kb_00001_active.png`（水波开场画面清晰渲染） |
| **1b. `设备文件` `movie -> Mission - Impossible - Dead Reckoning Part One (2023)`（49 GB MKV）** | **PASS（列表与起播）**<br>⚠️ 留意 `displayFPS` 偏低 | `D0D384D0` | 列表正常显示 `49 GB` MKV（并同时列出 `Mission - Impossible - Fallout (2018)`）；<br>**从头播放（`isResume=no`）**：`t1-t0=0ms`, `t2-t1=766ms` (`206`), `t3-t2=2002ms`, **`t3-t0=2768ms`**, **`stallCount=0`**, `bufferedAhead=12.22s`；<br>`t=15s` 时 `displayFPS=1.4–4.8`, `droppedVideoFrames=76` | `mi3_list.png`、`mi3_playing.png`（派拉蒙雪山开场清晰渲染）；<br>*注：本机目录扫描 10 屏内看到的是 `MI7 (2023)` 与 `MI6 (2018)`，未见 `Mission - Impossible III (2006)` 命名目录* |
| **2. 最小回归：《指环王1》Wi-Fi + 纯自动画质 UI** | **PASS** | `84A93C27` | `t1-t0=348ms`, `t2-t1=443ms` (`206`), `t3-t2=1064ms`, **`t3-t0=1855ms`**, **`displayFPS=24.0`**, `dropped=14`, `bufferedAhead=15.19s`, `stallCount=1` | `lotr1_reg_hud.png`：HUD 无手动清晰度切换入口，画面正常 |
| **3. 自动化备注：`playback.seek.forward15` / `backward15`** | **PASS** | `84A93C27` | 在《指环王1》非设备文件队列播放页唤醒 HUD 后立即查询，**`forward15=True`、`backward15=True`** 均成功点击 | 问题已确认仅在未唤醒/非适用队列时出现 |

## 3. 脱敏关键日志摘录

```text
# DSM Kill Bill 00001.m2ts (29 GB, from 00:00, isResume=no)
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=unknown, container=m2ts, entrySource=player.dsmFile, isResume=no, networkType=wifi, plannedStartSeconds=0.000, playbackTraceID=0239384D, stage=t0_play_tap, traceID=0239384D
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=0239384D, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=0, traceID=0239384D, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=206, playbackTraceID=0239384D, responseKind=direct_range_206, stage=t2_first_byte, t2MinusT1Ms=695, traceID=0239384D
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, playbackTraceID=0239384D, positionSeconds=0.585, stage=t3_first_frame, t2ReferenceKind=direct_range_206, t3MinusT0Ms=3753, t3MinusT2Ms=3058, traceID=0239384D
INFO 媒体播放 - diagnostics.playback.next.telemetry_sample | addressKind=privateIP, bufferedAheadSeconds=19.917, bytesRead=106953913, currentSeconds=18.206, displayFPS=1.4, droppedVideoFrames=31, engine=KSPlayer, networkClass=wifi, playbackTraceID=0239384D, stallActive=no, stallCount=0

# DSM Mission - Impossible - Dead Reckoning Part One (49 GB MKV, isResume=no)
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=unknown, container=mkv, entrySource=player.dsmFile, isResume=no, networkType=wifi, plannedStartSeconds=0.000, playbackTraceID=D0D384D0, stage=t0_play_tap, traceID=D0D384D0
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=D0D384D0, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=0, traceID=D0D384D0, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=206, playbackTraceID=D0D384D0, responseKind=direct_range_206, stage=t2_first_byte, t2MinusT1Ms=766, traceID=D0D384D0
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, playbackTraceID=D0D384D0, positionSeconds=0.415, stage=t3_first_frame, t2ReferenceKind=direct_range_206, t3MinusT0Ms=2768, t3MinusT2Ms=2002, traceID=D0D384D0
INFO 媒体播放 - diagnostics.playback.next.telemetry_sample | addressKind=privateIP, bufferedAheadSeconds=12.216, bytesRead=134787967, currentSeconds=14.836, displayFPS=2.5, droppedVideoFrames=76, engine=KSPlayer, networkClass=wifi, playbackTraceID=D0D384D0, stallActive=no, stallCount=0

# LOTR1 Wi-Fi regression (no manual clarity button, both seek15 IDs True)
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, positionSeconds=0.158, t2ReferenceKind=direct_range_206, t3MinusT0Ms=1855, t3MinusT2Ms=1064, traceID=84A93C27
INFO 媒体播放 - diagnostics.playback.next.telemetry_sample | bufferedAheadSeconds=15.187, displayFPS=24.0, droppedVideoFrames=14, engine=KSPlayer, networkClass=wifi, playbackTraceID=84A93C27, stallActive=no, stallCount=1
```

## 4. 新发现的待查观察项（非目录修复回退）
- **`entrySource=player.dsmFile` 播放两个大文件时均出现低 `displayFPS`（`0.9–4.8 fps`）**：尽管网络吞吐充足（`bytesRead=107–135 MB`、`bufferedAhead=12.2–19.9s`、`stallCount=0`），但 **`00001.m2ts`（`0239384D`）与 `MI7 49 GB MKV`（`D0D384D0`）** 均呈现明显低渲染帧率与丢帧（而同机 `Jellyfin`《指环王1》稳定 **`24.0 fps`**、`SMB`/`FTP`/`WebDAV`《杀死比尔》达 **`23–30 fps`**），建议 Codex 后续单独核对 `player.dsmFile` 路径与网络媒体库路径在 KSPlayer 解码/渲染选项或队列构建上的差异。

---

## 5. 补跑：真实 4G 四系列大体积验证（`1672d8e3…`）

> 复测时间：`2026-12-21 19:01–19:05`（已关闭 Wi-Fi 切入真实蜂窝 `networkType=cellular`；测完自动停止 App、恢复 `CU_2Cmr` Wi-Fi，并在 `r6_4g_wifi_recheck.png` 确认 **蓝色对勾 + 状态栏满格 Wi-Fi 图标**）。

| 样本 | 入口 / 模式 | 结论 | `traceID` | `t1-t0` | `t2-t1` | `t3-t2` | `t3-t0` | `displayFPS` / 丢帧 / 缓冲 / 卡顿 | 备注 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **《指环王1》**（128.8 GB MKV） | Jellyfin `restart` (`00:00`, `direct` + 代理) | **PASS** | `F24B3A5B` | `1375ms` | `1486ms` (`206`) | `2896ms` | **`5756ms`** | 稳态 **`22.7–26.5 fps`**（期间短跌至 `1.7`/`6.4`），丢帧 `34`，`maxBuf=15.71s`，`stallCount=2` | 未触发 `automatic_downshift_requested` / `bitrateFallback` |
| **《碟中谍5》**（55.09 GB MKV） | Jellyfin `restart` (`00:00`, `direct` + 代理) | **PASS** | `971C0366` | `1316ms` | `897ms` (`206`) | `6643ms` | **`8856ms`** | 稳态 **`23.0–25.2 fps`**（起播后稳定 24fps），丢帧 `10`，`maxBuf=13.7s`，`stallCount=1` | 未触发误降档，播放推进至 `21.2s` |
| **《变形金刚2》**（25.9 GB BD ISO） | Jellyfin `restart` (`00:00`, `direct` + 代理) | **PASS** | `B5BB0E25` | `1582ms` | `1726ms` (`206`) | `3477ms` | **`6784ms`** | 稳态 **`23.8–24.2 fps`**，`dropped=31`，`maxBuf=6.99s`，**`stallCount=0`** | **`indexCacheHit=yes`, `indexElapsedMs=1ms`**；`t2ReferenceKind=direct_range_206` |
| **《杀死比尔》**（31.61 GB H264+LPCM M2TS） | WebDAV `media` (`network.file.play`, `isResume=yes`) | **WARN / 退化** | `29D8A2D1` | `54ms` | `2768ms` (`206`) | **`13691ms`** | **`16512ms`** | 前 10 次采样 `0.0 fps`，随后 `1.6–18.7 fps`（末值 `12.5`），丢帧 `38`，`maxBuf=16.39s`，`stallCount=1` | 出现 **3 次 `windowBytes=0` / `windowClosedBy=transferEnd`**；续播跳至 `41.67s` 起首帧明显偏慢 |

### 4G 脱敏关键日志摘录

```text
# LOTR1 4G (direct_range_206, 5.76s, no downshift)
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | entrySource=jellyfin.detail.restart, isResume=no, networkType=cellular, plannedStartSeconds=0.000, traceID=F24B3A5B
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | route=direct, t1MinusT0Ms=1375, traceID=F24B3A5B, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=206, responseKind=direct_range_206, t2MinusT1Ms=1486, traceID=F24B3A5B
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, positionSeconds=2.260, t2ReferenceKind=direct_range_206, t3MinusT0Ms=5756, t3MinusT2Ms=2896, traceID=F24B3A5B

# MI5 4G (direct_range_206, 8.86s, steady 24 fps)
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, positionSeconds=2.061, t2ReferenceKind=direct_range_206, t3MinusT0Ms=8856, t3MinusT2Ms=6643, traceID=971C0366

# TF2 4G BD ISO (UDF disk cache hit, 6.78s, stallCount=0)
[iso_prepared] indexCacheHit=yes, indexElapsedMs=1
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, positionSeconds=0.051, t2ReferenceKind=direct_range_206, t3MinusT0Ms=6784, t3MinusT2Ms=3477, traceID=B5BB0E25

# Kill Bill WebDAV 4G (isResume=yes -> 41.67s, 3x windowBytes=0/transferEnd, 16.51s)
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | entrySource=network.file.play, isResume=yes, networkType=cellular, plannedStartSeconds=0.000, traceID=29D8A2D1
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=206, responseKind=direct_range_206, t2MinusT1Ms=2768, traceID=29D8A2D1
[readerTimingWindow] windowBytes=0, windowClosedBy=transferEnd (x3)
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, positionSeconds=41.669, t2ReferenceKind=direct_range_206, t3MinusT0Ms=16512, t3MinusT2Ms=13691, traceID=29D8A2D1
```

### 4G 收尾确认
- 已在脚本 `finally` 中结束 Nastart 进程、重新开启 Wi-Fi 并连回原网络 `CU_2Cmr`。
- 截图复核：`r6_4g_wifi_recheck.png` 已确认 `CU_2Cmr` 蓝色对勾及右上角状态栏满格 Wi-Fi 图标。
