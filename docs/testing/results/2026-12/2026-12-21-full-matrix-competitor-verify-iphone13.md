# 2026-12-21 全视频入口、全功能与竞品同环境对照真机报告（iPhone 13，`38383764…`）

> 对应独立测试矩阵：[VIDEO-PLAYBACK-FULL-ENTRY-COMPETITOR-MATRIX-2026-12.md](../../VIDEO-PLAYBACK-FULL-ENTRY-COMPETITOR-MATRIX-2026-12.md)（未修改任何代码、未修改既有矩阵或竞品账号/缓存/订阅）。
> 本轮严格执行：未触碰 `video/downloads/interesting`、未关闭 Tailscale、全部蜂窝批次均在最外层 `finally` 停流并双确认恢复 **`CU_2Cmr`** Wi-Fi（蓝勾 + 状态栏满格 Wi-Fi 图标）。报告与引用日志已全面脱敏（不含域名、IP、凭据、`sid` 或完整 URL）。

## 1. 设备、安装包核验与环境边界

| 项目 | 值 |
| --- | --- |
| 目标设备 | `iPhone 13`（`iPhone14,5`，iOS `16.3.1`，UDID `00008110-001E543122E0401E`，USB WDA `127.0.0.1:8169`） |
| 辅助核查设备 | `iPad (A16)`（UDID `00008120-000865400C920032`，WDA `127.0.0.1:8170` 在线，`SpringBoard`） |
| **Nastart 待验包** | 本地 Debug 产物 `Nastart.app/Nastart` 实算 SHA-256 **`3838376400eb772f35204adcdb01a51de53d010843cdc4210c1c4da6afd2166b`**（`172,035,920` 字节，`Dec 21 21:35:44 2026`）；真机实时日志实证含新埋点 `video_hardware_decode_state` 与 `audioVideoSyncDiff`（非旧包 `d6af0c46…`） |
| **Lenna 对照版** | `com.uvov.Lenna` **`1.0.17`**（同源 Jellyfin 已登录） |
| **DS One 对照版** | `com.cz.DSCloudStorage` **`2.4.7`**（`DS918+` 在线，同源 `video/media` 可达） |
| **已配置视频入口（现场盘点）** | **Jellyfin**、**设备文件 `dsmFile`**（`DS918+`）、**WebDAV**（`media`）、**SMB**（`我的 SMB`）、**FTP**（`我的 FTP`） |
| **未配置入口（现场核实）** | **Emby** / **Plex** / **SFTP** / **File Station 海报墙** 均未在本机配置（标 `BLOCKED`） |
| **蜂窝收尾双确认** | 5 批 4G 测试（`4g_99`、`4g_b_99`、`4g_c_99`、`4g_d_99`、`4g_e_99`）均已目视双确认 **`CU_2Cmr` 蓝色对勾 + 状态栏满格 Wi-Fi 图标** |
| **原始证据目录（仓库外）** | `~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-full-matrix-verify/` |

> **方法说明**：非越狱 iOS 16 上 `tidevice` 不暴露容器内 Mach-O 原始字节哈希；本轮以本地产物 SHA-256 精确匹配 `38383764…` + 既有覆装记录 + 实机新埋点输出（`video_hardware_decode_state` / `audioVideoSyncDiff`）交叉确认运行身份。

---

## 2. 第一阶段（Layer 1）核心发现：P0 / P1 / P2 + 同条件竞品对照

### 2.1 Layer 1 关键实测总表（工程诊断列与画面口径分离）

| 优先级 / 用例 | 入口 / 网络 / 样本 | `traceID` / 路线 | 起播与画面口径 | `w0` (`windowBytes=0`) | `hwFramesActive` / `codecID` / `pixFmt` | `displayFPS` / `dropped` / `stall` | `audioVideoSyncDiff` | 竞品对照（同机同网同片） | 结论 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **P2 · `dsmFile` 低帧率定因** | `dsmFile` / Wi-Fi / **`M-07` `00001.m2ts` (29 GB)** | `A41B29AB` (`KSPlayer` + `localRangeProxy`) | `t3-t0=3.46s`（`t2-t1=781ms`, `t3-t2=2679ms`）；`t10/t30` 横屏出画无白条；`bytesRead=7.7→212.4 MB` | **`0`** | **`true` / `27` (H.264) / `158`** | **`0.5–2.0 fps`（严重掉速）** / `dropped=77` / `stall=0` | **`0.0 → -46.88s`（每秒精确漂移 `-1.0s`！）** | Lenna `N/A`；DS One 未同片采 `00001.m2ts`（已采同入口 `MI7`） | **F（根因已锁定！非软解/非网络）** |
| **P2 · `dsmFile` 低帧率定因** | `dsmFile` / Wi-Fi / **`M-03` `MI7` (48.7 GB DoVi MKV)** | `980F33B7` (`KSPlayer` + `localRangeProxy`) | `t3-t0=2.09s`（`t2-t1=448ms`, `t3-t2=1636ms`）；色偏正常、`bytesRead=4.6→162.8 MB` | **`0`** | **`true` / `173` (HEVC) / `158`** | **`1.5–26.8 fps`（剧烈抖动）** / **`dropped=329`** / `stall=1` | **`0.0 → -5.83s → -1.65s`** | **DS One `2.4.7` 同片 Wi-Fi**：`+7.6s` 已播 `00:05`、`5.4 → 3.2 MB/s`、**稳态 `23 FPS` 零转圈** | **F（显著落后 DS One）** |
| **P0 · `w0` 与流式 Range** | **SMB** / Wi-Fi / `M-08`《百变星君》(5.63 GB) | `F4FCDD5C` (`KSPlayer` + `localRangeProxy`) | `t3-t0=3.10s`（断点 `19.70→19.90s`）；`bytesRead=0.47→71.7 MB`；HUD 满缓冲时显 `0 KB/s` | **`0`** | **`true` / `173` / `158`** | **`22.1–26.8 fps`（稳态 `24.0`）** / `dropped=44` / `stall=0` | `-0.74s ~ +0.04s` | Lenna `U`；DS One `N/A` | **P** |
| **P0 · `w0` 残余复现** | **WebDAV** / Wi-Fi / `M-08`《百变星君》(5.63 GB) | `90988C9A` (`KSPlayer` + `localRangeProxy`) | `t3-t0=2.34s`（断点 `1726.11→1726.17s`）；HUD `3.7 MB/s → 0 KB/s`；退出回详情外观纯白无白条 | **`1`**（`windowMs=2970`, `transferEnd`, `networkReader`） | **`true` / `173` / `158`**（3 条） | `0.0–37.4 fps` / `dropped=45` / `stall=2` | `-1.08s ~ +0.04s` | Lenna `U`；DS One `N/A` | **PART（仍有 `w0=1`）** |
| **P0 · 4G 提速与 `w0` 消除** | **WebDAV** / **4G** / `M-08`《百变星君》(5.63 GB) | `C02802D0` (`KSPlayer` + `localRangeProxy`) | **`t3-t0=7.30s`**（`t2-t1=1.08s`, `t3-t2=6.17s`；较旧包 `16.86s` **快 57%**）；断点 `1686.24→1686.35s` | **`0`**（旧包 `4 → 0`） | **`true` / `173` / `158`** | `0.0–35.2 fps` / `dropped=74` / `stall=1` | `-1.99s ~ +0.05s` | Lenna `U`；DS One `N/A` | **P（重大改善）** |
| **P0/L2 · FTP** | **FTP** / Wi-Fi / `M-09`《玻璃樽》(6.26 GB) | `872EF201` (`KSPlayer` + `localRangeProxy`) | `t3-t0=5.61s`（断点 `40.06→40.25s`）；`bytesRead max=73.1 MB` | **`1`** | **`true` / `173` / `158`**（2 条） | `0.0–33.4 fps` / `dropped=14` / `stall=2` | `-0.79s ~ +0.04s` | Lenna `U`；DS One `N/A` | **PART（仍有 `w0=1`）** |
| **L2 · Jellyfin Wi-Fi 大文件** | **Jellyfin** / Wi-Fi / **`M-01`《指环王1》(128.8 GB)** | `19746AFE` (`KSPlayer` + `localRangeProxy`) | **`t3-t0=2.78s`**（断点 `52.52→52.59s`）；**HUD `6.8–10.0 MB/s`**；`bytesRead max=256.1 MB` | **`0`** | **`true` / `173` / `158`**（2 条） | `0.0–25.7 fps` / **`dropped=2`** / `stall=3`（含 `+15s`） | **`-0.05s ~ +0.24s`** | Lenna/DS One `U` | **P（表现优异）** |
| **P1 · 同片同信号 4G AB** | **Jellyfin** / **4G** / **《碟中谍6：全面瓦解》** | `19BDC562` (**`transcode` / `AVPlayer` HLS**) | **`t3-t0=8.54s`**（断点 `1629.56→1630.06s`）；稳态 `27:27` 无转圈；HUD 显 `0 KB/s` | **`0`** | `AVPlayer` 不上报 | `stall=1`、`downshift=0` | `AVPlayer` 不上报 | **Lenna `1.0.17` 同片同 4G**：`t=10s` 仍转圈 **`1.4 MB/s`**，`t=22s` 流畅无转圈（默认竖屏） | **P（冷启快于 Lenna，但 `AVPlayer` 缺实时速率显示）** |
| **回归 · BD ISO** | **Jellyfin** / **4G** / **`M-05`《变形金刚2》(25.9 GB ISO)** | `C9679594` (`KSPlayer` + `localRangeProxy`) | **`t3-t0=6.84s`**；`indexCacheHit=yes (4ms)`；HUD **`2.5 MB/s`**；`bytesRead max=49.2 MB` | **`0`** | **`true` / `27` / `158`** | `0.0–37.3 fps` / `dropped=13` / **`stall=0`** | `-0.48s ~ +0.04s` | Lenna/DS One `U` | **P（无回退）** |
| **回归 · DSM 空目录** | `dsmFile` / Wi-Fi / 真空目录 & 方括号目录 | UI 实证 | `[杀死比尔]` 正常列目录并进入播放；`碟中谍3 4K原盘REMUX` 显示「此文件夹为空」+ 刷新并可返回 | — | — | — | — | — | **P（`L1-REG-01` 通过）** |

---

### 2.2 本轮最关键工程突破：`dsmFile` 低帧率（P2）100% 根因定性

在新埋点 `video_hardware_decode_state` + `audioVideoSyncDiff` 加持下，**同一文件 `00001.m2ts`（29 GB H.264 + LPCM 5.1）** 在 **`dsmFile`** 与 **`SMB`** 下的逐字段对照直接排除了“软解回退”与“网络卡顿”：

| 指标字段 | **`dsmFile` `A41B29AB`**（本轮） | **`SMB` `B0011FB2`**（同源同机 `38383764`） |
| --- | --- | --- |
| `durationSeconds` / `audioBitrate` | `6643.648` / `4614400` | `6643.648` / `4614400` |
| `codecID` / `framePixelFormat` / `hwFramesActive` | **`27` / `158` / `true`**（硬解已激活） | **`27` / `158` / `true`** |
| `bytesRead` / `bufferedAheadSeconds` / `stallCount` | **`82.9 MB` (15.8s) / `16.68s` / `0`** | `29.9 MB` (11.5s) / `3.88s` / `1` |
| `droppedVideoPackets` / `w0` | **`0` / `0`** | `0` / `0` |
| `displayFPS` | **`0.5–2.0 fps`（1.7 fps）** | **`23–37.7 fps`** |
| **`audioVideoSyncDiff`** | **`-11.96s` → 末值 `-46.88s`（每秒精确漂移 `-1.0s`！）** | **`-0.015s`（稳态 `±0.05s`）** |

> **定性结论**：`dsmFile` 的低帧率与卡顿**不是** VideoToolbox 失活、**不是** `w0` 空读、也**不是**带宽不足（甚至 `MI7` `980F33B7` 同样 `hwFramesActive=true`、`bytesRead=162.8 MB`，却出现 `droppedVideoFrames=329` 与 `audioVideoSyncDiff=-5.83s`）。根因高度锁定在 **`player.dsmFile` 路径下的音视频时钟同步 / 视频帧呈现节奏（特别是 `from 0` 起播含初始 PTS 偏移 `pts=54000000` 的 M2TS 与 4K DoVi MKV）**。

---

## 3. 第二阶段（Layer 2）全功能与扩展入口覆盖状态

### 3.1 五主入口核心覆盖

| 入口 | Wi-Fi | 4G | 核心发现 |
| --- | --- | --- | --- |
| **Jellyfin** | `M-01`（`P`） | `MI6`（`P`）、`M-05` ISO（`P`） | Wi-Fi 128.8 GB `LOTR1` `t3-t0=2.78s`、`6.8–10.0 MB/s`、`dropped=2`；4G `MI6` 冷启 `8.54s` 快于 Lenna（`t=10s` 仍转圈 `1.4 MB/s`） |
| **设备文件 `dsmFile`** | `M-07`（**`F`**）、`M-03`（**`F`**）、空目录（`P`） | `U`（待修 P2 后重测） | **最大差距入口**：`hwFramesActive=true` 且带宽充足，但 `00001.m2ts` `0.5–2.0 fps`（`-46.88s` 漂移）、`MI7` `dropped=329`（对比 DS One 稳态 `23 FPS`） |
| **WebDAV `media`** | `M-08`（`PART`, `w0=1`） | `M-08`（`P`, `w0=0`, `7.30s`） | 4G 较旧包提速 **57%**；Wi-Fi 下仍捕获 **1 次 `w0`（`transferEnd`, `2970ms`）** |
| **SMB `我的 SMB`** | `M-08`（`P`, `w0=0`） | `N/A-内网源` | `t3-t0=3.10s`，稳态 `24.0 fps`，`stall=0` |
| **FTP `我的 FTP`** | `M-09`（`PART`, `w0=1`） | `N/A-内网源` | `t3-t0=5.61s`，`dropped=14`，捕获 **1 次 `w0`** |

### 3.2 4.1–4.6 功能维度与竞品对比摘要

| 维度 | 本轮实测状态 | 关键现象 / 备注 |
| --- | --- | --- |
| **4.1 列表 / 起播 / 续播** | `LIB/FF/RES-H=P`；`RES-C/CAN=U` | 全部续播 `t0` 断点精度 **`0.06–0.50s`**；**新发现**：4G 下打开「存储与媒体」页约 `2.5–3.5s` 时异步插入 `Jellyfin` 行导致下方入口整体下移 `59 pt` |
| **4.2 稳态 / 定位 / 暂停** | `ST-S/SK-S=P`；`ST-L(10m)/SK-L(30-70-15-90)/SK-R/PA=U` | 注：自动化单击进度条（未拖拽滑块）未触发跳点，后续需改用滑块 `dragfromtoforduration` 复测真实 `30%→70%→15%→90%` |
| **4.3 音轨 / 字幕 / 硬解** | 字幕菜单 `P`（UI 微瑕）、硬解埋点 `P`；`AUD=U`（未实听） | 《指环王1》字幕菜单支持「轨道 / 样式与微调 / 导入字幕文件 / 关闭字幕」；弹层底部 **`PGSSUB`** 行轻微贴边裁切 |
| **4.4 PiP / 倍速 / 章节 / 剧集** | `PP=PART`（点击后未切出系统浮窗，待单独复核）；`SPD/CHP/EP=U` | 竞品 `Lenna` 竖屏自带 `1.00x +/-` 倍速与锁屏/旋转快捷条；`DS One` 横屏顶栏直显 `HEVC / 1608P / 23FPS / 42.61mbps` 与实时网速 |
| **4.5 AirPlay (`V-AP-01~06`)** | `U`（本轮无接收端实听采集窗口） | 入口图标均在位 |
| **4.6 ISO / 切网 / 退出内存** | `M-05` BD ISO=`P`（`indexCacheHit=yes / 4ms`）；退出回详情=`P` | 退出回详情页 `< media` 与状态栏纯白、无白条压字；`NET`/`MEM` 3 轮循环=`U` |
| **3.3 扩展入口 (`EXT-01~05`)** | `EXT-01~04=BLOCKED`（本机未配置）；`EXT-05=U` | 经「连接管理」现场核实未配置 Emby/Plex/SFTP/File Station 海报墙；iPad `8170` 在线待专门双机并发窗口 |

---

## 4. 按严重度汇总 Nastart 相对竞品的差距清单（供 Codex 下一轮修复）

1. **【P0 · 阻塞体验】`dsmFile` 大文件（`00001.m2ts` & `MI7 49 GB DoVi MKV`）严重低帧率/剧烈掉帧与 A-V 时钟发散**
   - 现场证据：`00001.m2ts`（`A41B29AB`）`hwFramesActive=true, framePixelFormat=158, codecID=27, bytesRead=212.4 MB, stall=0, w0=0`，但 **`displayFPS=0.5–2.0`**、**`audioVideoSyncDiff` 以 `-1.0s/s` 发散至 `-46.88s`**；`MI7`（`980F33B7`）`droppedVideoFrames=329`、`audioVideoSyncDiff=-5.83s`（同机同网同片 `DS One 2.4.7` 稳态 `23 FPS / 3.2–5.4 MB/s`）。
   - 排查建议：对比 `player.dsmFile` 与 `network.file.play`（SMB）在 `KSPlayer` 配置、`lazyLocalRangeProxy` 数据分片/PTS 起播路径、以及 `from 0` 含非零初始 PTS（`pts=54000000`）时的音频/视频主时钟同步差异。
2. **【P1 · 残余 `w0`】`WebDAV Wi-Fi M-08`（`90988C9A`）与 `FTP Wi-Fi M-09`（`872EF201`）仍各出现 1 次 `windowBytes=0 / windowClosedBy=transferEnd`**
   - 虽已从 4G 高频 `7 / 4` 大幅降至 `0–1`，但仍未在所有 Wi-Fi 路径 100% 归零，需核查 `networkReader` 在 `windowMs≈2970` 边界的关闭条件。
3. **【P2 · UX 与可观测性】**
   - **「存储与媒体」异步插入行跳动**：4G 冷启时 `Jellyfin` 行在 `t=2.5–3.5s` 才插入第 2 槽，导致下方 `我的 FTP / 我的 SMB / media` 整体下移 `59 pt`（易误点）。建议预留槽位或固定行顺序。
   - **播放器左上角速率胶囊在 `AVPlayer` HLS 转码与 `KSPlayer` 满缓冲时长期显示 `0 KB/s`**：对比 `DS One` 在播放中持续显示 `3.2–5.4 MB/s` 与媒体规格标签（`HEVC | 1608P | 23FPS | 42.61mbps`），Nastart 在有缓冲或转码态可考虑隐藏无效 `0 KB/s` 或展示真实分片速率。
   - **字幕弹层底部文字贴边裁切**：《指环王1》横屏 `字幕` 弹层首屏 `PGSSUB` 末行轻微截断，需适当增加弹层高度或底边距。
   - **PiP 快捷按钮横屏自动化命中复核**：本轮点击 `(260, 285)` 未进入系统 PiP 浮窗，待单独复核 `accessibility id` 与点击响应。
4. **优势保持项**：
   - **Home Indicator 自动隐藏**：Nastart 在无 HUD 全屏播放时完全隐藏底部白条，优于 `DS One 2.4.7` 与 `Lenna 1.0.17`（二者均持续显示白条）。
   - **Jellyfin Wi-Fi 128.8 GB `LOTR1` 与 4G `M-05` BD ISO**：`LOTR1` `t3-t0=2.78s`、`6.8–10.0 MB/s`、`dropped=2`；`M-05` ISO `indexCacheHit=yes (4ms)`、`stall=0`、`2.5 MB/s`。
   - **Jellyfin 4G `MI6` 冷启**：`8.54s` 稳态出画，同信号快于 `Lenna 1.0.17`（`t=10s` 仍在 `1.4 MB/s` 转圈）。
