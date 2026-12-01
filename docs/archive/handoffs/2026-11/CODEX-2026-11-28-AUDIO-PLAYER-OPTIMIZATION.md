# 2026-11-28 全屏音频播放页优化

## 改动

- [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) 调整为深色纯色背景、响应式大封面、曲目信息、时间和主控制。两端共用显式歌词／封面切换。在线来源标识固定在切换区域。无词完成后提示「暂无歌词」。原有 ±15 秒、拖动、播放／暂停及倍速入口继续可用。
- 歌词区域在播放时按当前行平滑居中。首末行留有居中空间。时间戳行提供至少 44 pt 点击区域，调用现有的 VLC 跳转并在用户暂停时继续播放。跳转待落地时暂时高亮目标行，播放器时钟接管后按实际进度更新。无时间戳歌词为只读文本。
- [AudioLyrics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioLyrics.swift) 用 Foundation 的 Traditional-Simplified 字符串转换生成展示文本。标题、歌手、专辑、歌词和创作信息使用同一转换。曲目标记、查询参数、歌词缓存正文及缓存键仍使用原值。
- [AudioTrackMetadata.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioTrackMetadata.swift) 读取 AVFoundation 音频格式描述采样率与支持的作词／作曲字段，补 FLAC STREAMINFO、Vorbis 评论和 ID3 创作字段。仅有格式与有效采样率才显示音质徽标。播放器保留既有路径及歌词来源顺序。
- [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift) 验证简体显示与原始请求、缓存键隔离，以及 FLAC 采样率和创作字段。对应 [简体中文](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) 和 [English](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) 文案已加。

现有独立音频宿主只接收单一曲目，没有上一曲、下一曲、循环、队列或迷你播放器的入口。参照设计仅用于整页的视觉层级和现有操作布局，队列行为不列为本批交付。

## 验证

Xcode 27.2 的 iOS Simulator arm64 Debug 直接编译和链接通过。四个 iOS XCTest 文件类型检查通过。macOS XCTest 19/19 通过。调试库 SHA-256 为 a3b5e66422c47cf098a4adc8c2d6ca99dcf3cd628afe93ff76ac663e7bc80028。证据目录为 /tmp/nastart-audio-opt.wh1PhK。

独立模拟器夹具运行生产播放器、元数据和歌词代码及真实 VLC 解码。曲目来自合成 FLAC，带《晴天》《算什麼男人》繁体标签，在线响应以本地 HTTP 夹具模拟。真实 NAS 港版文件和物理终端安装验收待续。上一批 iPad 在线触发的双端夹具结果与旧机故障边界在 [iPad 在线歌词交接](CODEX-2026-11-28-IPAD-ONLINE-LYRICS.md)。

iPhone 17e 与 iPad (A16) 均使用 iOS 27.0，通过同一项 XCUITest（各 1/1，总计 2/2）。两首歌的繁体标题、歌手、专辑、歌词和创作字段均按预期简化。验证暂停后点第二行跳至约 18 秒并继续播放，播放自然进至第三行时，该行高亮并回到中部。两端封面切换、音质徽标、内嵌与旁路冲突、无歌词回落、复播不增请求，以及预置初始进度为 50% 的恢复均通过。iPhone 红色封面已从测试截图目视确认。证据目录中有 iphone-first.xcresult、ipad-final.xcresult 和 iphone-red-cover.png。

## 真机接续

签名覆盖后核 iPad、iPhone 13 所装哈希。播放 NAS 港版《晴天》《算什麼男人》，核简体标题、歌手、专辑、歌词与切换。暂停后点一行有明确时间戳的歌词，记录实际跳转、继续播放、目标行高亮、随后自然推进的下一行居中。打开已有内嵌红色封面、无词样本和旁路冲突样本，复播检查缓存，并用已有断点的音频查恢复。旧包 iPad 若仍可复现在线故障，优先留原现场，之后用新包记录 com.nastart.audio / lyrics 的缓存、端点派发与 HTTP 状态。用户路径、凭据和私有样本留本机。
