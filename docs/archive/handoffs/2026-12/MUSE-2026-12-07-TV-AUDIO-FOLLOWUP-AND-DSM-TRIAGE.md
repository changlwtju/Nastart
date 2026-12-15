# Nastart：电视后台音乐、DSM／起播诊断与播放页收口

接续 [新舞台真机回执](MUSE-2026-12-07-AUDIO-HOME-AND-TV-STAGE-DEVICE-RECEIPT.md)。本窗只诊断和设计交接；不改产品代码、不覆装、不改 NAS、账号、真实歌单、证书或端点。

## Apple TV 按 Home 暂离

- 上一轮核验的签名主程序 ca96afeec309693307bb104427327cc2e3d4e1f495269035305656040c0b49ed；配套实际 App 的 Info.plist 没有 UIBackgroundModes。TVAudioPlaybackSession 已设置 AVAudioSession .playback；App 内 TVAudioPlaybackHost.minimize() 仅藏界面，不同于系统 Home。
- 仓库 KSPlayer 的 KSPlayerLayer 订阅 didEnterBackground；播放中且非外部播放／PiP 时，KSOptions.canBackgroundPlay 默认 false 会走 pause()。同时缺 [tvOS 的后台音频声明](https://developer.apple.com/documentation/xcode/configuring-background-execution-modes?changes=_5)。两处是来源明确的代码缺口，未实际触发捕获。
- 开发：仅 NastartTV 增加 UIBackgroundModes: audio，给音乐会话每实例背景策略；不要全局让视频后台播，也不要恢复原本暂停的会话或夺回已被系统中断的音频。默认继续不加新设置；分开核 Back 退出播放器与 Home 到系统主屏。录连续实声至少 30 秒并确认系统正在播放，回 App 保持同曲、队列和进度；补暂停、主动停止和其他 App 中断。

## DSM 卡加载与播放延迟分开定位

- 22:36 Apple TV 4K 第 3 代（tvOS 27.2）截图／App 查询／容器日志读取报 CoreDevice 4016；22:37–22:38 复查超时。Mac 到 Apple TV 的调试通道不是电视到 DSM。上轮实屏《夜曲》00:43 只能证明当时在播，没有点按到出声的延迟数据。
- TVDSMClient 每请求 20 秒。statusSnapshot 首次系统信息成功后，仍串行等待利用率、存储（存储还查 API 路径）；TVNASOverview 的 loading 到整组返回才清，另有目录和服务发现任务。先验证首个系统信息是否成功，随后区分会话恢复／认证、系统信息、利用率、存储、目录和服务发现。基本信息先显示，可选项单独超时及重试，不用一个无限转圈遮住已确认可用的功能；不自动改端点、重登录或放宽信任。
- 点播与切歌用不同代次记录 Select、队列构建、旧层清理、开流与 demux/ready、首 PCM、时钟及实际扬声器。KSPlayer 每次换曲会重建；封面、歌词、标签并发，也要独立计时以排除竞争。冷起播、同专辑和跨专辑切换各至少三样，区分直通/转码；不要把时钟当出声。没有测量不先改缓冲。

## 布局与来源

- iPhone/紧凑 iPad：队列移到上方，与快捷 AirPlay 和更多分别可达，窄屏不能挤时用收纳；底部只留主播控与播放模式一排。iPad 横屏保持顶栏队列及侧栏和旋转语义。
- Apple TV：默认静态左完整封面＋右歌词同屏，保留可读当前句、邻句和按句跳时；无词简洁回退。暂退全屏图和微粒方案。曲目信息离开按键行；进度独立一行，其下更多、中央播控、歌词与队列等三组按视觉中心对齐。普通态轻量图标，聚焦态显示高对比轮廓与短标签。播放键不漂，跨区可往返，Back 回打开入口。
- 专辑详情参考 DS One／音流的可读性，不照抄。建议左封面、艺人、曲数与「播放全部」，右侧纵向曲目，序号、曲名、艺人、右对齐时长与当前曲标记。若对照采用双列，不改变曲序、整专辑队列和 Back 回当前曲目。
- 当前 TV Audio Station 的「更多 → 曲目操作 → 喜欢（仅本机收藏）」不会写 NAS 评分。TV Navidrome 请求目前未注入该播放器曲目动作，不能宣称也支持。新舞台建议支持来源提供直达心形，明确本机与服务端作用域；无授权不写真库，用隔离测试。
