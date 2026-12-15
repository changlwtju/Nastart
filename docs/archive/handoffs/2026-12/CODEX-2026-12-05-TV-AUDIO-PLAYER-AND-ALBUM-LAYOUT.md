# Apple TV 音乐播放与专辑布局

## 界面与交互

- `TVAudioPlayerView.swift` 将「封面」「歌词」「队列」合并成一组顶部入口。底部集中进度和常用播放控制，循环、随机、倍速、从头播放和睡眠定时集中到「播放选项」。打开选项时进度和主控仍可用，Menu 先返回原播放页签。封面保留歌曲、艺术家、音质和歌词预览，队列保留当前曲目位置、切歌、上下移、移除和清空。
- `TVAudioStationView.swift` 为专辑详情加封面、曲目数和双列曲目。曲目从左到右、从上到下，播放仍按完整来源列表。全专辑播放、逐曲起播、续播入口、音质标记保留。普通歌单和歌手曲目保留单列。
- `TVNavidromeView.swift` 复用双列专辑曲目布局，沿用曲目封面、艺术家、格式和时长。歌单保留原列表布局。
- `NastartTVApp.swift` 和 `TVLaunchTests.swift` 加入隔离的界面覆盖。Audio Station 测试用本机回环的 60 秒无声 WAV 走播放引擎，Navidrome 使用合成曲目和选择回执。夹具不使用真实服务器或登录。

## 模拟器编译和回归

Xcode 27.2，arm64 tvOS 27.2（24K150）。NastartTVTests 101 项通过。三项 Audio Station 遥控 UI 用例通过，涵盖既有入口、歌单焦点，以及从双列选歌到暂停、继续、循环、随机、倍速、睡眠定时、歌词入口、队列选歌和返回。Navidrome 的合成双列从右侧选第二曲，回执仍收到完整的五曲列表。该用例首次因测试标题将轨道号插值成 `Optional(2)` 失败，修正仅涉及合成数据，随后定向重编译通过。独立视频隐藏控件回归也通过。实际 NAS 内容和电视音频输出留给真机复验。

保存五张离线界面截图和 xcresult 于本机临时证据目录 `/tmp/nastart-tv-anchor-codex-20261204.AOasah`。

## DSM 与独立 WebDAV

已有最新设备回执证实 DSM 在线、保数据覆盖后偏好一致。DSM 的保存服务器地址存于 Apple TV 钥匙串，现有脱敏报告与偏好备份没有主机名类型。电视「设置 → 连接管理 → NAS 设备」从保存的 `TVNASAccount.server` 直接显示协议、地址和端口。DSM 客户端使用同一个保存地址请求。历史授权曾指定 Apple TV 使用内网 IP，不能凭该记录推定今日实际配置。

新增 WebDAV 使用 WebDAV Server 的 HTTPS 端口（群晖默认 5006），地址可使用能从 Apple TV 解析且证书匹配的域名。固定在家庭网络，域名在家里无法正常访问时可使用 NAS 局域网 IP，HTTPS 仍需匹配证书。DSM 自己的 HTTPS 端口默认是 5001，按 NAS 实际服务配置为准。[群晖 WebDAV 连接说明](https://kb.synology.com/en-sg/DSM/tutorial/How_to_access_files_on_Synology_NAS_with_WebDAV) · [群晖端口表](https://kb.synology.com/en-global/DSM/tutorial/What_network_ports_are_used_by_Synology_services)

后续签名包 `ad38862e…` 已在电视只读核实为 **内网 IP、HTTP 5000**。本机保存连接没有修改。[后续回执](CODEX-2026-12-05-TV-AUDIO-RESUME-NAVIDROME-AND-ISO-RECEIPT.md)

## Muse 真机复验

> 从完整工作树签名 tvOS arm64 Debug，按项目流程保数据覆装并记录设备、ZIP 和主程序 SHA-256。在「设置 → 连接管理 → NAS 设备」只读确认保存地址类型、协议和端口，回执仅写域名/内网 IP 类型。保持已有账号和实际连接。
>
> 在 Audio Station 和已授权的 Navidrome 任选各一张多曲专辑，核双列顺序、左右/上下焦点、第二列选曲对应的完整队列、全部播放和返回焦点。进播放器验证持续播放、暂停、上一首／下一首、进度、歌词和队列。打开「播放选项」，确认循环、随机、倍速、从头播放和睡眠定时均能操作，Menu 返回原页签。采封面、播放选项、队列、专辑各一张实屏。失败时带焦点序列和实际落点。实际声音单独记录。恢复普通启动。
