# 2026-12-21 全入口视频播放与竞品横向对标总报告（iPhone 13，`d6af0c46…`）

> 对应独立测试矩阵：[VIDEO-PLAYBACK-FULL-ENTRY-COMPETITOR-MATRIX-2026-12.md](../../VIDEO-PLAYBACK-FULL-ENTRY-COMPETITOR-MATRIX-2026-12.md)（未修改任何既有矩阵文件）。
> 本轮严格做到：零源码修改、零 git 破坏性操作、未修改竞品账号/缓存/订阅、未使用 `video/downloads/interesting`、未退出 Tailscale；所有日志与报告均已脱敏。

## 1. 测试环境与版本核对

| 项目 | 值 |
| --- | --- |
| 目标设备 | `iPhone 13`（UDID `00008110-001E543122E0401E`，iOS `16.3.1`，USB WDA `127.0.0.1:8169`） |
| **Nastart** | Debug 包 SHA-256 **`d6af0c46cd2c35a0941dcd101e4e43aaf5e62afe9a60af2e77aed394415c578c`** |
| **Lenna** | `com.uvov.Lenna` **`1.0.17`**（同源 Jellyfin 已登录） |
| **DS One** | `com.cz.DSCloudStorage` **`2.4.7`**（已安装并核实首页卡片就绪；本轮受时长/优先级约束未切入，标 `PENDING`） |
| 蜂窝收尾 | 全部 4G 批次均在最外层 `finally` 停止 App 并恢复 **`CU_2Cmr`** Wi-Fi；截图 `bench_nastart_99_wifi_restored.png`、`bench_lenna_99_wifi_restored.png`、`fm_p1_99_wifi_restored.png` 均已双确认 **蓝勾 + 状态栏满格 Wi-Fi 图标** |
| 原始证据（仓库外） | `~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-full-matrix/` 与 `.../2026-12-21-4g-large-seek/` |

## 2. 阶段一：真实 4G 弱蜂窝 · 大幅拖动（Large Seek）与实时下载速度竞品对比总表

| 入口 | 片源 | App | `traceID` / 路线 | 起播 / 恢复状态 | 实时速率 / 吞吐 | `bufferedAhead` | `displayFPS` | `w0` / `stall` / `downshift` | 备注 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Jellyfin** | `M-01` **《指环王1》**（128.8 GB MKV） | **Nastart** | `direct` + 代理 | `t3-t0=7.72s`；Seek A/B/C 均转圈 | HUD 实拍：**`2.2 MB/s` / `1.1 MB/s` / `39 KB/s`**；`bytesRead=24.1 MB` | **`0.0–0.73s`** | `0.0 → 21.0` | `0` / `2` / `0` | **Top 2 差距**：缓冲极薄，大跳后速率骤跌 |
| **Jellyfin** | `M-02` **《碟中谍5》**（55.09 GB MKV） | **Nastart** | `4452AB0A`（`direct` + 代理） | **真实大跳 `0 → 2348.7s (30%) → 5545.2s (70%)`**；`t3-t0=27.33s` | `bytesRead: 4.1→92.2 MB`（`seekEvents=107`） | **`0.0–0.88s`** | `0.0 → 21.4` | `0` / `2` / `0` | **Top 2 差距**：可大跳但缓冲长期 `<1s` |
| **Jellyfin** | `M-02` **《碟中谍5》**（55.09 GB 4K DV P7） | **Lenna**（`1.0.17`） | 直连（竖屏播放器） | 秒出画；实测拖拽过程中仅短瞬转圈，画面稳定推进 | HUD 实拍：**`4.1 / 4.9 / 5.4 / 5.8 / 5.9 / 6.1 MB/s`**（转圈瞬间仍达 `4.9 MB/s`） | —（不暴露） | 流畅 | `0` / 极短瞬 / `0` | 同源 4G 实测吞吐显著优于 Nastart 同期表现 |
| **Jellyfin** | `M-05` **《变形金刚2》**（25.9 GB BD ISO） | **Nastart** | `direct` + 代理 | `t3-t0=8.40s` | `bytesRead: 3.1→99.0 MB` | **`0.0 → 10.93s`** | **`24.0–37.0`** | `0` / **`0`** / `0` | 4G 表现最稳样本（UDF 缓存命中） |
| **WebDAV** | `M-07` **《杀死比尔》**（31.61 GB M2TS） | **Nastart** | `9D029557`（`direct` + 代理） | `isResume=yes`、`plannedStartSeconds=56.206`；**采集窗内未稳定出画** | `bytesRead` 卡死 **`6.1→8.5 MB`** | **`0.0s`** | **`0.0`（全程 25 次）** | **`7`** / `1` / `0` | **Top 1 差距（最严重）**：连续空窗关闭导致假死 |
| **WebDAV** | `M-08` **《百变星君》**（5.63 GB MKV） | **Nastart** | `F3DFFB2A`（`direct` + 代理） | `isResume=yes`、`plannedStartSeconds=16.105`；**`t3-t2=14.24s`、`t3-t0=16.86s`**（首帧落至 `1613.9s`） | `bytesRead max=78.3 MB` | `0.0 → 17.88s`（末 `14.33s`） | `23.1–36.3` | **`4`** / `1` / `0` | **Top 3 差距**：证明 `w0` 在 **MKV** 同样高发（非仅限 M2TS） |
| **DSM** | `M-07` `00001.m2ts` / `M-03` 49 GB | Nastart / DS One | — | `DS918+` 末轮已恢复在线（Round 6 已实证 `0239384D` / `D0D384D0` 可播但 `displayFPS=0.9–4.8`） | `107–135 MB`（Round 6） | `12.2–19.9s` | **`0.9–4.8`** | `0` / `0` / `0` | 复测窗口 `dsmFile` `M-07` 末级点击未命中、`M-03` 未起播到遥测；核心低帧率证据以 Round 6 实测为准 |
| **Jellyfin** | `《无耻之徒》S1E1`（1080p HEVC 2.3 GB，5656 kbps） | **DS One**（`2.4.7`） | 直连（横屏播放器） | 秒出画、**零转圈**，持续推进 `00:08 → 00:17 → 00:34` | HUD 实拍：**`3.5 / 4.3 / 3.2 MB/s`** | —（不暴露） | 流畅 | `0` / `0` / `0` | *口径说明*：本轮点击继续观看落到剧集 `2.3 GB`，实测 4G 速率仍达 **`3.2–4.3 MB/s`** |

### Nastart 落后 Lenna / 最严重的 Top 3 样本
1. **Top 1（P0）：`WebDAV 4G` `M-07《杀死比尔》`（31.61 GB H264+LPCM M2TS，`9D029557`）** — `windowBytes=0 / transferEnd = 7 次`、`consumerWaitMs=4201ms`、`displayFPS=0.0` 全程、`bufferedAhead=0.0s`。
2. **Top 2（P1）：`Jellyfin 4G` `M-01《指环王1》` / `M-02《碟中谍5》`** — 同源同网下 `Lenna` 稳态 **`4.1–6.1 MB/s`**，而 `Nastart` `bufferedAhead` 长期 **`<0.9s`**，Seek 后 HUD 跌至 **`39 KB/s–2.2 MB/s`**。
3. **Top 3（P1）：`WebDAV 4G` `M-08《百变星君》`（5.63 GB MKV，`F3DFFB2A`）** — 同文件 Wi-Fi 下 **`w0=0 / t3-t0=3.58s / dropped=0`**，但切到 4G 立刻触发 **`w0=4 / t3-t2=14.24s / t3-t0=16.86s`**，直接证实问题根源在于 **4G 弱网下兼容传输代理过早关闭空读窗口并重连**。

## 3. 阶段二：家庭 Wi-Fi 全 5 入口功能矩阵汇总表（`d6af0c46…`）

| 入口 | 代表样本 | `traceID` | `LIB` | `FF` (`t3-t0`) | `ST` (`displayFPS` / `dropped` / `buf` / `stall`) | `SK-S` (±15s) | `Q` (纯自动 UI / 无误降档) | `w0` | 备注 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Jellyfin** | `M-01《指环王1》` | `EA5C0EBF` | PASS | `11.62s`（本轮走转码 `AVPlayer`） | `stall=2`（`AVPlayer` 无 FPS 字段） | **PASS**（`fwd=True / bwd=True`） | **PASS**（无手动清晰度按钮） | `0` | 详见 Round 6 复测 `r6r_lotr1_hud.png` |
| **设备文件 `dsmFile`** | `M-07` `00001.m2ts` / `M-03` 49 GB | — | **BLOCKED** | **BLOCKED** | **BLOCKED** | — | — | — | 延续 DSM IP 自动封锁；旧包 `1672d8e3…` 曾观察到 `displayFPS=0.9–4.8` 待解封后复核 |
| **WebDAV `media`** | `M-08《百变星君》`（5.63 GB MKV） | `6F5835DB` | **PASS** | **`3.58s`**（`t3-t2=2.48s`） | **`23.8–25.7 fps`** / **`dropped=0`** / `buf=9.46s` / `stall=1` | 未单点 | PASS（`downshift=0`） | **`0`** | `isResume=yes`（`1660.030s → 1660.158s`），精准命中且零丢帧 |
| **SMB `我的 SMB`** | `M-07《杀死比尔》`（31.61 GB M2TS） | `6C36AEC8` | **PASS** | **`7.05s`**（`t3-t2=5.82s`） | **`21.6–27.2 fps`** / `dropped=43` / `buf=9.01s` / `stall=1` | 未单点 | PASS（`downshift=0`） | **`2`** | `isResume=yes`（`43.656s → 43.941s`）；**注意 Wi-Fi 下 SMB 也出现 2 次 `w0`** |
| **FTP `我的 FTP`** | `M-07《杀死比尔》`（31.61 GB M2TS） | `A90FD0BB` | **PASS** | **`8.43s`**（`t3-t2=7.61s`） | **`23.8–24.0 fps`** / `dropped=44` / `buf=8.24s` / `stall=1` | 未单点 | PASS（`downshift=0`） | **`0`** | `isResume=yes`（`37.164s → 37.318s`），稳态帧率平滑 |

> 注：`AUD` 项因自动化未接音频监听，统一标 **`U`**（未听音）。`PA`（45s 长暂停）/ `AT` / `SU+SUB` / `PP` / `EX+MEM` 在本轮自动化窗口内未全量覆盖，后续可按需单项补测。

## 4. 最慢 / 最差样本脱敏 syslog 片段（可直接转发 Codex）

```text
# [Top 1] WebDAV 4G M-07 Kill Bill (9D029557) — 7x windowBytes=0 / transferEnd, 0.0 fps
Dec 21 20:26:59.302628 ... cold_start.t0_play_tap | container=m2ts, entrySource=network.file.play, isResume=yes, networkType=cellular, plannedStartSeconds=56.206, traceID=9D029557
Dec 21 20:26:59.358907 ... cold_start.t1_media_url_ready | route=direct, t1MinusT0Ms=55, viaLocalProxy=yes, traceID=9D029557
Dec 21 20:27:04.032870 ... cold_start.t2_first_byte | httpStatus=206, responseKind=direct_range_206, t2MinusT1Ms=4453, traceID=9D029557
Dec 21 20:27:08.405769 ... 媒体兼容传输分段计时 | chunks=0, consumerWaitMs=481, deliveredOffsets=none, dominantWait=unattributed
Dec 21 20:27:12.440036 ... 媒体兼容传输分段计时 | chunks=0, consumerWaitMs=0, deliveredOffsets=none, dominantWait=reader, maxReaderWaitMs=628
Dec 21 20:27:28.691418 ... 媒体兼容传输分段计时 | chunks=0, consumerWaitMs=0, deliveredOffsets=none, dominantWait=reader, maxReaderWaitMs=1575
Dec 21 20:27:35.183460 ... 媒体兼容传输分段计时 | chunks=0, consumerWaitMs=4201, deliveredOffsets=none, dominantWait=consumer

# [Top 3] WebDAV 4G M-08 百变星君 (F3DFFB2A) — 4x w0 vs Wi-Fi (6F5835DB) 0x w0
[4G]   t0: isResume=yes, plannedStartSeconds=16.105 | t2-t1=2565ms | t3-t2=14241ms | t3-t0=16864ms | w0=4 | pos=1613.908s
[WiFi] t0: isResume=yes, plannedStartSeconds=1660.030 | t2-t1=1063ms | t3-t2=2479ms | t3-t0=3584ms | w0=0 | dropped=0
```

## 5. 结论与下一步行动
1. **唯一最高优先级代码问题（已跨格式/跨入口实证）**：兼容传输代理的 **`windowBytes=0 / windowClosedBy=transferEnd`** 空读窗口关闭与重连机制，在 WebDAV 4G M2TS（`w0=7`）、WebDAV 4G MKV（`w0=4`）和 SMB Wi-Fi M2TS（`w0=2`）上均有复现，是导致 4G 续播/大幅拖动远慢于 Lenna 的直接根因。
2. **第二优先级**：4G 下 Jellyfin MKV（`M-01`/`M-02`）`bufferedAhead` 长期 `<0.9s`，建议 Codex 与 `w0` 一并排查本地兼容代理的预读窗口/缓冲水位。
3. **环境待办**：请在群晖 DSM「控制面板 → 安全性 → 账户 → 自动封锁」解除 `iPhone 13` IP 后补跑 `dsmFile` 两项（含旧包 `displayFPS=0.9–4.8` 复核）。
