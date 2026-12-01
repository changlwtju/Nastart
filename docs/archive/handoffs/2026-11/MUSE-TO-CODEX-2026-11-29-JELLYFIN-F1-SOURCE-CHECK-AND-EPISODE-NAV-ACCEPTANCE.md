# 验证：Jellyfin F1 片源核对 + 健康剧集上一集/下一集

日期：2026-11-29
依据：`docs/archive/handoffs/2026-11/CODEX-2026-11-29-JELLYFIN-ANSWER-ME-1988-F1.md`
前批：第 2 件验收 `docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-28-PLAYER-BASICS-PIECE-02-LOOP-SHUFFLE-QUEUE-ACCEPTANCE.md`

## 一、DSM 片源核对——未找到可恢复的健康副本

Codex 结论为源文件损坏（S1E2/S1E3 首四字节非 EBML 头，FFmpeg 报 `EBML header parsing failed`）。本轮按交接核对 DSM 是否有可恢复的片源快照或健康副本。

### 核对结果（均经 Mac 挂载的 SMB 共享只读核查）

| 位置 | 结果 |
|---|---|
| video 共享 `#snapshot` | 不存在。home/photo/drive/docker 四共享亦无 `#snapshot`。DSM Snapshot Replication 未在任一共享启用（或快照不经 SMB 暴露），无法经 SMB 恢复 |
| video 共享 `#recycle`（回收站） | 仅 `desktop.ini`，无已删的 Answer Me 1988 文件 |
| `downloads/radarr`、`downloads/incomplete` | 为空；全 video 共享搜 `*Answer*1988*` 除 `media/TV` 原目录外无任何副本 |
| 定时备份 `/volume2/Backup` | 备份脚本只备 photo/homes/drive/docker，**不备影音**，无片源副本 |
| qBittorrent（Mac） | Mac 无 qBittorrent 应用与进程；Codex 已查 NAS 侧在位任务无对应副本 |

### 整季损坏确认（本轮复核，与 Codex 一致）

`media/TV/Answer Me 1988/Season 1/` 20 集 MKV 首四字节（健康应为 `1a45dfa3`）：

- S01E01 `c49c8e42`、S01E02 `c6e10d77`、S01E03 `98849a1a`、S01E04 `2b3d5ffb`、S01E05 `f37e115d`、S01E06 `6af8f2f6`、S01E07 `1f18d71c`、S01E08 `ed33d5a8`、S01E09 `0bc28dfc`、S01E10 `62c9306d`
- S01E11 `b78db71b`、S01E12 `336ba0bf`、S01E13 `eb0b6368`、S01E14 `0b90c564`、S01E15 `aca2c663`、S01E16 `9526abb5`、S01E17 `196f7beb`、S01E18 `253e05ea`、S01E19 `0dc5ebdc`、S01E20 `9e7fabd1`

**20 集全部损坏，无一集 EBML 头正常。** 不是单集问题，是整季源文件损坏。

### 剩余恢复路径（需用户动手，Muse 无 DSM 凭据）

1. DSM 界面核查 Snapshot Replication：若 DSM 里实际配了快照计划但快照目录不经 SMB 暴露，需用户在 DSM「Snapshot Replication」里看 video 共享有无快照可恢复。
2. 重新下载该季（Radarr/qBittorrent），覆盖原文件后重新刮削。

**在健康副本到位前，Answer Me 1988 S1E2/S1E3 的出画与换集验证无法进行。** 找到副本后的验证步骤不变：先 ffprobe 确认视频+音频轨、再 Jellyfin 网页端出画、最后 iPhone 13 复验同名两集。

## 二、健康连续两集独立验证上一集/下一集——通过

等待片源期间，用健康的《冰与火之歌》S01E01/S01E02（Jellyfin 入口）独立验证剧集换集。

- 设备：iPhone 13（iOS 16.3.1，`00008110-001E543122E0401E`）；实装包 `com.changliwen.nastart` 0.1.0，SHA-256 `79d9a4f568a0a0e95c0bd6e5508817075c5bcc8e5f740f8ab5868e891da8074c`（第 2 件同包，安装后未重建）。
- 实际引擎：**KSPlayer**，`playMethod=directPlay`，`routeKind=localRangeProxy`，`pathExtension=mkv`（同窗日志确认，见下）。

| 验收项 | 结果 | 证据 |
|---|---|---|
| S1E1 出画 | 通过 | 凛冬将至，01:04/1:01:37，10.4 MB/s，帧在走 |
| 下一集 S1E1→S1E2 | 通过 | 点下一集后标题变 国王大道，00:15/55:17，片头字幕 MARK ADDY |
| S1E2 出画 | 通过 | 国王大道，00:13/55:17 起播，帧在走 |
| 上一集 S1E2→S1E1 | 通过 | 点上一集后标题变回 凛冬将至，00:12/1:01:37 |
| S1E1 上一集置灰 | 通过 | S1E1 时上一集按钮置灰（无上一集）；S1E2 时上一集恢复可用 |

### 操作说明（KSPlayer 控制栏不在 WDA 树内）

横屏 844×390 points，控制栏按钮坐标经视觉定位确认：上一集 (97, 286)、暂停 (166, 286)、下一集 (234, 286)。须先点 (422, 184) 唤出控制栏，再在同一次操作内点换集按钮——控制栏数秒后自动隐藏，隔次点按会只唤出控制栏而不触发换集。本轮前两次换集点按因坐标估读偏右（误点 296/202）未生效，纠正坐标后两次均一次成功，非 App 缺陷。

## 三、同窗脱敏日志（2026-11-29 07:32，iPhone 13，S1E2 播放中）

```
[2026-11-29 07:32:36] INFO 媒体播放 - diagnostics.playback.next.telemetry_sample
  | engine=KSPlayer, enginePlaybackState=playing, playMethod=directPlay,
  | routeKind=localRangeProxy, currentSeconds=71.945, durationSeconds=3317.376,
  | displayFPS=24.0, droppedVideoFrames=19, networkClass=wifi,
  | playbackTraceID=***, planID=***, routeID=***
[2026-11-29 07:32:29] INFO 媒体播放 - 已提交 Jellyfin 播放进度
  | isPaused=false, phase=progressed, positionTicks=649479999,
  | reportingScheme=https, reportingPort=8097,
  | target=https://***:8097, playbackTraceID=***
[2026-11-29 07:32:33] INFO 媒体播放 - 媒体兼容传输已结束
  | pathExtension=mkv, proxyKind=mediaRange, bytes=10589152,
  | effectiveBps=6302356, playbackTraceID=***
```

（trace/plan/route/report ID 与域名已脱敏。durationSeconds 3317.376 = 55:17，与 S1E2 片长一致；positionTicks 649479999 ≈ 65 秒，与 S1E2 播放进度一致。）

## 结论

- **DSM 无可恢复副本**：快照未启用（SMB 侧）、回收站空、下载目录空、备份不含影音。整季 20 集全部 EBML 头损坏。恢复需用户在 DSM 界面复核快照或重新下载。
- **剧集换集逻辑本身正常**：健康连续两集上，上一集/下一集双向均一次成功，引擎 KSPlayer 直播（directPlay）。F1 的「无法准备播放」确为源文件损坏所致，与换集逻辑、播放 URL、账号令牌无关。
- **待办**：健康副本到位后，按交接顺序补验 Answer Me 1988 S1E2 出画 → 切 S1E3 → 回传包哈希/引擎/首帧/日志。
