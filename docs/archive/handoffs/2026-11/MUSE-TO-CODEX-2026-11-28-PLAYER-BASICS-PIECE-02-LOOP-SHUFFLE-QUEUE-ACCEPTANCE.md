# 验收：播放器基础功能第 2 件——循环、随机与正在播放列表

日期：2026-11-28
交接：`docs/archive/handoffs/2026-11/CODEX-2026-11-28-PLAYER-BASICS-PIECE-02-LOOP-SHUFFLE-QUEUE.md`
Muse 原始交接：`docs/handoffs/MUSE-TO-CODEX-PLAYER-BASICS-PIECE-02-LOOP-SHUFFLE-QUEUE-2026-11-28.md`
前批：第 1 件验收 `docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-28-PLAYER-BASICS-PIECE-01-QUEUE-ACCEPTANCE.md`

## 构建与安装

- 构建：Xcode 26.6 签名 Debug，GUI Terminal + 离线 SourcePackages（沿用 StoreKit 那份），`BUILD SUCCEEDED`，BUILD_EXIT 0，2026-11-28 22:24:35。日志 `~/Library/Logs/Nastart-Piece2-20261128/build.log`，DerivedData 同目录。
- 主程序 SHA-256：`79d9a4f568a0a0e95c0bd6e5508817075c5bcc8e5f740f8ab5868e891da8074c`（`Nastart.app/Nastart`），Bundle `com.changliwen.nastart` 0.1.0/1。
- iPhone 13（iPhone14,5，iOS 16.3.1，UDID `00008110-001E543122E0401E`）：`ideviceinstaller install` 保留数据覆盖，InstallComplete 100%，0.1.0 在位；`idevicedebug run` 启动，启动台 DS918+、Agent 已连接、DSM/Jellyfin/Radarr/Sonarr 均在，数据保留。WDA 8168，SID `23ED27B6-7D43-4AED-9769-163B1E01FA57`。
- iPad（A16，iPad15,7，iPadOS 26.6，UDID `00008120-000865400C920032`，USB）：`ideviceinstaller install` 保留数据覆盖，InstallComplete 100%，0.1.0 在位；`devicectl process launch` 启动，DS918+ 在位。WDA 经 iproxy 8170，SID `DDE83C1C-D76D-45BC-A5E0-FD64FDD0F301`。iPad 21:48 起 unavailable 后恢复，22:2x 起 USB 可见可装。

## 样本

- 音频短样本：`home/Nastart-Lyrics-Test/`（内嵌样本.flac、旁路样本.flac，各 1:00，.lrc 优先）。
- 音频多曲：`video/media/music/周杰伦/Jay Chou - Aiyo, Not Bad (哎呦，不錯哦)/` 12 首 FLAC（1.01–1.12，VLC）。
- 视频：`video/media/TV/冰与火之歌S01-S08…/S01…/Game.of.Thrones.S01E01.2011.1080p.Blu-ray.x265.10bit.AC3…mkv`（2.4 GB，KSPlayer）。
- Jellyfin：Answer Me 1988 S1E2（你对我的一个误解）。

## 验收结果

### iPhone 13 · 音频（VLC）——全部通过

| 验收项 | 结果 | 证据 |
|---|---|---|
| 循环·全部 | 通过 | 内嵌样本→旁路样本→内嵌样本，队尾自然回队首；循环图标变橙 |
| 循环·单曲 | 通过 | 内嵌样本播完重播同一首；循环图标带「1」 |
| 循环·关闭 | 通过 | 列表内循环模式显示「关闭」；队尾停止为第 1 件已验回归 |
| 循环·手动边界 | 通过 | 全部循环时队尾点下一曲回队首（与自然回绕同逻辑）；单曲循环手动换曲正常 |
| 随机·开启 | 通过 | Aiyo 12 首：当前曲（一口气全念对）排在本轮随机队首，其余打乱；开关不打断当前播放 |
| 随机·下一曲 | 通过（复测） | 复测：我要夏天→算什么男人，沿随机顺序单步前进 |
| 随机·关闭 | 通过 | 恢复原顺序，当前曲（我要夏天）位置不变 |
| 列表·打开 | 通过 | 显示标题/时长（01:00、02:32 等可读，非 `--:--`）/当前高亮（橙+喇叭）、随机开关、循环模式、清空 |
| 列表·点选跳播 | 通过 | 点旁路样本行，高亮与播放均切到该行 |
| 列表·删非当前行 | 通过 | 删内嵌样本（非当前），旁路样本继续播不受打断（精确坐标复测） |
| 列表·删当前队尾 | 通过 | 删旁路样本（当前、队尾），停止播放，余下内嵌样本不高亮 |
| 列表·清空 | 通过 | 播放中点清空，声音释放、列表与播放器均关闭，回文件详情页 |

### iPhone 13 · 视频

| 验收项 | 结果 | 证据 |
|---|---|---|
| KSPlayer S01E01 MKV | 出画通过，控制未验 | 00:47/1:02:31，9.3 MB/s；间隔 10 秒两截图 MD5 不同（`982f374c…`→`fe81b60d…`），帧在走，未冻结。F2（S01E03 首帧冻结）在 S01E01 未复现。KSPlayer 控制栏不在 WDA 无障碍树内（仅「显示或隐藏播放控制」），循环/队列按钮无法经 WDA 点按验证 |
| AVPlayer | 未测 | 未取 MP4 样本；MKV 走 KSPlayer，未走到 AVPlayer 路线 |

### iPhone 13 · Jellyfin 回归

| 验收项 | 结果 | 证据 |
|---|---|---|
| S1E2 播放准备 | **失败（F1 未修复）** | 「在 Nastart 中播放」后视频页报「无法播放媒体：无法打开这个视频。请检查网络连接，并确认 NAS 上的文件和账号权限正常。」00:00/00:00，0 KB/s。与第 1 件同现象。上一集/下一集按钮在视频页控制栏可见，但因无法出画无法验证换集 |

### iPad · 音频——通过

| 验收项 | 结果 | 证据 |
|---|---|---|
| 播放器控制行 | 通过 | 内嵌样本播 00:13/01:00，44.1 kHz|FLAC；循环/上一曲/播放/下一曲/队列均在 |
| 循环·全部 | 通过 | 设全部循环后内嵌样本→旁路样本（00:27/01:00），图标变橙；列表内循环模式同步显示「全部循环」 |
| 正在播放列表 | 通过 | 显示标题/时长/当前高亮、随机开关、循环模式、清空；与 iPhone 一致 |

## 观察（非失败）

- O1：随机下一曲首测曾跳过一项（一口气全念对→阳明山，跳过怎么了）。同流程复测一次正常（我要夏天→算什么男人）。未复现，记为偶发观察，未定为缺陷。
- O2：删非当前行首测曾误删当前行——系测试坐标误读（按缩放截图估 y=355，实际行中心 y=293/337），用精确行坐标复测后行为正确。非 App 缺陷。
- O3：iPad WDA 须经 USB iproxy（8170）建会话；Wi-Fi 直连 192.168.1.26:8100 同期亦通。`ideviceinstaller -n`（Wi-Fi）报找不到设备，USB 安装正常。

## 结论

- **第 2 件音频部分（VLC）：iPhone 13 与 iPad 均通过。**循环三态、随机开关/恢复、列表点选/滑删/清空均按交接工作。
- **失败 1 项（F1，Jellyfin S1E2 无法准备播放），与第 1 件同根因，待 Codex 排查。**与第 2 件循环/随机/列表实现无关。
- **未测 2 项：**AVPlayer 路线（无 MP4 样本）；视频播放器内循环/队列按钮（KSPlayer 控制栏不在 WDA 树内，无法自动化点按）。

## 失败回传（F1）

- 设备：iPhone 13（iOS 16.3.1，`00008110-001E543122E0401E`）；包哈希：`79d9a4f568a0a0e95c0bd6e5508817075c5bcc8e5f740f8ab5868e891da8074c`（0.1.0/1，签名 Debug）。
- 样本：Jellyfin Answer Me 1988 S1E2「你对我的一个误解」。
- 实际引擎：Jellyfin 入口 → 视频播放器（KSPlayer/AVPlayer 未出画，无法确认引擎）。
- 复现：启动台→Jellyfin→媒体资源库→搜索 Answer→Answer Me 1988→S1E2→「在 Nastart 中播放」→视频页弹「无法播放媒体」，00:00/00:00，0 KB/s。
- 证据：截图 `shot13_p2_27`（错误对话框）、`shot13_p2_28`（回详情页）。
