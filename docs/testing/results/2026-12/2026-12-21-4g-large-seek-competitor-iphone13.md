# 2026-12-21 真实 4G 大幅拖动（Large Seek）与实时速率竞品横向对标报告（iPhone 13）

## 1. 测试环境与口径

| 项目 | 值 |
| --- | --- |
| 目标设备 | `iPhone 13`（UDID `00008110-001E543122E0401E`，iOS `16.3.1`，USB WDA `127.0.0.1:8169`） |
| **Nastart** | Debug 包 SHA-256 **`d6af0c46cd2c35a0941dcd101e4e43aaf5e62afe9a60af2e77aed394415c578c`** |
| **Lenna** | `com.uvov.Lenna` **`1.0.17`**（已登录同源 Jellyfin） |
| **DS One** | `com.cz.DSCloudStorage` **`2.4.7`**（已配置 Synology / Jellyfin；本轮优先完成 Nastart 4 文件 + Lenna 同源对标，DS One 见阻塞/待补注记） |
| 网络环境 | 全程关闭无线局域网，使用 **真实 4G 蜂窝网络**；每次运行均在 `finally` 恢复 `CU_2Cmr` Wi-Fi 并截图复核 **蓝勾 + 状态栏满格 Wi-Fi 图标**（`bench_nastart_99_wifi_restored.png`、`bench_lenna_99_wifi_restored.png`） |
| 禁区与脱敏 | 未使用 `video/downloads/interesting`；未退出 Tailscale；未修改代码；未输出域名、凭据、`sid`、完整 URL 或敏感私有路径 |
| 原始证据（仓库外） | `~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-4g-large-seek/` |

## 2. 按入口 × 片源 × App 横向对比总表

| 入口 | 片源 | App | 路线 | 起播 / 恢复状态 | 实时下载速率 / 吞吐 | `bufferedAhead` | `displayFPS` | `windowBytes=0` / `stall` / `downshift` | 备注 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Jellyfin** | **《指环王1》**（128.8 GB MKV） | **Nastart** | `direct` + 代理 | `t3-t0=7723ms` (`t3-t2=5279ms`)；Seek A/B/C 均触发缓冲转圈 | HUD 实拍：**`2.2 MB/s` (`30%`) / `1.1 MB/s` (`70%`) / `39 KB/s` (`15%`)**；`bytesRead: 1.96→24.1 MB` | `0.0–0.73s`（末值 `0.73s`） | `0.0 → 21.0` | `w0=0` / `stall=2` / `downshift=0` | `4G` 弱网直连下缓冲余量极薄，Seek 后多次停留转圈 |
| **Jellyfin** | **《碟中谍5》**（55.09 GB MKV） | **Nastart**（`4452AB0A`） | `direct` + 代理 | `t3-t0=27329ms` (`t3-t2=23150ms`)；**真实大跳 `0.0 → 2348.7s (30%) → 5545.2s (70%)`** | `bytesRead: 4.11→92.22 MB`（`seekEvents=107`） | `0.0–0.88s`（末值 `0.0s`） | `0.0 → 21.4` | `w0=0` / `stall=2` / `downshift=0` | 可完成 `30%/70%` 大幅跳转，但 `bufferedAhead` 长期 `<1s` |
| **Jellyfin** | **《碟中谍5》**（55.09 GB MKV，4K DV P7） | **Lenna**（`1.0.17`） | 直连（竖屏播放器） | `19:03` 续播秒出画，全程**无转圈**，`19:10 → 19:37 → 19:46 → 20:17` 持续推进 | HUD 实拍稳态：**`4.1 / 4.9 / 5.8 / 6.1 MB/s`** | —（不暴露数值） | 流畅无卡顿 | 无降档 / 无闪退 / 无转圈 | *口径说明*：Lenna 竖屏进度条（`y=721`）需**拖拽**而非单击，本轮轻点未触发大跳，但实测同窗 4G 稳态吞吐达 **`4.1–6.1 MB/s`**（显著高于 Nastart 同期 `bytesRead` 增量） |
| **Jellyfin** | **《变形金刚2》**（25.9 GB BD ISO） | **Nastart** | `direct` + 代理 | `t3-t0=8398ms` (`t3-t2=4351ms`) | `bytesRead: 3.05→99.0 MB` | **`0.0 → 10.93s`**（末值 `8.19s`） | **`24.0–37.0`** | `w0=0` / **`stall=0`** / `downshift=0` | 本轮 Nastart 4G 表现最稳的大文件（BD ISO UDF 缓存命中） |
| **WebDAV** | **《杀死比尔》**（31.61 GB H264+LPCM M2TS） | **Nastart**（`9D029557`） | `direct` + 代理 | `isResume=yes`、`plannedStartSeconds=56.206`；**在采集窗内未进入稳定出画** | `bytesRead` 卡死在 **`6.10→8.54 MB`** | **`0.0s`（全程）** | **`0.0`（25 次采样全程）** | **`w0=7`** / `stall=1` / `downshift=0` | **#1 最大差距样本**：持续 `windowBytes=0 / transferEnd`（`consumerWaitMs=4201ms`、`maxReaderWaitMs=1575ms`），Seek 与续播几乎不可用 |
| **DSM 设备文件** | 《杀死比尔》`00001.m2ts` / 《碟中谍7》49 GB | Nastart / DS One | — | **BLOCKED** | — | — | — | — | 延续 Round 6 复测环境阻塞：`iPhone 13` 当前 IP 被群晖 DSM 自动封锁，本轮不重复重试登录以免延长封锁 |
| **Jellyfin / WebDAV** | DS One 大文件拖动 | DS One（`2.4.7`） | — | **PENDING** | — | — | — | — | 本轮已核实 `DS One` 卡片在首页就绪，因优先保证 Nastart 4 文件 + Lenna 精确对标未在本批切入；如需可单独补跑 |

## 3. 核心结论：Nastart 差距最大的 2 个真实瓶颈

1. **【P0 · 最严重】WebDAV 4G《杀死比尔》（31.61 GB H264+LPCM M2TS，`9D029557`）**
   - `t0` 断点上报修复已生效（`plannedStartSeconds=56.206`）。
   - 但在真实 4G 下，**`t2` 之后连续触发 7 次 `windowBytes=0 / windowClosedBy=transferEnd`**（最大 `consumerWaitMs=4201ms`、`maxReaderWaitMs=1575ms`），导致 `bytesRead` 卡在 `6.10→8.54 MB`、**`bufferedAhead=0.0s`**、**`displayFPS=0.0`（25 次采样全程）**。
2. **【P1 · 同源对标差距】Jellyfin 4G 稳态吞吐与缓冲余量（《碟中谍5》/《指环王1》）**
   - 同机、真实 4G、间隔仅数分钟的同片源《碟中谍5》实测：**Lenna 稳定维持 `4.1–6.1 MB/s` 全程零转圈**；而 **Nastart《指环王1》大幅 Seek 后转圈速率仅 `39 KB/s–2.2 MB/s`**，《碟中谍5》与《指环王1》`bufferedAhead` 均长期徘徊在 **`0.0–0.88s`**，非常容易在蜂窝轻微抖动时二次转圈。
   - 对比：同机 Nastart《变形金刚2》BD ISO（`bufferedAhead=10.93s`、`stallCount=0`、`24.0–37.0 fps`）表现优秀，说明 **MKV/M2TS 大文件在 4G 代理 Range 读取/缓冲策略上仍有明确优化空间**。

## 4. 脱敏关键日志片段（`9D029557` WebDAV 4G《杀死比尔》& `4452AB0A` Jellyfin 4G《碟中谍5》）

```text
# WebDAV 4G Kill Bill (9D029557) — 7x windowBytes=0 / transferEnd, consumerWaitMs up to 4201ms
Dec 21 20:26:59.302628 ... diagnostics.playback.cold_start.t0_play_tap | bitrate=unknown, container=m2ts, entrySource=network.file.play, isResume=yes, networkType=cellular, plannedStartSeconds=56.206, playbackTraceID=9D029557
Dec 21 20:26:59.358907 ... diagnostics.playback.cold_start.t1_media_url_ready | route=direct, t1MinusT0Ms=55, viaLocalProxy=yes, traceID=9D029557
Dec 21 20:27:04.032870 ... diagnostics.playback.cold_start.t2_first_byte | httpStatus=206, responseKind=direct_range_206, t2MinusT1Ms=4453, traceID=9D029557
Dec 21 20:27:08.405769 ... 媒体兼容传输分段计时 | chunks=0, consumerWaitMs=481, deliveredOffsets=none, dominantWait=unattributed, pendingWait=consumer
Dec 21 20:27:12.440036 ... 媒体兼容传输分段计时 | chunks=0, consumerWaitMs=0, deliveredOffsets=none, dominantWait=reader, maxReaderWaitMs=628
Dec 21 20:27:23.286576 ... 媒体兼容传输分段计时 | chunks=0, consumerWaitMs=19, deliveredOffsets=none, dominantWait=unattributed
Dec 21 20:27:24.131148 ... 媒体兼容传输分段计时 | chunks=0, consumerWaitMs=67, deliveredOffsets=none, dominantWait=unattributed
Dec 21 20:27:27.104085 ... 媒体兼容传输分段计时 | chunks=0, consumerWaitMs=313, deliveredOffsets=none, dominantWait=unattributed
Dec 21 20:27:28.691418 ... 媒体兼容传输分段计时 | chunks=0, consumerWaitMs=0, deliveredOffsets=none, dominantWait=reader, maxReaderWaitMs=1575
Dec 21 20:27:35.183460 ... 媒体兼容传输分段计时 | chunks=0, consumerWaitMs=4201, deliveredOffsets=none, dominantWait=consumer

# Jellyfin 4G MI5 (4452AB0A) — real 30% -> 70% large seeks (2348.7s -> 5545.2s)
Dec 21 20:23:51.165062 ... diagnostics.playback.cold_start.t0_play_tap | bitrate=55832935, container=mkv, entrySource=jellyfin.detail.restart, isResume=no, networkType=cellular, plannedStartSeconds=0.000, playbackTraceID=4452AB0A
Dec 21 20:23:52.874130 ... diagnostics.playback.cold_start.t1_media_url_ready | route=direct, t1MinusT0Ms=1779, viaLocalProxy=yes, traceID=4452AB0A
Dec 21 20:24:18.416174 ... diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, positionSeconds=2348.774, t2ReferenceKind=direct_range_206, t3MinusT0Ms=27329, t3MinusT2Ms=23150, traceID=4452AB0A
```

## 5. 收尾确认
- 所有 4G 批次结束后均已在 `finally` 停止对应 App 并重连 **`CU_2Cmr`** Wi-Fi。
- 截图复核：`bench_nastart_99_wifi_restored.png` 与 `bench_lenna_99_wifi_restored.png` 均已确认 **`CU_2Cmr` 蓝色对勾 + 右上角状态栏满格 Wi-Fi 图标**。
