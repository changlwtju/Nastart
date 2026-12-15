# Audio Station 冻结包真机回执与请求诊断

## 18:57:30 冻结包回执

冻结时间为 2026-12-05 18:57:30（UTC+08）。本机冻结清单和构建清单逐字节相同，清单 SHA-256 为 `c411753d945d48418521e800e878bccaed5e432744cee79816144e9838fca8f2`。原 iOS 构建包 ZIP SHA-256 为 `f6341df6c1cd42163b8f196ba167a2877854f0c121c35e031c749ae11803d510`，主程序为 `970af879501a042ce82a69af66e59104cd9e2d1bae33661a8d911347692ccaee`。冻结源清单没有后续加入的 `AudioStationArtwork.swift`。本条真机证据只归到冻结快照。

| iPhone 13 iOS 16.3.1 | 艺人 | 源／播放显示 | 排序后的图像结果 | NAS 歌词 | 已显示同步歌词 |
| --- | --- | --- | --- | --- | --- |
| 《叶惠美》03《晴天》 | 周杰伦 | FLAC 44.1 kHz／MP3 44.1 kHz | 命中专辑图并实屏显示 | 解析 0 行 | LRCLIB |
| 《七里香》02《七里香》 | 周杰伦 | FLAC 44.1 kHz／MP3 44.1 kHz | 命中专辑图并实屏显示 | 解析 0 行 | LRCLIB |

两首请求使用原 MP3 320 kbps 转码配置，实际码率未采集。冻结回执未提供足以划分曲图及 NAS 歌词失败原因的逐请求 HTTP、API 或解析证据。0 行仅是最终解析计数。本次不调整传输、已通过的交互或播放引擎。

iPad 本轮没有覆装和复验。上一轮真实专辑的系统证书提示保留为历史事件，本轮无 iPad 系统错误码。两处「音频输出」及此前的系统设备切换回执沿用，实际出声、减少动态效果和完整 15 分钟倒计时待现场。

Apple TV 当前 CoreDevice 4016。原签名包 ZIP 记录为 `60ebc01bbf46a636dacfac6970dc44059b7ba4e0e3c29f0f2ac9376d671c99e1`。错误码只描述这次连接窗口。设备重启后分别记录目标 App 安装身份、默认无参数启动、Runner 启动和实体 Siri Remote。模拟按键证据单列。本轮不访问真实 WebDAV 或 TMDB。

## iPad 与 iPhone 的实际连接上下文

| 阶段 | 当前路径 | 本轮新增证据 |
| --- | --- | --- |
| 专辑曲目 | `loadAlbumSongs` 从已授权的 Audio Station 会话取目录，向客户端传 `dsmSession: nil`。这个字段控制是否参考 DSM 的证书范围，曲目授权仍用 Audio Station 自身会话。显式固定证书选项仍沿用。 | 同一端点分别记录实际使用策略与当前页面 DSM 会话下的对照策略。对照只记录。专辑另记 HTTP、API／格式和结果数量。 |
| VLC 实流 | 应用把 Audio Station 播放 URL 给 VLC。现有播放请求允许咨询固定证书时，仍须在实际端点找到已授权证书，并成功建立 VLC 信任目录。 | `vlc-stream` 记录实际传入端点的脱敏标识、是否有信任目录选项和 VLC 状态枚举。公共回调没有同一实流的 HTTP、跳转或系统 TLS 错误码。 |
| 标签探测 | 对同一媒体另起 URLSession 请求，使用原预览信任策略。 | `embedded-tags` 的 HTTP 与数值错误归探测请求，TLS 回调单列系统校验、使用已有证书及拒绝。 |
| 曲图、专辑图和歌词 | 播放器的同源旁路使用原 URLSession 信任和重定向约束。库封面列表沿用原目录图会话，可能参考页面 DSM。 | 曲图、专辑图和最终应用到界面的图片分别记录。跳过、传输失败、HTTP、API、图片解码与回退可对齐。歌词记录 HTTP、API、空有效歌词、字段或格式不匹配、普通文本、同步和最终来源。 |

现有代码将专辑曲目与许可目录和 DSM 展示连接分离，但没有证据说明现场证书错误由这项差异导致。同源比对覆盖协议、主机和有效端口，TLS 结果独立记录。代码未改变专辑客户端实际传入的上下文或任何信任策略。

## 源码与脱敏证据

- `AudioStationLibraryView.swift` 记录专辑及播放上下文。 `AudioTrackMetadata.swift` 复用原信任策略，记录标签、图片及歌词的 TLS 决策与 HTTP 完成状态。
- `AudioStationArtwork.swift` 输出请求未生成、HTTP、无资源、API、实际图片校验、尺寸、解码及临时故障。 `AudioPlayerView.swift` 同一曲目 UUID 串起曲图、专辑图、备用来源、状态发布、歌词和 VLC 枚举。
- `AudioLyrics.swift` 将 LRCLIB 缓存、普通查找、搜索命中、状态与解析结果纳入同一曲目的诊断。未改变匹配、缓存或回退顺序。Debug 类别为 `com.nastart.audio / AudioStationPlayback`，共享图片另有 `AudioStationArtwork`。不记录响应正文、服务器原始地址、请求参数、账号、SID、配对 token、证书材料或任意原始错误字符串。图像发布仅证明客户端状态，现场另取屏幕图。

## 本机验证

- iPhone 13 模拟器 Debug 编译成功，`AudioLyricsTests` 26 项、`MediaPlaybackQueueTests` 17 项全通过。
- 隔离 iPad A16 模拟器通过同一套 26 项音频单测及 1 条「音频输出」UI 用例，菜单与输出面板分开断言。
- Mac `NetworkMedia` 音频专项 8 项通过。tvOS 模拟器 Debug 编译成功，音频和画面适配相关套件 10 项通过，1 项因模拟器测试宿主 Keychain 权限不足跳过。
- `AudioLyricsTests.swift` 覆盖实际 URLSession 隔离样本的 HTTP 200 坏 PNG、API 错误、超时、未生成、封面优先级，以及 NAS JSON 空歌词与字段不匹配、LRCLIB 查找与搜索回退、专辑与图片策略差异。所有样本均为隔离数据。设备部署及原库诊断由 Muse 接续。
- 测试日志在本机 `/tmp/nastart-webdav-followup.1olLoO` 下以 `dec05-audio-diagnostic-receipt-` 开头。Mac 音频包日志在 `/tmp/nastart-codex-audio-diagnostics.dQUqiD/NetworkMedia-audio.log`。

## Muse 接续

1. 优先保留 18:57:30 冻结包真机回执。后续构建用当前完整工作树，保存每台安装包与主程序签名哈希，再逐台确认默认无参数启动。保留原连接、账号及传输设置。
2. iPhone 13 在原 Audio Station 选同两首，分别记录曲图、专辑图、NAS 歌词、内嵌标签和 LRCLIB 输出。对同一曲目 UUID 核 HTTP、API、解析／解码、最终来源与实屏。码率只有实际流证据才确认。
3. iPad 在原端点先开专辑。对照 `album-tracks-context`、`playback-context`、`vlc-stream`、`embedded-tags`、曲图和专辑图。仅从当次记录提取系统 TLS 数值错误。本地声音、减少动态效果、15 分钟倒计时分别验收。
4. Apple TV 链路恢复后按目标 App、Runner、实体遥控三个检查点分别记结果。若仍为 4016，记录时间、设备状态和操作阶段，保留待验。跳过真实 WebDAV 和 TMDB。
