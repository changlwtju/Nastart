# Apple TV 音乐续播提示、Navidrome 入口与 ISO 复验

## Apple TV 真机回执

Apple TV 4K 第三代，tvOS 27.2（24K122），arm64 Debug，完整工作树。签名 ZIP SHA-256 `ad38862e720f448fd6d60f2a434271ed45a4cd67994d8b21030bd23f2b65ee98`，主程序 `16ae6831aaf596870ff4a5c052ec1c7cb18fc7a4697f50c823efcc327835730b`。DSM 只读确认为内网 IP、HTTP 5000。连接没有改动。

- Audio Station 的 12 首专辑首次在右列选第二首有播放器，歌词和播放选项可以打开。重进同专辑两次 Select 停在专辑页，当时未见提示或播放器。该两次缺少 `handleSongTap` 或续播位置日志。另一个 10 首专辑由第二首起播时，队列显示第 2/10 首，可见前六首顺序正确。
- 能在媒体服务辅助功能树看到 `network.service.product.navidrome`，自动化未把焦点落到入口，真实库和实际授权状态均待确认。
- `TVISOAudioSwitchDelayTests` 真机 9/9，ISO 直放、+15、Menu 都通过。暂停显式继续后约 52 ms 取到新轨 PCM，恢复前没有新轨 PCM。

| 新轨和代次 | 切轨锚点 | 首关键包及首解码帧 | 首个新轨 PCM |
| --- | ---: | ---: | ---: |
| eng `g8/BF41C24E` | 122.640 s | 122.998 s | 1.528 s |
| eng `g8/165F68A8` | 122.542 s | 122.998 s | 2.157 s |
| AC3 `g9/A8F33F04` | 137.541 s | 137.929 s | 2.859 s |
| AC3 `g9/C6787D84` | 138.386 s | 138.889 s | 1.838 s |

四窗首画面 PTS 都超出 250 ms，实际均命中 `videoStartsAfterTargetWindow` 后走稳态。真片控制栏隐藏时自动注入走 `mediaRemoteCommand=pause`，时钟冻结，控制栏保持隐藏。唤出后，屏幕「播放」按一次即可恢复。离线 SwiftUI 注入路径会弹栏。实体 Siri Remote、实际语言、HDMI 或扬声器声音仍待现场核对。

## 离线复现和修正

隔离夹具通过真实的续播存储接口给专辑第二首预置 23 秒。旧实现的日志确认 Select 到达 `handleSongTap` 并读到 23 秒，入口页接收续播提示状态。当前专辑视图的辅助功能树里无续播框，两次模拟器基线失败。这复现了旧呈现结构的缺陷。真机缺少同一条状态证据，候选真机复验继续确认。

续播框与播放器的呈现移到当前可见的列表页。把原生确认框单独挂到专辑后，提示可以显示，但点继续仍有弹层交接失败。因此候选用同一全屏呈现在提示与播放器之间切换。各页共享动作，取消保留焦点，继续和从头播放使用对应位置，播放器关闭后专辑恢复发起该动作的按钮。队列 Menu 回封面和封面 Menu 回专辑分别等待前一层消失，再用两次新辅助功能采样核焦点。

Navidrome 读取既有端点绑定的 Subsonic Keychain 项，发现与保存授权分开显示，访问库之前以该端点自身授权验证。单独的 Navidrome 入口显示已保存地址，无授权时显示登录表单。媒体服务页面补遥控焦点分区，保留影视与音乐两组。手工或发现的地址都走该音乐服务自己的登录。

## 修改文件

| 文件 | 改动 |
| --- | --- |
| `TVAudioStationView.swift`、`TVAudioPlayerView.swift` | 专辑、歌手、歌单和入口的续播呈现，返回焦点，隔离续播夹具和当前进度辅助功能标识 |
| `TVAccountVault.swift`、`TVNavidromeView.swift`、`TVNASViews.swift` | 已保存音乐地址、端点授权验证、发现和独立登录入口 |
| `LibraryViews.swift`、`MediaServiceViews.swift` | 共用媒体库入口和精确端点状态，tvOS 遥控焦点分区 |
| `NastartTVApp.swift`、`TVClientTests.swift`、`TVLaunchTests.swift` | 隔离启动参数、Keychain 作用域、音乐续播和遥控用例 |
| `PROGRESS.md`、当前交接、开发状态、播放矩阵、前一轮音频交接及本文 | 保存安装包身份、播放和遥控证据、离线验证及待验项 |

## 离线验证

- tvOS 27.2 模拟器 Debug 编译成功。候选 `NastartTVTests` 102/102，含 ISO 切轨 9/9，覆盖长 GOP 左右边界、Range 和音频供包、用户暂停和代次隔离。系统命令暂停同步与屏幕单键恢复两项回归通过。
- `NastartTVUITests` 本批 5 条不同用例均通过。候选运行 4/4，覆盖 23 秒续播提示、取消与返回焦点、继续和从头、十首队列、Navidrome 的发现与授权入口，以及隐藏栏的 SwiftUI 遥控路径。补跑 `queue-order-tv.xcresult` 2/2。十首队列显示第 2/10 首，遥控逐条核对前六首后回第三首选择，再核两次 Menu 后的稳定焦点。Navidrome 专辑双列和第二首选曲顺序也通过。
- `NetworkMediaTests` 的 `MediaServiceDiscoveryTests` 与 `SubsonicClientTests` 合计 21/21。测试使用合成数据与本地回环。
- `Nastart` arm64 iOS Simulator Debug 编译成功，覆盖共用媒体库和媒体服务视图。结果为 `ios-build.xcresult`。
- 初次 tvOS 单测的 Keychain 作用域测试由无签名模拟器宿主跳过。给隔离模拟器宿主附加临时 Keychain 权限后，单跑以及候选全套均通过，两条不同基路径的凭证均从模拟器 Keychain 独立读取。原始结果、日志和续播截图均在本机 `/tmp/nastart-tv-resume-20261205.Yzx0Wb/`，候选记录为 `candidate-tv.xcresult`。

## Muse 复验指令

> 在 `/Users/lagransun/workspace/Nastart` 以完整工作树构建 NastartTV arm64 Debug，核设备系统、ZIP 与主程序 SHA-256 并保数据覆装。DSM 保持内网 IP、HTTP 5000。用已有非零续播位置的真实 Audio Station 专辑，从右列第 2 首精确聚焦后 Select 一次。保存续播对话框出现、取消后焦点、继续的位置及从头位置。另开十首专辑核第二首及队列前六首。队列按 Menu 等到封面与封面页签稳定，再按 Menu 等播放器消失，用新辅助功能快照查第二首焦点。采用上轮已通过的 WebDAV、暂停 PGS 与双列方向。
>
> 在「存储与媒体 → 连接管理 → 发现与管理媒体服务」，进入媒体服务后从 Jellyfin 向右到 Navidrome，按确定。先分辨发现线索和已保存授权。可从「设置 → 连接管理 → Navidrome / Subsonic」进入已保存地址，也可从媒体库进入保存的音乐服务。仅使用音乐服务自己的账号。记录焦点、端点类型和授权验证结果，缺少真实账号时保留待验。
>
> ISO 实片按原锚点附近补采实体 Siri Remote，分别记录实体键、自动注入、时钟、控制栏是否弹出与单键恢复。若重跑选轨，记录 generation/native ID、实际锚点、首关键包、首帧和新轨 PCM，并用 HDMI 或现场有声录像单独确认实际语言及出声。若失败，回传安装包哈希、按键顺序、转场前后焦点快照、实屏片段与脱敏日志。结束恢复普通启动。
