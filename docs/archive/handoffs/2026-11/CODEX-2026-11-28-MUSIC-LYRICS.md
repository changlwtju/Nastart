# 2026-11-28 iOS 音乐歌词与播放页

## 实现

| 文件 | 实际改动 |
| --- | --- |
| [AudioTrackMetadata.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioTrackMetadata.swift) | AVFoundation 读取标题、歌手、专辑、歌曲时长、歌词和封面。MP3 补 ID3v2 USLT、SYLT 和 APIC，FLAC 补 Vorbis comment 和图片块。MP4 音频通过 iTunes ©lyr 读词。File Station 等无扩展名地址按已有容器提示读取有界 Range，MP4 可跨过媒体数据定位尾部 moov。 |
| [AudioLyrics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioLyrics.swift) | 复用 LRC 与 Jellyfin JSON 规则，保留纯文本分行。LRCLIB 先请求 /api/get，未命中查 /api/search，要求歌手和歌名匹配并取与实际时长差最小的结果，接受范围为 ±3 秒。优先同步歌词，缓存按歌手、歌名、以秒为单位取整的时长识别，保留 30 天、最多 128 首。 |
| [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) | 同名旁路优先，其次内嵌、Jellyfin API、在线。起播继续由原来的播放器会话负责，歌词异步加载。有词时默认显示歌词，有内嵌图时封面页显示封面。标题区显示标签歌名及歌手、专辑。在线来源使用中英文标识。 |
| [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) · [隐私政策](../../../../website/privacy.html) | 清除缓存可清除歌词。官网源码说明在线请求包含歌手、歌名、可用专辑及曲目时长。官网发布留待原发布流程。 |
| [Xcode 工程](../../../../ios/Nastart/Nastart.xcodeproj/project.pbxproj) · [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift) · [English](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) · [简体中文](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) | 接入两个实现文件和一个测试文件，添加在线来源标识。 |

在线请求经 HTTPS 发往 LRCLIB，URL 请求中只使用曲目身份字段，账号、NAS 路径、会话和音频本身留在原来源。服务失败、限流、超时或无合格匹配时播放器继续工作。 [LRCLIB API](https://lrclib.net/docs) · [ID3v2.4 帧规范](https://id3.org/id3v2.4.0-frames) · [FLAC 元数据格式](https://xiph.org/flac/api/group__flac__format.html)

## 真机验收样本

| 来源 | 准备 | 验收预期 |
| --- | --- | --- |
| 内嵌 | 在 NAS 测试目录放「内嵌样本.flac」。写入 TITLE=内嵌样本、ARTIST=测试歌手、ALBUM=测试专辑、包含「[00:01.00]内嵌第一行」与「[00:04.00]内嵌第二行」的 LYRICS 和一张封面。该目录无同名 .lrc。 | 开播后自动显示「内嵌」两行，按时间高亮。切到封面能看见实图，标题区显示歌手和专辑。若补测纯文本 USLT，文本分行显示。 |
| 在线 | 用自己的《晴天》录音副本，约 270 秒，放入无同名 .lrc 的 NAS 测试目录。确保无内嵌歌词。建议首轮使用文件名「周杰伦 - 晴天.mp3」做文件名回退对照，曲目标签可单独保留一份做精确匹配对照。 | 从「设备 → 文件」播放，首次查询成功后默认显示同步歌词和 LRCLIB.net 来源，第二次播放命中缓存。服务不可达时用缓存未命中的副本验证无歌词告警，保留可用的音频来源以验证播放。 |
| 旁路 | 复制内嵌样本为「旁路样本.flac」，在同目录放「旁路样本.lrc」，内容写「[00:01.00]旁路第一行」与「[00:04.00]旁路第二行」。 | 播放页显示「旁路」两行，切换仍有内嵌封面，专辑等仍取标签。 |

补验已有 Jellyfin 音轨的 API 回退和同步。iPhone 13 先验，再按窗口复验 iPhone 18 与 iPad。每台设备先记录实装包 SHA-256，再记录入口、样本、实际出声、歌词来源、首条高亮及拖动后高亮。重复播放和服务不可达对照单列，私有音频与网络原始值留本机。

## 本地验证

- macOS XCTest 使用当前仓库中的两个生产实现和测试文件，共 14 项通过。覆盖 LRC 偏移和多时间戳、纯文本与原 Jellyfin JSON、ID3v2 USLT/SYLT、FLAC 歌词与封面、无扩展名的 FLAC Range、尾部 moov 的 MP4 歌词与标签、LRCLIB 精确与搜索、超时、限流、缓存命中／持久化／过期／清理。
- Xcode 27.2 直接编译并链接最新 iOS Simulator arm64 Debug 动态库。Mach-O 核对最低版本为 iOS 16.0。四个 iOS 单元测试源文件类型检查通过。验证动态库 SHA-256 为 556d8cd8a76223b2d036760f6ea3a63587b84f871c91d20b603b897ac9dc23b3。日志和产物在本机 /tmp/nastart-music-lyrics.Ddn9EQ。
- 标准 workspace 构建及模拟器运行受当前 CoreSimulator 服务连接错误影响。当前会话对 lrclib.net 的 curl 请求未能完成 DNS 解析。真机、真实网络、屏幕显示及实际出声仍待 Muse。工作区基线为 aa35948e，包含开工前已有的未提交修改。
