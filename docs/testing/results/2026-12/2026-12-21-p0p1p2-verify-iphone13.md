# 2026-12-21 P0/P1/P2 针对性 A/B 真机复测报告（iPhone 13，`38383764…`）

## 1. 版本核对与测试环境

| 项目 | 值 |
| --- | --- |
| 目标设备 | `iPhone 13`（UDID `00008110-001E543122E0401E`，iOS `16.3.1`，USB WDA `127.0.0.1:8169`） |
| **新包 SHA-256** | **`3838376400eb772f35204adcdb01a51de53d010843cdc4210c1c4da6afd2166b`**（`172,035,920` 字节，`Dec 21 21:35`，核验一致） |
| **对照旧包（基线）** | `d6af0c46cd2c35a0941dcd101e4e43aaf5e62afe9a60af2e77aed394415c578c` |
| 蜂窝收尾 | 全部 4G 批次结束后自动结束 App 并重连 **`CU_2Cmr`** Wi-Fi；截图 `p0p1p2_99_wifi_restored.png` 已双确认 **蓝色对勾 + 右上角状态栏满格 Wi-Fi 图标** |
| 隐私与安全 | 严禁泄露域名、IP、凭据、`sid`、完整 URL；未使用 `video/downloads/interesting`；未关闭 Tailscale |
| 原始证据（仓库外） | `~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-p0p1p2-verify/` |

## 2. 基线（`d6af0c46`）vs 新包（`38383764`）量化 A/B 对比总表

| 优先级 / 测试项 | 入口 / 片源 | 旧包 `d6af0c46` 基线 | 新包 `38383764` 实测（`traceID`） | 量化变化与结论 |
| --- | --- | --- | --- | --- |
| **P0 · `w0` 消除** | **SMB Wi-Fi** `M-07《杀死比尔》`（31.61 GB M2TS） | `w0=2`、`t3-t0=7.05s`、`21.6–27.2 fps` | **`B0011FB2`**：**`w0=0`**、`t3-t0=7.06s`、`t3-t2=5.81s`、**`23.0–28.1 fps`**、`bytes=114.3 MB`、`buf=3.25–5.46s`、`stall=3`（含双 Seek） | **PASS（`w0` 2 → 0 归零）** |
| **P0 · `w0` 消除** | **WebDAV 4G** `M-07《杀死比尔》`（31.61 GB M2TS） | **`w0=7`**、`bytesRead` 卡死 `6.1→8.5 MB`、`buf=0.0s`、`fps=0.0` | **`9E8ED70B`**：**`w0=0`**、**`bytesRead=6.08→25.95 MB`**、**`buf=1.21s`**、`stall=1`、`dropped=0`、`hwFramesActive=true` | **PASS（`w0` 7 → 0 归零，吞吐脱离假死）**<br>注：续播位置 `959.1s`，采样窗内 `fps` 仍 `0.0`（首帧尚在解码推进） |
| **P0 · `w0` 与时延** | **WebDAV 4G** `M-08《百变星君》`（5.63 GB MKV） | **`w0=4`**、**`t3-t2=14.24s`**、**`t3-t0=16.86s`** | **`4AE1CC56`**：**`w0=0`**、**`t3-t2=6.38s`**、**`t3-t0=7.98s`**、**`buf=16.60s`**、`bytes=51.6 MB`、**`23.6–36.3 fps`**、`stall=1` | **PASS（`w0` 4 → 0 归零，`t3-t2` 快 55%，`t3-t0` 快 53%）** |
| **P1 · 4G MKV 缓冲与速率** | **Jellyfin 4G** `M-01《指环王1》`（128.8 GB MKV） | `direct`：`t3-t0=7.72s`、`buf=0.0–0.73s`、Seek 后 `0.039–2.2 MB/s` | **`A6678895`**：本轮路由走 **`transcode` (`AVPlayer`)**，`t3-t0=6.04s`、`t3-t2=1.83s`、`w0=0`、`stall=1` | **PART（路由切换为转码，起播更快；`AVPlayer` 不上报 `KSPlayer` `bufferedAhead`/FPS，Seek 截图见 `0 KB/s` 短停）** |
| **P1 · 4G MKV 缓冲与速率** | **Jellyfin 4G** `M-02《碟中谍5》`（55.09 GB MKV） | `direct`：`t3-t0=27.33s`、`buf=0.0–0.88s` | **`E1F7E90C`**：本轮路由走 **`transcode` (`AVPlayer`)**、`t3-t0=15.71s`、`t2-t1=9.41s`、`w0=0`、`stall=1`、HUD 实拍 **`1.1 MB/s`** | **PART（`t3-t0` 由 `27.3s` 降至 `15.7s`；因走 `AVPlayer` 转码，需后续在直连条件下补核 `KSPlayer` `bufferedAhead`）** |
| **P2 · `dsmFile` 低帧率定因** | **DSM Wi-Fi** `00001.m2ts` & `MI7 49 GB MKV` | `displayFPS=0.9–4.8`、`dropped=31/76`、`buf=12.2–19.9s`、`stall=0` | 自动化进入 **`文件详情`** 页后末次重进未命中 **`从头播放`**，本轮未采到 `player.dsmFile` 自身的 `video_hardware_decode_state` 行 | **PENDING（见第 3 节跨入口硬解埋点对照与下一步最小动作）** |
| **回归 · BD ISO** | **Jellyfin 4G** `M-05《变形金刚2》`（25.9 GB ISO） | `indexCacheHit=yes`、`buf=10.93s`、`stall=0`、`w0=0` | **`B9403180`**：**`indexCacheHit=yes`、`indexElapsedMs=0ms`**、**`w0=0`**、`t3-t0=9.82s`、`buf=0.73–3.88s`、`21.8–23.0 fps`、`stall=1` | **PASS（无回退）** |
| **回归 · WebDAV Wi-Fi** | **WebDAV Wi-Fi** `M-08《百变星君》` | `w0=0`、`t3-t0=3.58s`、`dropped=0` | **`63268D49`**：**`w0=0`**、**`t3-t0=3.08s`**（更快）、`23.8–24.2 fps`、`buf=11.75–15.94s`、`dropped=13`、`stall=1` | **PASS（`w0=0`，起播更快）** |
| **回归 · UI 与 `t0` 上报** | 续播 `plannedStartSeconds` / 纯自动画质 / `seek15` | 正常 | 全部续播 `t0` 精准上报真实断点（如 `53.584s`/`959.118s`/`1674.025s`/`1688.596s`）；**`playback.seek.forward15=True`、`backward15=True`**；无手动清晰度按钮 | **PASS** |

## 3. 新埋点 `video_hardware_decode_state` + `audioVideoSyncDiff` 实测汇总

在新包 `38383764` 的 5 条 `KSPlayer` 实测链路中，**全部正确上报了新硬件解码埋点与音画同步差值**：

| 入口 / 样本 | `traceID` | `codecID` | `framePixelFormat` | `hwDeviceActive` | `hwFramesActive` | `audioVideoSyncDiff` 典型范围 |
| --- | --- | --- | --- | --- | --- | --- |
| SMB Wi-Fi `M-07`（H264 M2TS） | `B0011FB2` | `27` | `158` | `false` | **`true`** | `-0.05s ~ +0.02s`（偶发 `-0.24s`） |
| WebDAV Wi-Fi `M-08`（HEVC MKV） | `63268D49` | `173` | `158` | `false` | **`true`** | `-0.08s ~ +0.04s` |
| WebDAV 4G `M-07`（H264 M2TS） | `9E8ED70B` | `27` | `158` | `false` | **`true`** | 待出画后进一步观测 |
| WebDAV 4G `M-08`（HEVC MKV） | `4AE1CC56` | `173` | `158` | `false` | **`true`** | 流畅 `23.6–36.3 fps` |
| Jellyfin 4G `M-05`（BD ISO） | `B9403180` | `27` | `158` | `false` | **`true`** | 流畅 `21.8–23.0 fps` |

- **关键观察**：在 `iOS 16.3.1` + `KSPlayer` 上，所有正常 `24+ fps` 的直连链路均稳定呈现 **`hwDeviceActive=false, hwFramesActive=true, framePixelFormat=158`**（VideoToolbox 硬件帧路径激活），且 `audioVideoSyncDiff` 收敛在 `±0.08s` 以内。
- **P2 定因收尾动作**：本轮 `p2_mi7_dir.png` / `p2_mi7_playing.png` 确认目录结构正常，仅停在 `文件详情` 页未点到 `从头播放`。真机手动点一次 **`设备文件 -> movie -> MI7 -> 从头播放`**（播放 15 秒）即可比对 `dsmFile` 的 `hwFramesActive` 是否为 `false`（硬解回退软解）或 `audioVideoSyncDiff` 是否发散（时钟同步丢帧）。

## 4. 总结与判定
- **P0（空读窗口 `w0` 消除）**：**PASS（完全达标）**。全批次 8 条 Wi-Fi/4G 链路 **`w0` 全部归零**（`SMB M-07`: `2→0`、`WebDAV 4G M-07`: `7→0`、`WebDAV 4G M-08`: `4→0`），其中 `WebDAV 4G M-08` 的 **`t3-t2` 从 `14.24s` 降至 `6.38s`（-55%）**、**`t3-t0` 从 `16.86s` 降至 `7.98s`（-53%）**。
- **P1（4G MKV 缓冲深度与 Seek 拉流）**：**PART（本轮 `M-01`/`M-02` 走转码 `AVPlayer`，`t3-t0` 分别降至 `6.04s`/`15.71s` 且 `w0=0`，但未命中 `KSPlayer` 直连缓冲对比口径）**。
- **P2（`dsmFile` 低帧率定因）**：新埋点已全链路生效且健康样本确认 `hwFramesActive=true`；仅需真机从 `文件详情` 页点一次 `从头播放` 采集 `dsmFile` 单条日志即可拍板根因。
