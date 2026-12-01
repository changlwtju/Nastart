# 2026-11-28 iPad 在线歌词排查

## 定位

Muse 在原包 d560328a… 上记录 iPhone 13 三条路径通过，iPad 内嵌和旁路通过，《晴天》在线失败。原 iPad 屏幕截图中，内嵌样本显示了「封面」按钮，《晴天》播放至 01:34/04:29 时仍是波形占位图且没有按钮。两端共用 DedicatedAudioPlayerView。按钮的绘制条件是有歌词行。在线拉取原本挂在播放器根层，与是否显示歌词视图无关。

旧版的在线任务在 AudioPlayerView.swift 约 181–199 行使用 .task(id: onlineDuration)。缺少有效时长时请求被门控，时长变化时 SwiftUI 会取消并重建任务。失败路径不记录状态，所以原机当轮没有足够证据判定请求未发、被取消或服务响应异常。公开接口独立对照使用相同公开曲目标签。/api/get 返回 404 TrackNotFound，/api/search 有歌手与歌名相同的 270 秒同步歌词。已有服务匹配规则可接收该条目。该对照与原 iPad 上的 HTTP 实际结果分开记录。

## 修正

- [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) 把在线回退放进播放器已有的曲目加载任务。先排除较高优先级来源。需要播放时长时等待 VLC 发布有效值，获得查询后不再因时长刷新重启请求。歌词入库后默认显示，封面切换入口可达。iPad 在切换入口下显示 LRCLIB 标识，iPhone 沿用原位置。
- [AudioLyrics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioLyrics.swift) 统一管理歌词显示与切换状态，Debug 日志标识本地来源耗尽、查询不可建、缓存命中、get/search 派发、HTTP 状态、错误／取消及最终交付。日志不含请求 URL、曲目字段、歌词、凭据或 NAS 路径。优先级、URL 参数、匹配条件和缓存策略沿用原实现。
- [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift) 增补晚到时长触发及缓存命中、在线交付及切换、三种本地来源跳过在线查询。macOS XCTest 共 17/17 通过。

## 本地构建与验收

Xcode 27.2 直接编译链接 iOS Simulator arm64 Debug，通过四个 iOS 单测文件的类型检查。验证动态库 SHA-256 为 ba111e0d702661147f2f47df10ee7dab8fb106e1774851bb7bf1ede39d4fbe6a。证据目录 /tmp/nastart-ipad-lyrics.Dw16wf。独立播放器夹具使用生产音频页、标签、歌词和 VLC 播放代码，使用合成 FLAC 与注入的 LRCLIB HTTP 响应。夹具不会打开现有 Nastart App 或读用户配置。

iPad (A16) / iOS 27.0 的独立 XCUITest 最终 1/1 通过。测试使用带《晴天》标签及时长的合成 FLAC，在精确 404、搜索 200 的响应下核对同步歌词、来源标识、封面往返、复播及三条来源。首次打开累计两次网络调用，再开同曲后计数仍是两次。首轮 UI 核验中，只有夹具自身的计数显示断言失败。改用可观察的计数器并在夹具启动时清理自身歌词缓存后复跑通过。通过结果和首轮失败均保留在证据目录。

iPhone 17e / iOS 27.0 的相同 XCUITest 于 19:19 完成，1/1 通过。确认在线、内嵌、旁路均显示预期内容，旁路覆盖内嵌，封面往返可用，复播没有再次请求。iPad 与 iPhone 的通过结果分别保存为 ipad-final.xcresult 和 iphone-final.xcresult。

本轮真机预检 USB 设备列表读失败，CoreDevice 5 秒超时。未安装新包，后续由 Muse 核对 iPad 和 iPhone 13 实装哈希，复播 NAS 上的《晴天》和本地两首对照。Debug 过滤 subsystem com.nastart.audio、category lyrics。失败回传派发与 HTTP 状态、缓存／交付、界面及实装哈希。原真机验收包和数据保持现状。
