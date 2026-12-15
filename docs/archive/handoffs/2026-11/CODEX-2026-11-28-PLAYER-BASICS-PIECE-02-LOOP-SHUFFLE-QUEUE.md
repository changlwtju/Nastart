# 播放器基础功能第 2 件 · 循环、随机与正在播放列表

2026-11-28 · 工作区 `/Users/lagransun/workspace/Nastart` · 基线 Git `aa35948e` 加当前工作区改动。 [Muse 原始交接](../../../handoffs/MUSE-TO-CODEX-PLAYER-BASICS-PIECE-02-LOOP-SHUFFLE-QUEUE-2026-11-28.md)

## 实现

| 源码 | 本批改动 |
| --- | --- |
| `Playback/Core/MediaPlaybackQueue.swift` | 增加关闭、全部循环和单曲循环三态。随机开启时当前曲目继续播放，排在本轮随机队首，其余条目打乱。关闭时把当前曲目定位回原顺序。按条目身份选择与删除。 |
| `Playback/FolderPlaybackPresentation.swift`、`Features/Devices/DevicesView.swift` | VLC、KSPlayer 和 AVPlayer 的自然结束信号进入同一会话。单曲重播与队尾回队首从头准备。换曲准备成功后提交队列与渲染器。删除正在播放的队尾时停止并保留其余条目供重选，清空或删掉最后一项时停止并关闭播放页和列表。 |
| `Playback/NowPlayingListView.swift`、`Features/Launchpad/AudioPlayerView.swift`、`Playback/GreenfieldVideoPlayerView.swift`、`Features/Launchpad/LaunchpadView.swift` | 共用循环、上一曲、播放、下一曲、队列控制行和正在播放列表。跳转控件移到进度条两侧。列表支持当前高亮、点选、左滑删除、清空和同步模式。时长优先取文件元数据或播放引擎已读时长。待取得时长的行显示 `--:--`，播放取得时长后刷新。 |
| `Nastart.xcodeproj/project.pbxproj`、中英文 `Localizable.strings`、`NastartTests/MediaPlaybackQueueTests.swift` | 注册共用视图与中英文控件。新增 8 项定向队列测试。 |

## 本地验证

- Xcode 27.2 的 iOS Simulator arm64 主目标编译链接和完整 iOS 测试源码类型检查通过。使用同一工作区的源码清单与工具链直接编译链接，使用 Debug、`NASTART_NO_ICLOUD` 和 iOS 16 部署目标。模拟器调试动态库 SHA-256 为 `adebc314f72c489289ccd084b616064d88bda17c19a718ef1c1721757cb57922`。CoreSimulatorService 在当前会话不可连接。
- Mac 隔离 XCTest 34 项通过。队列 15 项涵盖手动及自然回绕、单曲重播、3 秒规则、随机恢复与随机叠加循环、当前及前序条目删除、活动及非活动队尾删除、单文件与清空停止。其余 19 项为歌词和元数据回归。
- 使用实际会话源码和模拟媒体准备的 Mac 隔离验证 3 项通过，核对单曲与全部循环从头准备、删当前队尾后停止并可重选，以及清空取消准备和忽略旧回调。SwiftUI 交互、真实解码和真机媒体输出待验。
- 本批安装数为 0。第 1 件 iPhone 13 的音频结果、视频卡住以及 Jellyfin 播放准备失败另见 [Muse 前批结果](./MUSE-TO-CODEX-2026-11-28-PLAYER-BASICS-PIECE-01-QUEUE-ACCEPTANCE.md)。

## Muse 验收

用当前工作区源码构建签名 Debug，在 iPhone 13 与 iPad 逐台保留数据覆盖安装。记录设备系统、已安装主程序 SHA-256 和启动结果。用含多条目的短音频文件夹和短视频文件夹，另取单文件夹边界样本。视频分别留存实际 KSPlayer、AVPlayer 路线及结果。

| 操作 | 预期 |
| --- | --- |
| 循环图标依次点三次，分别在原序队尾自然播完 | 关闭时停住，全部循环回当前播放顺序队首，单曲循环从头播放同一项。列表内模式与主控制一致。 |
| 全部循环时尾项点下一曲，首项在 3 秒以内点上一曲，另在超过 3 秒时连点两次 | 下一曲回首，上一曲回尾。超过 3 秒先回当前项开头，再回尾。单曲循环时手动换曲沿正常边界。 |
| 播放中开关随机，含随机＋全部与随机＋单曲 | 开关不打断当前媒体。上下曲遵循列表顺序，关闭后恢复原序。全部循环回随机队首，单曲循环继续当前项。 |
| 打开列表并点选、滑删非当前行和当前行 | 显示同一标题、可读时长与当前高亮。点选跳播，删前面的行不中断，删除当前项播放其后项，删当前队尾停止。 |
| 清空或删掉最后一项 | 声音、画面与系统播放信息释放，关闭列表及播放器。播放期间清空以及换曲准备期间清空各核一次。 |
| 从 Jellyfin 打开剧集 | 原有上一集、下一集入口继续可用，记录准备、出画和换集结果。 |

失败时按设备与样本回传复现步骤、实际引擎、短录像或截图及同窗脱敏日志，连同安装包哈希。区分交互、播放准备和实际出声出画。
