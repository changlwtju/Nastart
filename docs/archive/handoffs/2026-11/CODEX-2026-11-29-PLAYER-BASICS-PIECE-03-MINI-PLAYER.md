# 播放器基础功能第 3 件 · iOS 迷你播放器

2026-11-29，工作区 `/Users/lagransun/workspace/Nastart`，源码以 `aa35948e` 和当时工作区未提交改动为基线。本批直接交当前工作区源码。

## 实现

- `AppTabRootView` 持有 `AppPlaybackHost`。文件详情交付初始请求与可跨页面运行的 File Station 队列准备闭包。直接音频地址及其他既有内置音频入口接入共享宿主。
- `FolderPlaybackSession` 持有队列及每首正在播放的 `AudioPlaybackTrack`。曲目加载由该对象启动，标签、封面、歌词及锁屏信息与 `AudioPlaybackSession` 同步。收起只撤下全屏，展开恢复同一控制器与曲目会话。显示沿用原繁转简策略。
- 底部迷你条使用 60 pt 安全区域插入，提供 44×44 pt 的播放/暂停、下一曲和停止控件。下一曲不可用时置灰，封面缺失时显示音符。
- 清空、删光、显式停止和非循环播完队尾释放音频。混合队列切到视频时保留队列、先停止音频再全屏。独立 Greenfield 视频呈现前停止现有音频，旧内置视频入口在提交展示前执行同样的停止操作。Greenfield 视频的 PiP 仍走原展示通道。

## 本地验证

- Xcode 27.2（27B52），Debug iOS Simulator arm64 编译链接通过。iOS 27.0 的 iPhone 17e 通过 41/41 项定向 XCTest，含 7 项新测试、15 项队列回归、19 项歌词与标签回归。同一构建在 iPad A16 通过 7/7 项迷你播放器测试。
- 首轮在 UIKit 恢复测试遇到方向切换冲突。音频展示改用自动方向后，收起、后台时钟推进、复用同一控制器展开及关闭均通过。两个模拟器用例使用测试宿主，实际设备上的 Tab 栏、sidebar、出声和锁屏仍按下表验收。
- 本机模拟器产物位于 `~/Library/Developer/Xcode/DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/Build/Products/Debug-iphonesimulator/Nastart.app`，编译时间 2026-11-29 08:56:31 +0800。主程序 SHA-256 为 `254108d02c02c799897b1a0b3c968dd80a22b6f7d725196700a34869db6e38c7`，`Nastart.debug.dylib` SHA-256 为 `14c9d7498c9a7f82c50a982a705c43fa9b770d39a59fb271693743c3d396443e`。本地日志存于 `~/Library/Application Support/Nastart/PrivateHandoff/2026-11-29-player-basics-03/`。

从仓库根目录在已启动的 iOS 模拟器运行。共享 scheme 已注册 `NastartTests`。

```sh
xcodebuild -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart \
  -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 17e' \
  CODE_SIGNING_ALLOWED=NO -parallel-testing-enabled NO \
  -only-testing:NastartTests/MiniPlayerTests \
  -only-testing:NastartTests/MediaPlaybackQueueTests \
  -only-testing:NastartTests/AudioLyricsTests test
```

新用例使用本地合成 MP3，覆盖真实 VLC 时钟在收起后推进、UIKit 恢复同一控制器、锁屏队列命令可用性、自然结束与手动下一曲、曲名/歌手/封面同步、停止和清队列、末尾释放及视频互斥。

## Muse 真机验收

逐台现场核对 iPhone 13 和 iPad 的型号、系统、UDID、连接和安装身份。用当前工作区源码生成签名 Debug 包，记录配置、时间、包路径、主可执行文件 SHA-256 与安装后正常启动证据，保留数据覆盖。

| 样本和入口 | 要核对的操作 |
|---|---|
| File Station 同目录两首短 MP3 或 FLAC，有不同的标签/封面，另备无封面样本 | 全屏起播后收起，切到其他 Tab 并返回，滚动到页面底部。核对迷你条未挡底部内容，暂停和恢复有效，缺封面显示音符。记录收起前后和重新展开的进度及歌词视图。 |
| 同一音频目录 | 在迷你状态分别等待自然切歌和点下一曲，核对迷你条、展开后的歌手/封面及锁屏曲目信息。单独实点锁屏的暂停、恢复和下一曲。队尾关闭循环后等待自然结束；确认下一曲按键置灰、播完迷你条消失。 |
| 同一音频目录 | 分别验证迷你条关闭、全屏列表清空和删除最后一项。确认声音、迷你条和系统正在播放信息都结束。再开另一首音频，确认旧会话没有继续。 |
| 健康的 File Station 视频、混合音视频目录、Jellyfin 健康连续两集 | 每条入口从音频已最小化开始，验证视频起播前旧音频结束且迷你条消失。混合队列从迷你状态下一曲进入视频全屏，再按既有规则继续队列；按设备能力单独核视频 PiP 与恢复。 |

Codex 本轮使用模拟器与本地样本，未安装或操作真机。失败时请回传设备/系统、构建标识与哈希、样本和网络、入口、操作时间线、截图或录屏、同窗脱敏播放日志，以及收起、换曲和展开前后的时钟与实际有声状态。
