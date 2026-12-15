# iPad 820 pt「更多播放控制」合并后复核

2026-12-15 核对 `/Users/lagransun/workspace/Nastart` 当前完整工作树。故障基线为 Muse 12 月 14 日 19:02:47 的 iPad A16／iPadOS 27.2.1 实屏。当时签名 Debug 主程序为 `f3429003…`，820 pt 竖屏、辅助字号 10、免费栈列。《指环王1：护戒使者》实际播放暂停后打开「更多播放控制」并滚动，定时选项截断，投屏、静音及锁定图标越过各自按钮。 [原始真机回执](MUSE-2026-12-14-STACKED-CLOSEOUT-DEVICE.md)

## 源码与合并后回归

- [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 在辅助字号下让定时选项占据各自的全宽行。普通字号按内容宽度决定横排或纵排。右侧按钮组保留各自的 44 pt 热区，片名让出宽度；定时徽章启用后仍有空间。继续使用原定时动作、关闭及「更多」入口。
- [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 的 Debug 电影夹具报告播放器实际使用的动态字号。[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift) 在 820 pt 竖屏、免费栈列和暂停的合成电影中分别使用字号 10（`accessibility3`）与最大字号（`accessibility5`）。两项均验证顶栏图标间至少有 8 pt 间隙且截图无亮色字形溢出、五项定时完整、关闭可达、重开保留选中并能恢复为关闭。最末行用于确认滚动范围。
- 使用 `ios/Nastart/Nastart.xcworkspace` 的 `Nastart` scheme 在 iPad A16／iOS 27.0 模拟器重跑 `testVideoMoreSettingsAt820PointsAndAccessibilitySize10` 与 `testVideoMoreSettingsAt820PointsAndLargestSystemText`，2 项通过，0 失败。目视复核选中行、三个分钟数、顶栏与面板关闭键。日志、结果包及四张截图保存在本机 `~/Library/Logs/nastart-ipad-video-a11y.351kdt`。
- 当前工作树的通用 iOS arm64 无签名 Debug 和 Release 构建均通过。本批同步记录了 P1 启动台、事项及 iCloud 的 3 项 iPad 定向测试和截图量测。 [P1 iPad 样板](../../../testing/results/2026-12/2026-12-15-P1-IPAD-SAMPLES.md)

## 同片真机与现场范围

Muse 用签名 Debug `150ac863…` 保数据更新 iPad A16，保持 820×1180 pt、辅助字号 10 和免费栈列，暂停同一 Jellyfin 实片。定时五项整行可读，投屏、静音、锁定和更多四键各 44×44 pt，间距 12 pt，激活徽章前后均无挤叠。末行和关闭键可达，重开保留选中并在结束时恢复为关闭。 [同片真机回执](MUSE-2026-12-14-IPAD-820PT-SIZE10-PLAYER-SETTINGS-DEVICE.md)

同包随后用《国王大道》S01E02 完成片头／片尾编辑末行、保存值及关闭重开验证，测试标记已清除。画质、章节和字幕滚动沿用此前验收。Apple TV 实体 Siri Remote 与真实授权库详情两级 Back 留待各自现场窗口。Codex 本轮使用模拟器，未进行设备操作。 [剧集真机回执](MUSE-2026-12-14-IPAD-SIZE10-EPISODE-MARKERS-DEVICE.md)
