# 播放器基础功能第 1 件 — 文件夹队列 · 真机验收

2026-11-28 · 验收人 Muse · 交接 [CODEX-2026-11-28-PLAYER-BASICS-PIECE-01-QUEUE.md](./CODEX-2026-11-28-PLAYER-BASICS-PIECE-01-QUEUE.md) · 原始交接 [MUSE-TO-CODEX-PLAYER-BASICS-PIECE-01-QUEUE-2026-11-28.md](../../../handoffs/MUSE-TO-CODEX-PLAYER-BASICS-PIECE-01-QUEUE-2026-11-28.md)

## 构建与安装

| 项目 | 结果 |
| --- | --- |
| 源码 | 当前工作区 `/Users/lagransun/workspace/Nastart`（未提交改动含队列实现） |
| 构建 | Xcode 26.6，Debug，`~/Library/Logs/Nastart-Queue-20261128/DerivedData`，BUILD SUCCEEDED 20:52:40 |
| 包内主程序 SHA-256 | `38d1ffb024b17c592524f01e6975842e7c69c0f487f015d45e90f2969ae7c624` |
| iPhone 13（00008110） | 保留数据覆盖，InstallComplete 100%，0.1.0 在位，启动正常 |
| iPad（00008120） | **未装、未测**。20:10 起 devicectl unavailable，`ideviceinstaller -n` 报 "No device found"。ping 192.168.1.26 通，疑似休眠。需用户唤醒/解锁后补测 |
| iPhone 18 | 未列入本次验收范围，未装新包（仍为 c77718ba） |

## 逐项结果（iPhone 13，包 38d1ffb0）

| # | 验收项 | 样本/条件 | 结果 | 证据 |
| --- | --- | --- | --- | --- |
| 1 | 文件夹降序，中间起播，前后顺序与文件排序一致 | Aiyo 专辑，名称降序（1.12→1.01），从 1.07《我要夏天》起播 | **通过** | 下一曲→1.06《一口气全念对》；上一曲→1.07。字幕/图片/文档（.cue/.txt/.jpg/.log）不在队列 |
| 2 | 文件夹升序，中间起播，前后顺序与文件排序一致 | 同上，名称升序（1.01→1.12），从 1.06 起播 | **通过** | 下一曲→1.07《我要夏天》；上一曲（3 秒规则）→1.06 |
| 3 | 3 秒上一曲规则 | 非队首曲目，播 >3 秒后连点两次上一曲 | **通过** | 第 1 次回到本首开头（00:31→00:01）；第 2 次进上一首。降序与升序各验一次 |
| 4 | 自然结束自动推进 | Nastart-Lyrics-Test，内嵌样本.flac（1:00）自然播完，不触碰进度条 | **通过** | 内嵌样本播完自动切到旁路样本.flac，00:12 继续播放 |
| 5 | 队尾停止 | 同上，旁路样本.flac（末曲）自然播完 | **通过** | 播至 00:59 停住，标题仍为旁路样本，不循环、不推进；10 秒后仍停在 00:59 |
| 6 | 标题与同名 LRC（缺陷修复） | 内嵌样本.flac → 旁路样本.flac | **通过** | 标题由「内嵌样本」正确变为「旁路样本」（两文件 TITLE 标签均为「内嵌样本」）；歌词由内嵌第一行/第二行切为旁路第一行/第二行（同名 .lrc 优先）。歌手、专辑、封面随曲目刷新（红封面显示） |
| 7 | 队首/队尾/单文件按钮置灰 | Lyrics-Test（2 首） | **通过** | 首曲上一曲 enabled=False；末曲下一曲 enabled=False；非边界 enabled=True |
| 8 | 锁屏与控制中心换曲 | 控制中心（锁屏未直接测，见说明） | **部分通过** | 控制中心 Now Playing 显示内嵌样本＋测试歌手＋红封面；点下一曲切到旁路样本，标题/封面随之刷新。锁屏因 WDA 无法交互未直接测，与控制中心共用同一 MPNowPlayingInfoCenter 与 remote command |
| 9 | 视频 KSPlayer | 文件浏览器，Game of Thrones S01E03 MKV（1080p x265） | **未测出结论（阻塞）** | 画面出首帧后冻结：两张 10 秒间隔截图 MD5 相同。KSPlayer 控制栏不在 WDA 无障碍树内，无法点按上一曲/下一曲、无法读进度。不能确认队列切换是否工作 |
| 10 | 视频 AVPlayer | — | **未测** | 无可用 AVPlayer 视频样本完成播放；Jellyfin 侧见 #11 |
| 11 | Jellyfin 换集入口回归 | Answer Me 1988 S1E2（Jellyfin 电视剧库） | **失败（播放准备）** | 上一集/下一集按钮在播放器内正常显示，文件夹队列按钮（上一曲/下一曲）未出现，入口分离正确。但点「在 Nastart 中播放」后报「无法播放媒体」，点下一集后报「无法准备播放」对话框，S1E2/S1E3 均无法出画面。换集按钮本身可点、会尝试切集，失败在视频准备环节 |

## 失败与观察（需 Codex / 用户定夺）

### F1. Jellyfin 视频无法准备播放（失败项 #11）
- 设备：iPhone 13；包 38d1ffb0；样本：Answer Me 1988 S1E2/S1E3（Jellyfin 电视剧库）。
- 复现：启动台→Jellyfin→媒体资源库→电视剧→Answer Me 1988→S1E2→「在 Nastart 中播放」→「无法播放媒体」；播放器内点下一集→「无法准备播放」对话框。
- 注意：此前（11 月 28 日前）同设备 Jellyfin《指环王》可正常播约 4 秒首帧。本次 S1E2/S1E3 均 00:00/00:00、0 KB/s。需排查是新包引入的回归，还是 Jellyfin 会话/token 失效（13 与 18 共用 DeviceId 互顶 token 的旧问题）或文件权限问题。

### F2. 文件浏览器 MKV（KSPlayer）首帧后冻结（阻塞项 #9）
- 设备：iPhone 13；包 38d1ffb0；样本：video/media/TV/冰与火之歌 S01/S01E03 MKV（1080p x265 Blu-ray）。
- 复现：文件详情→预览→画面出首帧（Jaime 与 Ned 对峙），随后 10 秒间隔两张截图 MD5 相同，画面不动。
- 注意：KSPlayer 控制栏不在 WDA 无障碍树内，无法用自动化点按验证队列切换。需人工或换 MP4/低码率样本复核是解码/缓冲问题还是队列问题。

### O1. DSM File Station 会话在强制退出重进后失效（观察）
- 现象：验收中途用 WDA terminate 强制退出 App 再进，文件浏览器报「无法读取此文件夹，请检查 DSM 会话与 File Station 权限后重试」，重试、重进均无效；设备页资源概况仍正常加载。iPhone 18（旧包 c77718ba，未 terminate）同期 File Station 正常；Mac 直连 DSM API 正常。
- 恢复：重装同一包 38d1ffb0（保留数据）后 File Station 恢复。推测 File Station 会话未随 Keychain 正确恢复，或强制退出后会话状态损坏。验收后续未再 terminate。

### O2. 音频 VLC 在 seek 到短曲目末尾附近后卡死（观察）
- 现象：内嵌样本.flac（1:00）在 00:05 处连点 3 次「前进 15 秒」到 00:54 后播放器暂停，点播放、后退 15 秒均无反应，时间停在 00:54；点下一曲可切到旁路样本并正常播放。
- 注意：不 seek、自然播完时自动推进正常（#4 通过）。疑似 VLC 在短文件末尾附近 seek 后缓冲/状态异常。建议 Codex 用 1 分钟样本复核 seek 行为。

### O3. 锁屏未直接测（说明）
- WDA lock 后屏幕熄灭截图全黑；unlock 直接回到 App，不经过可交互的锁屏 Now Playing 界面。控制中心已验证同一套 MPNowPlayingInfoCenter 与 remote command，锁屏表现应一致，但未逐字逐项核对。

## 结论

- **音频队列核心全部通过**：升降序、中间起播、3 秒规则、自然推进、队尾停止、标题/LRC 缺陷修复、边界置灰、控制中心换曲。
- **视频与 Jellyfin 未完成**：KSPlayer 首帧冻结致队列切换无法验证；AVPlayer 未测；Jellyfin 换集按钮在位但视频无法准备播放。
- **建议**：先由 Codex 排查 F1（Jellyfin 准备失败）与 F2（KSPlayer 冻结），再补测视频与 iPad；O1/O2 一并复核。
