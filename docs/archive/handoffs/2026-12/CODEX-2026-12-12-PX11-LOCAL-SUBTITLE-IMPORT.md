# PX-11 iPhone／iPad 本地字幕导入（2026-12-12）

## 实现

- iPhone／iPad 的 Greenfield 视频播放器在「字幕 → 轨道」提供系统「导入字幕文件」。支持 SRT／WebVTT、UTF-8 与带 BOM 的 UTF-16，单文件上限 4 MiB。导入时按「文件」授权协调读取，先验证可播放台词，再将 UTF-8 副本保存在 App 私有目录。源文件只读。 [导入与存储](../../../../ios/Nastart/Nastart/Playback/PlaybackLocalSubtitleStore.swift)
- 按现有文件／媒体身份保存每个视频的一份字幕。换集与不同账号隔离，重新进入同一视频可在轨道中重选；同一视频替换有效字幕时更新副本，读取失败或字幕无效时保留原文件和当前选择。重新创建播放器后从轨道重新选用。 [播放器入口与时间轴](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)
- KSPlayer／AVPlayer 共用文本覆盖层。选中本地文件时隐藏原生字幕，本地文件不进入服务器音字幕选轨或请求。使用原有绝对播放时钟、定位观测和字幕延时。可能含服务器烧录字幕的 HLS 要先在现有面板关闭片源字幕。 [渲染器与控制状态](../../../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift) · [路线准入](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)

## 本地验证

iPad A16／iOS 26.5 空白模拟器播放核心 521 项通过。新增回归经过真实临时文件读取，覆盖带 BOM 的 UTF-16 繁中 WebVTT、合法 SRT 替换、原路径移除后的私有副本重读、无效文件不替换、账号与集隔离，以及本地字幕切换时保留源轨身份和播放位置。既有全屏候选用例的 SwiftUI 状态发布警告仍可见。

空白模拟器的两条系统「文件」流程各通过一次。回环合成 MKV 实际为 KSPlayer／directPlay／localRangeProxy，合成 HLS 实际为 AVPlayer/localHLS。两条路线分别选入 SRT、出现台词，结束 App 再启动后重选私有副本并再次出字。临时测试入口已移除，两个临时编辑文件与编辑前 SHA-256 一致。真实片源、物理设备与第三方文件提供方待 Muse。截图和原始测试结果留本机私有证据区。

iOS 通用 Release 无签名构建通过。HEAD `9f6f095ceeb5` 加当前完整工作树，2026-12-12 12:14:10 CST，主程序 SHA-256 `999da005f040de532180f56396dc0e3313acfc14f563fb4bbb9edd9e8436c827`。

## Muse 验收

1. 按当前完整工作树构建 iPhone 13／iPad Debug，核源码、设备身份与签名并保数据覆装，普通启动。用可定位到活动台词的授权字幕，在普通播放内走「字幕 → 轨道 → 导入字幕文件」。先在 KSPlayer 原画测真实 SRT，再在可用的 AVPlayer/localHLS 窗口测 WebVTT，从「文件」或受授权提供方直接选取。记录选择、出字、关闭及再次选中前后画面。
2. 在同一活动台词内核对偏移、暂停保持与定位后新台词。退出重开同一视频确认文件仍可选，再换到相邻集确认没有串入。先选好一个有效文件，再试取消、无可解析台词的文件，确认当前字幕不变。服务器烧录路线单列。
3. 已有授权的真实外置 SRT、活动 PGS Off／恢复、PX-15 四来源按原窗口继续。PX-02 S19 正例、已证有缓冲恢复、原时长长暂停和 PX-12 双请求沿用。保留自然定位失败、物理实声、PX-01 同版 S01、历史 `153E8DA4`、真人触控／VoiceOver 和 TV F/R/D／遥控／HDMI。沿用现有设备数据、签名、证书、CarPlay 禁用、TV Release CloudKit 门槛及 iPhone 18 原端点和配对。
