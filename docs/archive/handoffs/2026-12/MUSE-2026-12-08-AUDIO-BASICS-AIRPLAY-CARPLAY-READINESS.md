# Nastart 音频基本功能与输出就绪度

北京时间 2026-12-08。核对当前源码、已签名 iOS Release 与嵌入描述文件，不改产品代码、不替用户开启投送、不申请权限。下面的「通过」只指证据所示的设备、版本和操作，不作三端全覆盖。接续 [最新真机回执](MUSE-2026-12-08-TV-AUDIO-DSM-RELEASE-DEVICE-RECEIPT.md) 和 [收藏与歌单竞品对照](MUSE-2026-12-08-AUDIO-FAVORITES-AND-PLAYLIST-COMPETITOR-REVIEW.md)。

| 优先级 | 场景 | 状态与下一步 |
|---|---|---|
| P0 | Play/Pause、上一首／下一首、队列、循环／随机、时间条与歌词定位 | 已有多轮移动真机通过，保留既有结果；Apple TV 当前包仍需实体按键、焦点和不偷播。随机关回原序、曲终、列表末尾和连续快速操作应作一组验证，不从按钮存在推断通过。 |
| P0 | 输出：AirPlay、本机、蓝牙／耳机、锁屏、来电中断 | iPhone/iPad 已打开系统输出列表；未验证目标设备实际出声、切回进度、接收器断连、蓝牙耳机断开、来电与外部音频抢占。不得突然外放、跳回起点或暂停后自行恢复。 |
| P0 | Apple TV Home/Back、休眠定时 | 最新 Debug 有后台音频声明与实例策略，尚缺当前候选 Home 与 Back 的 30s 现场实声。历史 iPhone 18「播完停止」曾验证，不能代替本轮真机完整分钟到点或 TV。 |
| P0 | 我喜欢／歌单／封面 | 有心形和加入已有歌单，不等于可回找；补「我喜欢」、命名新建、当前曲写入后刷新、空歌单与缺封面区分。Audio Station 本机、Navidrome 服务端、文件来源不假装可写；保留来源和账号隔离。 |
| P1 | 最近播放／继续播放、网络故障、可访问性 | 工作树未发现统一的音乐历史入口。近期回放应作为可选轻量入口，不恢复普通歌曲的强制断点；播客／有声书续播分规则。网络掉线错误可见、可重试、不丢队列；真机 VoiceOver 实际朗读继续补齐。 |
| P2 | 离线下载、增益、EQ、高级格式 | 完整音频离线库未在本窗证实；按离家／车载需求安排。高级格式与原声路径有独立真机矩阵，不阻塞基本收藏、播放和输出，但不以模拟器冒称实测。 |

## AirPlay 最小真实输出试验

用当前可运行 iPhone/iPad 及可监听 Apple TV 或独立 AirPlay 音箱，同一首授权曲目。步骤：本机先播放并录参考 → 选目标输出 → 确认设备路由实变、外部确实发声持续 30 秒 → 锁屏、切曲、暂停／恢复 → 主动切回本机；另做暂停态切换和接收器断连，检查会话不跳回、不偷播、耳机断开不突然外放。至少留系统路由前后、曲目／进度、外放实声三种证据，结束恢复原输出。AirPlay 音频路由、镜像、蓝牙、DLNA 和原生 CarPlay 不算同一功能。待现场能听见目标接收器再做，不替用户夜间切外放。

## CarPlay

当前源码未查到 CarPlay 场景与 CPTemplateApplicationSceneDelegate；用于 iPhone 13、18、iPad 的签名 Release（主程序 b77b811c…）和嵌入描述文件均无 com.apple.developer.carplay-audio，成品 Info.plist 无 CarPlay 场景配置。现有 iOS 后台 audio 配置、Now Playing 控制和可能经车载蓝牙放歌不等于车机有原生 Nastart。此项仍为第 4 批未实现，不声称苹果已经拒绝或审批中。按 [Apple CarPlay 开发准备](https://developer.apple.com/documentation/carplay/preparing-your-ios-app-for-carplay-development)，需账号申请音频 entitlement、在 App ID 与 profile 开启，并以正确签名验证。批准前可在代码层准备播放 adapter 与模板；首版只做最近／我喜欢／歌单薄层与系统正在播放、上下曲、暂停／恢复，不做驾驶中账号设置或歌词交互。验收用停车状态真车／车机，分有线与无线、断开重连、蜂窝掉线与来电。
