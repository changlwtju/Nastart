# 播放器基础功能第 4 件 — 音频断点续播 · 实现与双机验收

2026-11-29 · 负责：Antigravity · 需求基线：[PLAYER-BASICS-BREAKDOWN.md](../../../project/PLAYER-BASICS-BREAKDOWN.md)

## 实现

1. **复用本地断点存储（[LocalPlaybackResumeStore.swift](../../../../ios/Nastart/Nastart/Playback/Core/LocalPlaybackResumeStore.swift)）**：
   - 新增 `initialTimeline(for:playsFromBeginning:)`，在非从头播放且已存有效进度（`positionSeconds > 0 && durationSeconds > 0`）时计算归一化 `initialPosition` 与 `durationSeconds`；`playsFromBeginning == true` 返回 `(0, nil)`。
2. **DSM 文件详情与队列准备（[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)）**：
   - `fileResumeKey` 扩展支持 `file.kind == .audio`，使用与视频相同的 `server + account + path + byteLength + modifiedAt` 身份哈希。
   - `FileDetailView` 在音频已有断点时主按钮显示「继续播放」（`audio.player.continue`），并附带「从头播放」（`player.play_from_beginning`）按钮。
   - `makeMediaPlayback` 为 `.audio` 填入 `localResumeKey`、`initialPosition` 与 `totalDurationSeconds`。
3. **音频播放会话持久化与恢复（[AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)）**：
   - `AudioPlaybackTrack` / `AudioPlaybackSession` 支持注入 `LocalPlaybackResumeStore`（默认 `.shared`）。
   - `syncState()` 在 `player.isSeekable && player.isPlaying` 时应用 `request.initialPosition`，并引入 `hasConfirmedResumeTimeline` 保护：起播断点 seek 完成前不覆盖既有书签；确认时间线后播放期间每 ≥ 2 秒节流保存。
   - 在 `setPaused(true)`、`seek(to:)`、`stop()`（**在 `player.stop()` 之前抓取实时秒数**）及前后台/失活通知（`willDeactivate`/`didEnterBackground`/`willResignActive`）同步持久化断点；`.directURL` 且无 `networkSource` 的临时流不落盘。
   - 在 `mediaPlayerStateChanged` 自然播完（`didSignalEnd`）时标记 `hasClearedResumeOnCompletion = true` 并写入满时长触发 `LocalPlaybackResumeStore` 自动清零（`positionSeconds = 0`）。
4. **队列自然切曲（[FolderPlaybackPresentation.swift](../../../../ios/Nastart/Nastart/Playback/FolderPlaybackPresentation.swift)）**：
   - 音频在 `finished(itemID:)` 自然推进下一曲时传 `fromBeginning: true`，确保专辑/队列自动连播下一首从 `00:00` 起播；手动 `next`/`previous`/`select` 先停旧轨保存旧轨位置再加载目标轨。

## 离线测试与真机安装

| 项目 | 结果 |
| --- | --- |
| `iPhone 17e` 模拟器（iOS 27.0） | `MiniPlayerTests`（10/10，含冷重启恢复、暂停/停止保存、自然播完清零、队列独立保存、`.directURL` 拦截）、`MediaPlaybackQueueTests`、`AudioLyricsTests` 合计 **44/44 通过**（同轮整跑 `NonPlaybackPolicyTests` 中 1 项既有的 HTTP Range 解析用例失败，与本次改动无关） |
| 真机签名 Debug 构建 | Xcode 26.6（17F113），`~/Library/Logs/Nastart-Piece4-20261129/DerivedData`，`BUILD SUCCEEDED` |
| 主程序 SHA-256 | `2a4b53cf10e45f39883caf89d5eed05ccc8090e8dd97709a3d1169987495f27b` |
| iPhone 13（`00008110-001E543122E0401E`，iOS 16.3.1） | 保留数据覆盖安装 `Complete`，启动正常 |
| iPad A16（`00008120-000865400C920032`，iPadOS 26.6） | 保留数据覆盖安装 `Complete`，启动正常 |
| iPhone 18 Pro Max（`00008160-001468D401A0000A`，iOS 27.0） | 经由用户本机终端（Wi-Fi 直连 lockdown 62078）保留数据覆盖安装（`ipaSHA256: 6f349be3…`，主程序 `2a4b53cf…`），`installCompleteObserved=true`、`postInstallLookupExists=true`，安装前后 31 项非诊断偏好完全一致；正常启动截图实见 `DS918+` 在线与全部服务卡片，`connect.remembered.host` 未变，启动后仅 `SKSubscriptionStatusUpdatesLastChecked` 变更，诊断记录本次 Wi-Fi 下 `FileStation` 使用域名目标登录成功（蜂窝回退本窗未测） |

## 双机真机验收结果

| # | 验收项 | 设备 | 结果 | 实测证据 |
| --- | --- | --- | --- | --- |
| 1 | 初次起播快进并停止后详情页出现「继续播放 / 从头播放」 | iPhone 13 & iPad A16 | **通过** | `内嵌样本.flac` 播至 `00:21` 后收起并关闭，详情页立即由 `预览` 变为 `继续播放` + `从头播放` |
| 2 | 冷重启 App 后保留并实际从断点续播 | iPhone 13 & iPad A16 | **通过** | `terminate` 后冷启动进入 `内嵌样本.flac`，点 `继续播放` 后 iPhone 13 跳至 `00:27 / 01:00`（歌词同步至 `内嵌第二行`），iPad A16 跳至 `00:29 / 01:00` |
| 3 | 队列内切歌各曲目位置独立保存 | iPhone 13 & iPad A16 | **通过** | 队列内点 `下一曲` 切至 `旁路样本.flac` 播至 `00:36` 后关闭；iPhone 13 确认 `旁路样本` 续播至 `00:43 / 01:00`，同时 `内嵌样本` 仍独立保留 `继续播放 / 从头播放`；iPad A16 确认 `旁路样本` 播完后 `内嵌样本` 仍保留断点 |
| 4 | 「从头播放」从起点起播 | iPhone 13 | **通过** | 在 `内嵌样本.flac` 详情点 `从头播放`，播放器从 `00:02 / 01:00` 起播 |
| 5 | 队尾自然播完清零断点 | iPad A16（iPhone 13 末步 WDA 超时留注） | **通过（iPad 实证）** | iPad A16 上 `旁路样本.flac` 快进至末尾自然播完后，详情页恢复仅显示 `预览`，`继续播放`/`从头播放` 消失；iPhone 13 在触发自然结束前 `wda13.source()` 读取超时，未复取最终页面 |

## 下一步

1. 推进播放器基础功能第 5 件（视频手势与画面比例）。
2. 待健康片源/Emby 环境就绪后顺带关闭 Jellyfin F1 与 Emby 验收。
