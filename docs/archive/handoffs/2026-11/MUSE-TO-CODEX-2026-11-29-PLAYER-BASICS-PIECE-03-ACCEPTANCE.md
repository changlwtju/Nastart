# 播放器基础功能第 3 件 — 迷你播放器 · F3 修复与双机真机验收

2026-11-29 · 验收与修复：Antigravity · 源码交接：[CODEX-2026-11-29-PLAYER-BASICS-PIECE-03-MINI-PLAYER.md](./CODEX-2026-11-29-PLAYER-BASICS-PIECE-03-MINI-PLAYER.md) · 转接基线：[GEMINI-TO-ANTIGRAVITY-HANDOFF-2026-11-29.md](../../../handoffs/GEMINI-TO-ANTIGRAVITY-HANDOFF-2026-11-29.md)

## F3 缺陷定位与源码修复

1. **复现确认**：旧包（`0fc2ee53…`）在 iPhone 13 上将 `.safeAreaInset(edge: .bottom, spacing: 0) { miniPlayer }` 挂在 `AppTabRootView` 外层 `Group`（`TabView` 之外），导致迷你条叠在底部 `UITabBar` 之上，无法切换底部 Tab。
2. **第一轮迁移与深层原因**：将 `.safeAreaInset` 移入每个 Tab 内层后，迷你条不再遮挡 `UITabBar`（位于 `y=709..753`，Tab Bar 位于 `y=762..810`），但实测 iPhone 13（iOS 16.3.1）与 iPad A16（iPadOS 26.6）均出现 `NavigationStack` 隔断外层 `.safeAreaInset` 向内部 `ScrollView`/`List` 传播的现象——`启动台` 底部 `Home Assistant` 与 `设备 → 文件` 底部 `video` 仍被迷你条遮挡约 60 pt（已在 `MiniPlayerTests` 中通过嵌入 `NavigationStack` 稳定复现）。
3. **最终修复**：
   - [AppTabRootView.swift](../../../../ios/Nastart/Nastart/App/AppTabRootView.swift)：在 `tabItemContent` 与 iPad `< iOS 18` `NavigationSplitView` `detail` 中改用 `VStack(spacing: 0)`（上层 `resolvedSectionContent` 占满剩余空间，下层放置 `miniPlayer`），从布局边界上物理隔离 `NavigationStack` 内容区与迷你条。
   - [MiniPlayerBar.swift](../../../../ios/Nastart/Nastart/Playback/MiniPlayerBar.swift)：使用 `.background(.regularMaterial, ignoresSafeAreaEdges: .bottom)`，保证 iPadOS 26 底部 Home Indicator 安全区背景自然延展。
   - [MiniPlayerTests.swift](../../../../ios/Nastart/NastartTests/MiniPlayerTests.swift)：新增 `testAppTabRootMiniPlayerInsetsTabContentAboveTabBar`，在真实 `UIWindow` + `AppTabRootView` + `NavigationStack` 中校验最小化后内容底边较基线缩进 ≥ 58 pt、且严格高于 `UITabBar.minY` ≥ 58 pt，停止后恢复基线。

## 离线测试与真机构建安装

| 项目 | 结果 |
| --- | --- |
| iPhone 17e 模拟器（iOS 27.0） | `MiniPlayerTests`（8/8）、`MediaPlaybackQueueTests`、`AudioLyricsTests` 合计 **42/42 通过** |
| iPad (A16) 模拟器（iPadOS 27.0） | `MiniPlayerTests` **8/8 通过** |
| 真机签名构建 | Xcode 26.6（17F113），Debug，`~/Library/Logs/Nastart-Piece3-20261129/DerivedData`，`BUILD SUCCEEDED` |
| 主程序 SHA-256 | `f2773938173d9c7c5a90514e257bdb80fb0be6a897e026843894858211d46af1` |
| iPhone 13（`00008110-001E543122E0401E`，iOS 16.3.1） | 保留数据覆盖安装 `Complete`，启动正常，DS918+ 与 Agent 已连接保留 |
| iPad A16（`00008120-000865400C920032`，iPadOS 26.6） | 保留数据覆盖安装 `Complete`，启动正常，DS918+ 与保存配置保留 |

## 双机真机逐项验收

| # | 验收项 | 设备 | 样本/条件 | 结果 | 实测证据 |
| --- | --- | --- | --- | --- | --- |
| 1 | F3 修复：迷你条不遮挡 Tab Bar，跨 Tab 切换正常 | iPhone 13 | `home/Nastart-Lyrics-Test/内嵌样本.flac` | **通过** | 迷你条按钮 `y=709..753`，底部 Tab Bar `y=762..810`，零重叠；可正常切换 `启动台` / `设备` / `事项` / `我的` |
| 2 | 底部内容不被迷你条遮挡 | iPhone 13 | `启动台` 与 `设备 → 文件` 根目录 `/` | **通过** | `启动台` 最底端 `Home Assistant` 卡片与 `设备 → 文件` 最底端 `video` 行（`y=617..681`）均完整露白在迷你条（`y=701` 起）上方 |
| 3 | iPadOS 26.6 顶部浮动 Tab Bar / 窗口模式布局与底部滚动 | iPad A16 | `启动台`、`设备 → 文件` `/`、`Nastart-Lyrics-Test` | **通过** | 迷你条位于窗口底部（`y=743..787`），顶部浮动 Tab Bar 正常切换；`Home Assistant`（底边 `717`）与 `video`（底边 `715`）均完整露白 |
| 4 | 迷你条暂停/恢复、下一曲与队尾置灰 | iPhone 13 & iPad A16 | `内嵌样本.flac` → `旁路样本.flac` | **通过** | 两机均验证精准点击 `暂停`→`播放`→`暂停`，点 `下一曲` 切至 `旁路样本`，队尾 `下一曲` 按钮 `enabled=false` |
| 5 | 收起后重新展开保持同一会话与歌词同步 | iPhone 13 & iPad A16 | 切至 `旁路样本.flac` 后点击迷你条展开 | **通过** | 两机展开后均直接显示 `旁路第一行`/`旁路第二行` 同步歌词 |
| 6 | 队尾关闭循环自然播完后迷你条自动消失 | iPhone 13 | `旁路样本.flac` 步进至末段并收起等待结束 | **通过** | 播完约 2 秒后 `展开正在播放` 从界面消失，迷你条自动收起 |
| 7 | 迷你条主动停止释放 | iPad A16 | 点击 `停止并关闭播放器` | **通过** | 点击关闭后迷你条立即消失 |
| 8 | 音频最小化状态下起播健康视频互斥 | iPhone 13 | 音频迷你态下打开 `photo/Private/video/-50724151369519048.MP4` 点 `播放` | **通过** | 点击 `播放` 后迷你条立即消失、视频全屏出画推进（`00:03 / 03:14`），关闭视频后迷你条未恢复 |
| 9 | 控制中心正在播放信息与远程控制 | iPhone 13 | 下拉控制中心 | **部分通过** | 控制中心卡片显示 `内嵌样本 / 测试歌手`，`暂停`/`播放` 切换有效；锁屏受 WDA 机制限制未直接交互 |
| 10 | 无封面音频占位（`music.note`）与混合音视频队列/Jellyfin 连续剧集 | — | — | **未测（留口）** | NAS `music/` 当前为空、无现成无封面短音频样本；Jellyfin F1 仍缺健康双集片源；单测已覆盖无封面与混合队列切视频 |

## 结论与下一步

- **第 3 件（迷你播放器）核心功能与 F3 遮挡缺陷修复已在 iPhone 13（iOS 16.3.1）和 iPad A16（iPadOS 26.6）双机验收通过**（无封面占位留待补样，Jellyfin 连续集留待健康片源后复验）。
- 可推进 **播放器基础功能第 4 件（音频断点续播）**（详见 [PLAYER-BASICS-BREAKDOWN.md](../../../project/PLAYER-BASICS-BREAKDOWN.md)）。
