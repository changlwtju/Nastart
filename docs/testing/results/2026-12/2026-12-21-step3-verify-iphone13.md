# 2026-12-21「第 3 步：大体积文件弱蜂窝与多入口阻塞最小优化」真机 A/B 复测报告（iPhone 13）

## 1. 新包与设备身份核对

| 项目 | 值 |
| --- | --- |
| 目标设备 | `iPhone 13`（UDID `00008110-001E543122E0401E`，iOS `16.3.1`，WDA `8168` 就绪） |
| 实测新包 SHA-256 | **`461fffaf78ebab7037676b836d06f0140c9a71fb8b113f744f25bf6ab12ea7cb`**（`171,949,424` bytes，精确匹配） |
| 对比旧基线 SHA-256 | `6322f4926fa3a6aa3e84b125b9775f060755c212bc381a01f9e1a512c5100ba6` |
| 样本限定 | 仅使用大体积样本《指环王1》（128.8 GB）、《碟中谍5》、《变形金刚》/《变形金刚2》（BD ISO）、《杀死比尔》（31.61 GB M2TS）；未使用 `video/downloads/interesting` |
| 蜂窝收尾状态 | 已停流并恢复 `CU_2Cmr` Wi-Fi，经系统设置蓝勾及状态栏 Wi-Fi 图标（`s3_99_wifi_restored.png`）核验完成 |
| 证据目录（仓库外） | `~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-step3-verify/` |

## 2. 5 组样本 A/B 对比表（单位 `ms`）

| 组别 / 样本 | 验收结论 | `traceID` | `indexCacheHit` / `indexElapsedMs` | `t1 - t0` | `t2 - t1` | `t3 - t2` (`t2Ref`) | `t3 - t0` | `stallCount` | 对比基线 / 关键变化 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **1a.《变形金刚2》ISO 4G（冷播）** | **PASS** | `8FCFE8A9` | `no` / `2256` | `2793` | `1579` (`206`) | `3112` (`direct_range_206`) | **`7484`** | **`0`** | 基线 `ED54E706`: `t1-t0=6577`, `t3-t0=12262` |
| **1b.《变形金刚2》ISO 4G（杀重启复播）** | **PASS** | `CE279DE6` | **`yes` / `1`** | **`1386`** | `1532` (`206`) | `2798` (`direct_range_206`) | **`5716`** | **`0`** (`ahead=14.1s`) | **磁盘缓存命中！** `indexElapsedMs` 从 `2256ms → 1ms`，`t1-t0` 较基线 `6577ms` 快 **4.7×** |
| **2a.《变形金刚》ISO Wi-Fi（冷播）** | **PASS** | `5A814056` | `no` / `1002` | `1548` | `548` (`206`) | `1297` (`direct_range_206`) | **`3393`** | **`0`** | 基线 `22B146AE`: `t1-t0=2064`, `t3-t0=4270` |
| **2b.《变形金刚》ISO Wi-Fi（杀重启复播+seek ID）** | **PASS（seek 部分通过）** | `8CEDB297` | **`yes` / `0`** | **`522`** | `609` (`206`) | `1680` (`direct_range_206`) | **`2811`** | **`0`** | **磁盘缓存命中！** `t1-t0` 降 **3×**；WDA 验证 **`playback.seek.forward15=True`**，`backward15=False`（第二次点击前 HUD 收起/未命中） |
| **3.《杀死比尔》31.61 GB 原盘 Wi-Fi（WebDAV/SMB/FTP）** | **PART** | `C1E5A35B` (`WebDAV`) | 不适用 | `53` | 未上报 | 未出画 | 失败 (`221ms`) | `0` | **UI 修复 PASS**：`WebDAV / SMB / FTP` 三入口顶部均出现 `network.file.play`；但点击 WebDAV 主 `播放` 后 `221ms` 报「无法播放媒体」（`bytesRead=0`, `readerWaitMs=58ms`, `finishedWithError`） |
| **4.《碟中谍5》4G（`localHLS`）** | **PASS（seek 部分通过）** | `4645A6B2` | 不适用 | `2919` (`info=148`) | `hls_master`: **`-2324`** (`prewarmedBeforeT1=yes`, `t2MinusT0Ms=594`)<br>`hls_playlist`: **`-2193`** (`prewarmedBeforeT1=yes`, `t2MinusT0Ms=726`)<br>`hls_segment`: **`6282`** | `2743` (`hls_segment`) | **`11944`** | `2` (`ahead=66.9s`) | 基线 `5463EFBF`: `hls_master/playlist` 为 `-`, `hls_segment=15883`, `t3-t0=21284`；**已补齐 `prewarmedBeforeT1=yes` 与具体数值**；`playback.seek.forward15=True`、`backward15=False` |
| **5.《指环王1》4G（128.8 GB）** | **PASS（回归）** | `E746B34F` | 不适用 | `1034` | `1505` (`206`) | `3919` (`direct_range_206`) | **`6458`** | `2` (`ahead=11.6s`) | 本轮走 `direct` (`KSPlayer`) 且 **0 次 `bitrateFallback`**（无新增异常或卡顿退化） |

## 3. 脱敏关键日志摘录

```text
# 1a/1b TF2 4G ISO cold -> kill/relaunch replay
INFO 媒体播放 - diagnostics.media.iso_prepared | format=m2ts, indexCacheHit=no, indexElapsedMs=2256, indexFormat=udf, preparationElapsedMs=2269, proxyElapsedMs=12, segmentCount=1, selectedPath=/BDMV/STREAM/00000.m2ts, titleCount=2, virtualBytes=29256185856
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=8FCFE8A9, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=2793, traceID=8FCFE8A9, viaLocalProxy=yes

INFO 媒体播放 - diagnostics.media.iso_prepared | format=m2ts, indexCacheHit=yes, indexElapsedMs=1, indexFormat=udf, preparationElapsedMs=12, proxyElapsedMs=10, segmentCount=1, selectedPath=/BDMV/STREAM/00000.m2ts, titleCount=2, virtualBytes=29256185856
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=CE279DE6, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=1386, traceID=CE279DE6, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=206, playbackTraceID=CE279DE6, responseKind=direct_range_206, stage=t2_first_byte, t2MinusT1Ms=1532, traceID=CE279DE6
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, playbackTraceID=CE279DE6, positionSeconds=0.115, stage=t3_first_frame, t2ReferenceKind=direct_range_206, t3MinusT0Ms=5716, t3MinusT2Ms=2798, traceID=CE279DE6

# 4 MI5 4G HLS prewarmedBeforeT1
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=148, playbackTraceID=4645A6B2, route=transcode, stage=t1_media_url_ready, t1MinusT0Ms=2919, traceID=4645A6B2, viaLocalProxy=yes
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=200, playbackTraceID=4645A6B2, prewarmedBeforeT1=yes, responseKind=hls_master, stage=t2_first_byte, t2MinusT0Ms=594, t2MinusT1Ms=-2324, traceID=4645A6B2
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=200, playbackTraceID=4645A6B2, prewarmedBeforeT1=yes, responseKind=hls_playlist, stage=t2_first_byte, t2MinusT0Ms=726, t2MinusT1Ms=-2193, traceID=4645A6B2
INFO 媒体播放 - diagnostics.playback.cold_start.t2_first_byte | httpStatus=200, playbackTraceID=4645A6B2, responseKind=hls_segment, stage=t2_first_byte, t2MinusT1Ms=6282, traceID=4645A6B2
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=AVPlayer, playbackTraceID=4645A6B2, positionSeconds=0.525, stage=t3_first_frame, t2ReferenceKind=hls_segment, t3MinusT0Ms=11944, t3MinusT2Ms=2743, traceID=4645A6B2

# 3 Kill Bill WebDAV failure (C1E5A35B)
INFO 媒体播放 - diagnostics.playback.cold_start.t0_play_tap | bitrate=unknown, container=m2ts, entrySource=network.file.play, isResume=yes, networkType=wifi, plannedStartSeconds=0.000, playbackTraceID=C1E5A35B, stage=t0_play_tap, traceID=C1E5A35B
INFO 媒体播放 - diagnostics.playback.cold_start.t1_media_url_ready | playbackInfoMs=-, playbackTraceID=C1E5A35B, route=direct, stage=t1_media_url_ready, t1MinusT0Ms=53, traceID=C1E5A35B, viaLocalProxy=yes
INFO 媒体播放 - 媒体兼容传输分段计时 | chunks=0, dominantWait=reader, range=bytes=0-31606517759, readerWaitMs=58, windowBytes=0, windowClosedBy=transferEnd, playbackTraceID=C1E5A35B
INFO 媒体播放 - diagnostics.playback.next.telemetry_sample | bytesRead=0, engine=KSPlayer, ksPlayerState=finishedWithError, playbackTraceID=C1E5A35B
```

## 4. 关键截图路径
- 《杀死比尔》WebDAV 详情页（顶部主 `播放` 按钮已出现）：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-step3-verify/kb-webdav_detail.png`
- 《杀死比尔》WebDAV 播放报错（`无法播放媒体`）：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-step3-verify/kb-webdav_playing.png`
- 《变形金刚》Wi-Fi seek 截图：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-step3-verify/tf1-wifi-replay_seek.png`
- Wi-Fi 恢复核验截图：`s3_99_wifi_restored.png`（蓝勾 + 顶部实心 Wi-Fi 图标）

## 5. 残余问题
1. **《杀死比尔》31.61 GB 原盘 WebDAV 点击 `network.file.play` 立即失败（`C1E5A35B`）**：`readerWaitMs=58ms` 即以 `windowBytes=0`、`finishedWithError` 结束（待查 `sharedReader` 为何对 `m2ts` `range=bytes=0-31606517759` 返回 0 字节；可同步对照 `SMB`/`FTP` 入口确认是 WebDAV 服务端/路径问题还是 `network.file.play` 选中的 URI 问题）。
2. **`playback.seek.backward15` 未在连续操作中命中**：`forward15` 在 Wi-Fi 和 4G 均已验证 `True`；第二次 `backward15` 前疑因点击 `forward15` 后 HUD 自动收起或按钮标识符不同，后续可单独复核。

## 6. 补充覆盖：五入口 ×（Wi-Fi / 4G）全矩阵（大体积样本，SHA-256 `461fffaf…`）

| 入口 | 网络 | 样本 | 结论 | `traceID` | `t1-t0` | `t2-t1` | `t3-t2` | **`t3-t0`** | 备注 / 发现 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Jellyfin** | Wi-Fi | 《变形金刚》BD ISO（冷/复） | **PASS** | `5A814056` / `8CEDB297` | `1548` / **`522`** | `548` / `609` | `1297` / `1680` | `3393` / **`2811`** | 复播磁盘缓存命中 `0ms` |
| **Jellyfin** | **4G** | 《变形金刚2》ISO（冷/复）<br>《碟中谍5》<br>《指环王1》128.8 GB | **PASS** | `8FCFE8A9` / `CE279DE6`<br>`4645A6B2`<br>`E746B34F` | `2793` / **`1386`**<br>`2919`<br>`1034` | `1579` / `1532`<br>`hls_seg=6282`<br>`1505` | `3112` / `2798`<br>`2743`<br>`3919` | `7484` / **`5716`**<br>`11944`<br>`6458` | 全部跑通；`prewarmedBeforeT1=yes` 生效 |
| **WebDAV (`media`)** | Wi-Fi | 《杀死比尔》31.61 GB M2TS | **FAIL（偶发）** | `C1E5A35B` | `53` | 未上报 | 未出画 | 失败 (`221ms`) | `windowBytes=0`、`finishedWithError` |
| **WebDAV (`media`)** | **4G** | 《杀死比尔》31.61 GB M2TS | **PASS** | `8CF664FC` | `85` | `2381` (`206`) | `3997` | **`6463`** | **`stallCount=0`、`ahead=4.80s`**；**`displayFPS=8.6`（掉帧）** |
| **SMB (`我的 SMB`)** | Wi-Fi | 《杀死比尔》31.61 GB M2TS | **PASS** | `0435D475` | `53` | `1266` (`206`) | `2253` | **`3573`** | **`stallCount=0`、`ahead=9.01s`**；**`displayFPS=8.9`、`droppedVideoFrames=165`** |
| **SMB (`我的 SMB`)** | **4G** | 《杀死比尔》31.61 GB M2TS | **内网不可达** | `F5AED692` | `51` | 未上报 | 失败 | `4113ms` 超时 | `addressKind=privateIP`，纯 4G 预期不可达 |
| **FTP (`我的 FTP`)** | Wi-Fi | 《杀死比尔》31.61 GB M2TS | **PASS** | `86A3476F` | `95` | `773` (`206`) | `2233` | **`3102`** | **`stallCount=0`、`ahead=15.31s`**；**`displayFPS=7.8`、`droppedVideoFrames=146`** |
| **FTP (`我的 FTP`)** | **4G** | 《杀死比尔》31.61 GB M2TS | **内网不可达** | `-` | `-` | `-` | `-` | `-` | `privateIP` 内网源，纯 4G 不可直达 |
| **设备文件 (`DS918+`)** | Wi-Fi | `碟中谍3` / `好东西`（`video/media/movie`） | **阻塞** | `-` | `-` | `-` | `-` | `-` | 进入子文件夹显示 **「此文件夹为空」**（点击刷新后仍为空，见 `dsm_folder_empty.png`） |
| **设备文件 (`DS918+`)** | **4G** | 同上 | **阻塞** | `-` | `-` | `-` | `-` | `-` | 同上（目录列表为空，无法进入文件起播） |

### 补充轮新发现的 3 个真实问题
1. **`设备文件`（`DS918+` DSM File Station）子文件夹误报「此文件夹为空」**：`video/media/movie` 下的 `碟中谍3 4K原盘REMUX` 与 `好东西 2160p` 点进去均显示空文件夹，刷新仍为空。
2. **`杀死比尔`（`H264 + LPCM 6ch M2TS`）三入口均出现明显低帧率掉帧**：`SMB` `displayFPS=8.9`（掉 165 帧）、`FTP` `displayFPS=7.8`（掉 146 帧）、`WebDAV 4G` `displayFPS=8.6`（掉 54 帧），属于解码/渲染管线对 `H264+LPCM 6ch M2TS` 的性能问题，而非网络吞吐瓶颈（`stallCount=0`）。
3. **WebDAV Wi-Fi 偶发 `C1E5A35B`（`windowBytes=0`）**：同片在 4G 下（`8CF664FC`）却 `6.46s` 正常起播。
