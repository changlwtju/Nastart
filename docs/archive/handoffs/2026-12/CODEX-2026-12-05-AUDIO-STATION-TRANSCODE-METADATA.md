# Audio Station 转码元数据与真机接续

## 用户回执

- iPhone 13／iOS 16.3.1 的真实《叶惠美》03《晴天》与《七里香》02《七里香》，Audio Station 列表显示曲名、周杰伦和 FLAC 44.1 kHz。播放器实际走 MP3 320k，两首缺艺人副标题、真实图片与同步歌词。保持该传输基线以便对照。
- iPad 的真实专辑请求遇系统证书校验失败。隔离真机样本的按需分栏、队列抽屉、旋转保留 00:15、当前曲目结束后停止均通过。系统选路 iPad 扬声器 → MacBook Air → iPad 扬声器通过，实际出声待验。减少动态效果与 15 分钟倒计时仍待验。
- Apple TV 回执只确认签名包已签，重启后由 Muse 逐台核对安装和目标 App 普通启动。Runner 启动单列。实体 Siri Remote 待验。真实 WebDAV 在本轮从未发出请求。沿用 Audio Station 首页、移动端剧集和 Apple TV 密码遥控的已通过回执。

## 源码定位与修正

1. `AudioStationClient.swift` 已解析歌曲艺人和专辑，但 `AudioStationStore.playbackQueue` 原本只传曲名与媒体链接。`LaunchpadPlaybackCore.swift` 现有播放请求携带独立的 Audio Station 源标记，保持 MP3 320k 等传输选择。`AudioPlayerView.swift` 初始显示使用源标签，读到内嵌标签时继续应用已有优先级。源文件规格在「更多」中标为源文件，与实际转码格式和已探测采样率分开。
2. `AudioPlayerView.swift` 封面逐步验证内嵌图、Audio Station 歌曲图、可信专辑图。HTTP 200 后无法解码会继续尝试下一来源。`AudioStationClient.swift` 以专辑名和专辑艺人构造专辑图，来自歌曲标签或已经同时按二者查询的专辑上下文。缺少专辑艺人时不猜同名专辑。Audio Station 旁路请求的跳转与图片候选限同协议、主机和端口。源流播放设置不随之改变。
3. Audio Station 歌词优先服务端同步歌词，再尝试实际流中的同步歌词。普通文本可保留，并以合并后的源曲名、艺人、专辑及有效时长继续既有 LRCLIB 查询。只在得到可信时间戳时才显示同步歌词。HTTP 成功但返回 API 错误、歌词空、仅普通文本及选中来源有独立状态。Synology 的公开歌词模块说明仅用于了解服务能力，具体真实 API 回包仍待现场核对。[Synology 歌词模块说明](https://global.synologydownload.com/download/Document/Software/DeveloperGuide/Package/AudioStation/All/enu/AS_Guide.pdf#page=8)
4. `AudioTrackMetadata.swift` 的 Debug `AudioStationPlayback` 日志保留同一进程内可比的盐化端点标识、协议、曲目 UUID、角色及 HTTP／TLS／解码阶段。已保存 DSM 会话、实际授权端点、专辑列表、内嵌标签 HTTP 探测、歌曲图／专辑图与歌词分别收证。专辑加载仍使用现有 `makeClient(..., dsmSession: nil)`，与首页可能带 DSM 上下文的路径需按日志分开核对。`pin-policy` 表示原客户端是否会咨询已有证书固定策略。系统默认信任与已有固定证书的判断保持原规则。标签读取的 HTTP 结果只属于标签旁路；流启动仍由现有 VLC 播放会话负责。
5. `AudioPlayerView.swift` 与中英文 `Localizable.strings` 为两处播放器输出控件使用「音频输出」／“Audio Output”，沿用系统 AirPlay 路由控件。封面点按、主控排布、队列抽屉与 iPad 分栏沿用通过的全屏方案。

## 本机验证

- `AudioLyricsTests.swift` 使用无 ID3、无 Xing 头的合成 MP3 320 kbps 帧，验证 AVFoundation 可读取 44.1 kHz，曲名／艺人／专辑／封面／歌词均未内嵌，生产请求构造仍得到源艺人、源专辑及原规格。隔离封面用例覆盖歌曲图缺失、200 坏图、合法内嵌优先、同源专辑图解码和跨端口阻止。`AudioStationClientTests.swift` 补同名专辑身份证据。模拟器隔离用例继续核封面点按、队列当前项、关闭前后同曲同时间和本地化输出文案。
- iPhone 13 模拟器（iOS 26.5）Debug arm64 编译通过，`AudioLyricsTests` 23 项、`MediaPlaybackQueueTests` 17 项、`OfflineMediaUITests` 两条均通过。iPad 模拟器（iPadOS 27.0）编译通过，两条 UI 用例通过。首次新增本地化用例在播放中被 XCTest 空闲等待拖过夹具曲长。最终用例先暂停夹具再核文案和关闭返回，两端均通过，结果包含输出面板截图。
- tvOS 模拟器 Debug arm64 编译通过，`NastartTVTests` 102 项中 101 通过、1 项因模拟器测试宿主缺 Keychain entitlement 跳过。Mac 上 `AudioStationClientTests` 专项 6 项通过。`NetworkMediaTests` 首次合跑卡在 `WebDAVMediaHTTPTests.tearDown` 等待本地子进程退出，留存短栈后分跑。其余套件 418 项中 412 通过、6 项 SMB 环境用例跳过；`WebDAVMediaHTTPTests` 单独 18 项全通过。两轮覆盖 436 项，未改动 WebDAV 夹具。
- 本机日志位于 `/tmp/nastart-webdav-followup.1olLoO/`，本批证据以 `dec05-as-metadata-` 开头。真实服务器图片和歌词的 HTTP／解码结果，以及 iPad 证书的具体错误码仍需要 Muse 同窗取证。本轮无真机覆装或真实 WebDAV 请求。

## 本轮文件

- `AudioStationClient.swift`、`AudioStationLibraryView.swift`、`LaunchpadPlaybackCore.swift`、`AudioTrackMetadata.swift`、`AudioPlayerView.swift` 与 iOS 中英文 `Localizable.strings`。
- `AudioStationClientTests.swift`、`AudioLyricsTests.swift`、`OfflineMediaUITests.swift`。
- 根 `PROGRESS.md`、当前交接、开发状态、播放验收矩阵及播放架构文档。

## Muse 真机复验

1. 使用 `/Users/lagransun/workspace/Nastart` 的 `9f6f095c` 加完整工作树，逐台核对设备、系统、目标 bundle、签名包 ZIP 和主程序 SHA-256、安装结果及普通启动。Apple TV 等重启后单独核实目标 App，无测试参数启动。保留数据和已保存设置，单列 Runner 启动和实体 Siri Remote 操作证据。
2. iPhone 13 保持原传输策略，重开《叶惠美》03《晴天》和《七里香》02《七里香》。留整屏录屏和 `com.nastart.audio` 的 `AudioStationPlayback` 同窗日志。分别核源艺人／专辑、实际播放规格、内嵌或歌曲图或专辑图的命中及解码、带时间的歌词及来源。记录封面点按往返、关闭队列前后当前曲和时钟。实际文件图或歌词缺失时保留该来源的 HTTP 及解析回执。
3. iPad 在同一进程、原端点和原授权下，比较专辑曲目、实际音频及歌曲图／专辑图的端点、HTTP 与系统 TLS 错误，区分标签探测和播放器实际流的请求。确有校验错误时记录失败阶段与数值错误码，保持原信任策略。隔离播放核两处「音频输出」及系统路由；实际出声、减少动态效果和 15 分钟倒计时分别取证。
4. 本窗不访问真实 WebDAV。下一次已有授权时，沿用 `--debug-webdav-directory` 和精确 MP4 确认，限定原连接和父目录，记录海报与横幅各自来源。TMDB 仅沿用已有授权，`1599184` 单列诊断对照。日志和截图不回传原端点、凭据、SID 或配对 token。
