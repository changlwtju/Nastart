# P2 外置播放器末行与电视影音回焦

接续 [P2 同包真机补验](MUSE-2026-12-15-UI-CONSISTENCY-P2-FOLLOWUP-DEVICE.md)。工作区为 `/Users/lagransun/workspace/Nastart` 当前完整工作树，HEAD `9f6f095c`。本批使用 iPhone 13、iPad A16、Apple TV 4K 第三代模拟器和隔离数据。

## 移动端

[共用外置播放器选择器](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 的候选行标签用系统主前景色呈现。先用同一套候选取浅暗基线，再修改这张表的行标签。候选发现、顺序、所用链接、凭据确认、系统分享和取消动作沿用原实现。

在 [DEBUG 合成播放器](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) 上进入正式选择器，注入五个候选播放器及一个仅用于确认提示的 `video.invalid` 样本。场景使用临时主题域和离线权益。合成视频只有时钟。用 iPhone 390 pt 和 iPad 820 pt 竖窗分别验浅暗、进程 AccessibilityXL、全宽末行、确认提示取消以及详情回程。

```text
--offline-ui audio-now-playing --offline-video-panels --offline-video-movie-settings --offline-video-external-picker --offline-ui-theme commandCenter --offline-ui-appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXL
```

两个视口均从「更多播放控制」滑动一次后点「外部打开」。选择器内七项均可达，「其他 App」完整显示且高 60 pt，无需再滑动。点末行、取消凭据提示和关闭选择器各一次。取消前后 iPhone 末行 y=493→493 pt，iPad 末行 y=700→700 pt。关闭后两个合成播放器均保留 00:12。浅暗行为一致。

在两个视口的同数据原图上抽样「其他 App」的字形和卡片面。浅色从 3.15:1 提升到 21.00:1。暗色从 5.52:1 提升到 17.01:1。色值、截图及测试日志按平台归档。

## Apple TV

[电视定向测试](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift) 在栈列浅色下走合成 Emby、Plex 的服务卡 → 目录 → 条目详情 → 目录原卡 → 服务原卡。每条路径 2 次 Select、2 次 Back，方向键定位分别记录。软件遥控用 `hasFocus` 确认两级返回。深色已有离线回焦记录继续有效。

```text
--offline-ui launchpad-root --offline-ui-theme commandCenter --offline-ui-appearance light --offline-tv-media-services
```

## 离线验证

- iPhone 13 与 iPad A16 使用 iOS 26.5 模拟器，各通过一项覆盖浅暗的定向 UI 测试。Apple TV 4K 模拟器使用 tvOS 27.2，通过一项同时覆盖 Emby 与 Plex 的定向 UI 测试。最终三项均零失败。
- iOS／tvOS 模拟器 Debug 构建及 iOS 通用 arm64 Release 无签名构建均通过。`git diff --check` 与文档链接检查通过。
- 首轮手机在面板进入动画时尝试滚动，未可靠打开选择器。补齐选择器需要的离线主题环境，并让测试等面板可见后再滑动。另保留一份 iPad 测试进程收到 `SIGTERM` 的中断记录。最终两台移动端顺序测试通过。
- 私有证据区 `2026-12-15-P2-MEDIA-ACCESSORIES/Nastart-P2-Media-Accessories.zip` 归档移动端同数据前后原图、电视实跑画面、对比度与回程日志。

## 原机验收

Muse 在下一轮获准更新时按设备核对最新包与现装身份。iPhone 和 iPad 在辅助字号下打开现有外置播放器选择器，核末行完整、可达、取消回原页，并记录视口与实屏。同样只读检查已有授权的 Emby／Plex 目录和详情。Apple TV 使用实体 Siri Remote，进同一媒体条目再按两次 Back，分别核原条目卡及原服务卡。若授权服务未出现，记录入口和现场状态。真机 VoiceOver、系统字号、双 App 分屏、十尺阅读仍独立取证。Codex 本批不签装、不推送，不触及 NAS 或播放状态机。
