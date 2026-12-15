# P2 视频库空态与窄屏文件错误横幅

工作区 `/Users/lagransun/workspace/Nastart`，`9f6f095c` 加当前完整本地源码。旧包实机证据来自 [终版高对比度回执](MUSE-2026-12-15-UI-CONSISTENCY-P2-FINAL-CONTRAST-DEVICE.md) 和 [同包补验](MUSE-2026-12-15-UI-CONSISTENCY-P2-FOLLOWUP-DEVICE.md)。三台当时已核对现装包，取证后恢复正常启动。当前修复由 Codex 做离线验证，实机验收由 Muse 接续。

## 改动文件

- [MediaPosterCard.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaPosterCard.swift) 的 `MediaLibraryEmptyState` 用系统主前景色显示说明。生产视频库和 DEBUG 空态共用这个组件。字号、字重、主题背景和恢复动作沿用原值。
- [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 的局部刷新失败横幅按可用宽度测量。宽窗能容纳正文与重试时用横排。窄窗的说明占横幅内容全宽，重试独立成行，现有缓存、刷新动作及原条目返回逻辑沿用原实现。
- [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift) 和 [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift) 验浅暗视频库空态。移动端在进程 AccessibilityXL 下额外验刷新失败时说明全宽、重试可达和首个缓存文件首屏可点按。

## 空态像素抽样

在输出截图上用辅助功能框找到说明文本「已整理的作品会显示在这里。」，从字形实心取前景，从文字附近渐变取较弱对比的一侧背景。下表中的新结果来自模拟器原图，旧结果来自以上真机回执。

| 端与视口 | 旧包真机浅／暗 | 修复后模拟器浅／暗 |
|---|---|---|
| iPhone 13，390 × 844 pt 竖屏，进程 AccessibilityXL | 3.34:1／6.27:1 | 19.48:1／18.84:1 |
| iPad A16，1180 × 820 pt 横屏，进程 AccessibilityXL | 约 3.4:1／6.3:1 | 19.52:1／19.07:1 |
| Apple TV 4K 第三代，电视字号 | 5.45:1／3.61:1（原机 4K 输出） | 14.84:1／11.10:1（模拟器 1080p） |

这组结果用于验当前说明文字在所取画布上的对比度。Emby／Plex 授权库及实体观看距离独立记证。

## 文件浏览几何

- iPhone 13 在 iOS 26.5 模拟器的 390 pt 竖窗中，用与旧包 iOS 16.3.1 实机回执相同的局部刷新失败夹具和进程字号。旧包真机实色背景约 630 pt。修复后模拟器暗色卡片直边约 343.3 pt，浅暗的横幅内容辅助功能框均为 323.3 pt。两种外沿分别记录。重试从 y=379.7 pt 起，`Document 01.txt` 的名称从 y=526.7 pt 起，首次出错时即可点按。测试也点按了重试并确认缓存文件仍可访问。
- iPad A16 的 1180 pt 横窗使用同一夹具和辅助字号。横幅内容框浅暗均为 83.5 pt，正文与重试同排。首个缓存文件名从 y=271.5 pt 起，仍在首屏。

## 验证与原图

- iPhone 13 与 iPad A16 各 2 项定向 UI 测试通过，覆盖浅暗视频空态、局部刷新失败与重试。Apple TV 4K 模拟器 1 项定向 UI 测试通过，覆盖浅暗共用空态。三端共 5 项，零失败。
- iOS 与 tvOS 模拟器 Debug 构建、通用 arm64 Release 无签名构建均通过。`git diff --check` 和文档链接检查通过。
- 私有证据区 `2026-12-15-P2-UI-FOLLOWUP/Nastart-P2-UI-Followup.zip` 含旧包真机脱敏原图、新源码模拟器原图、局部像素比值和测试摘要。模拟器原图分 iPhone、iPad 与电视目录。

## 现场接续

Muse 开窗后按设备核对最新授权包的二进制哈希、现装身份与无参数启动。使用同回执中的隔离夹具复验三端视频空态在浅暗实际背景上的局部对比度，以及 iPhone 13 `设备 → 文件 → Backup → 更多 → 刷新` 的失败横幅。验证按钮仍能重试，且首个缓存文件无需滚动即可点按。iPad 宽窗对照横排。若失败，记录设备、系统、包哈希、主题、字号、视口与脱敏原图，并注明实际操作和是否还能点按首个文件。

同包 Navidrome 防叠压和已取得的真实库回程证据继续有效。系统字号、双 App 分屏、原生 VoiceOver、实体 Siri Remote、十尺可读性、Emby／Plex 授权库与外置播放器末行各自保留现场状态。Codex 本轮没有签装、推送或接触真机。
