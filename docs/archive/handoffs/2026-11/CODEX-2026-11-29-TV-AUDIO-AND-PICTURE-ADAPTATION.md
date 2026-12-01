# 2026-11-29 Apple TV 音频播放与全端体验优化（含三档画面比例适配）

## 本轮背景与目标

按用户 2026-11-29 两轮实测反馈推进：
1. 补齐 Apple TV 端（`tvos/NastartTV`）音频播放全流程与视频三档画面比例（`适应 / 填充 / 拉伸`）。
2. 基于 Apple TV 实屏照片（`顺序/随机/从头播放/列表(10)` 底部按钮竖向挤压、右侧歌词列表铺满灰底圆角框）参考 Apple TV 版 **Spotify** 与 Synology **DS audio** 重构 Apple TV 音频播放舞台，并顺延发散优化 **iPhone / iPad / Apple TV** 四端音频播放器体验。

## 代码改动清单

1. **跨端共用封面与动态取色核心**：[AudioArtworkAppearance.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioArtworkAppearance.swift)（同步注册至 [iOS 工程](../../../../ios/Nastart/Nastart.xcodeproj/project.pbxproj) 与 [tvOS 工程](../../../../tvos/NastartTV/NastartTV.xcodeproj/project.pbxproj)）
   - `AudioFolderArtworkMatcher`：当音乐文件无内嵌封面时，按 `<曲名>.jpg|jpeg|png|webp|heic` 旁路图 → `cover / folder / front / album / albumart / artwork / poster` 同目录专辑封面自动匹配补齐（兼容 NAS FLAC 无内嵌 `PICTURE` 场景）。
   - `AudioArtworkPalette`：轻量下采样 `UIImage`（16×16 RGBA 加权饱和度提取并控亮）生成暗色高对比度动态渐变与光晕色，缺图时回落至深蓝灰质感底色。
2. **共享队列与 DSM 下载修复**：
   - [MediaPlaybackQueue.swift](../../../../ios/Nastart/Nastart/Playback/Core/MediaPlaybackQueue.swift)：泛化为 `OrderedPlaybackQueue<Item>`，iOS 与 tvOS 共用目录顺序、三档循环、随机与 3 秒重播逻辑。
   - [TVDSMClient.swift](../../../../tvos/NastartTV/Sources/TVDSMClient.swift)：修复 `mediaURL(path:)` 字面 `+` 到 `%2B` 的编码并暴露 `transportSession`。
3. **Apple TV 10-foot 音频舞台重构（Spotify / DS audio 风格）**：[TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)
   - **默认落地「专辑封面」主视觉页**（`TVAudioStageMode.cover`）：460×460 大尺寸专辑封面、专辑取色动态氛围背景、大号标题/歌手专辑、格式与采样率胶囊、以及可点选展开的「实时歌词两行预览卡」。
   - **顶部模式切换与三页自由切换**：`专辑封面` / `歌词` / `播放列表 (N)`；**无边框大字体歌词页**去除常态灰框，仅在 Siri Remote 聚焦某句歌词时高亮半透明槽位并显示 `[▶ mm:ss]` 跳转时间，按下确定立即跳转播放并修复重新载入期间 `pendingLyricSeekID` 被清空的边界问题；顶部附「定位当前句」与词曲编 Credits。
   - **全宽不挤压底部控制栏**：进度条占据全宽并支持遥控器聚焦后左右方向键 `±10 秒`快退/快进；操作栏改为全宽三段分布（左侧 `顺序/循环/随机/倍速/从头播放` 固定单行不再换行挤压，中间 `上一曲 / -15s / 86pt 白色居中播放暂停 / +15s / 下一曲`，右侧 `封面↔歌词 / 列表(N)`）。
4. **iPhone / iPad 音频与三档画面比例同步升级**：
   - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift) 与 [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)：DSM 目录音频请求补入 `audioArtworkURL` 文件夹封面兜底。
   - [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：接入 `AudioArtworkPalette` 专辑氛围背景、`audioArtworkURL` 兜底下载、iPhone 封面页下方「点击切歌词」实时预览胶囊、以及 **iPad 宽屏（`regular` 且宽度 `>= 760pt`）封面 + 可点选歌词双栏同屏舞台**。
   - [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)、[TVUnifiedPlayback.swift](../../../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift)、[TVPlaybackSession.swift](../../../../tvos/NastartTV/Sources/TVPlaybackSession.swift)、[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)：NAS 音频断点「继续播放 / 从头播放」确认框、`TVKSPlaybackControls.restoreIntent(..., fillsScreen:)` 兼容重载与 tvOS 三档画面比例（`适应画面 / 填满屏幕 / 拉伸填满`）。
5. **单元测试补强**：
   - [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift) 新增目录封面匹配与专辑调色板提取测试。
   - [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift) 新增 `TVAudioAndPictureAdaptationTests`（含 `artworkURL` 匹配、`TVAudioStageMode` 与 `seekToLyric`）。

## 验证结果

1. **iOS 模拟器回归（`iPhone 17e`，Xcode 26.6，`arm64`）**：
   - `AudioLyricsTests` + `MediaPlaybackQueueTests` + `MiniPlayerTests`：**46/46 通过，0 失败**（`** TEST SUCCEEDED **`）。
2. **tvOS 模拟器回归（临时 `Apple TV 4K (3rd generation)` Simulator，`tvOS 27.2`，`arm64`）**：
   - `-only-testing:NastartTVTests`：**76/76 通过，0 失败**（`** TEST SUCCEEDED **`；测毕已删除临时模拟器）。
3. **四端真机保留数据覆盖安装与拉起**：
   - **Apple TV**（`00008110-000235903E99801E`，`AppleTV14,1`，`tvOS 27.2`，Wi-Fi `devicectl`）：
     - `NastartTV.app` 签名校验通过（`NastartTV`: `051ee952c176057cec6731ed2e12335e572692df34bef6ea04a12e50c8ba1bf4`；`NastartTV.debug.dylib`: `e910ce8168b272379b3457aedb7b0152c28ace497a2171e1a91d0c97a89abec7`）。
     - 停止旧 PID `5039` 并安装后：`beforeKeys=18 afterKeys=18 equal=True changed=[]`，正常拉起 `PID 5072`。
   - **iOS / iPadOS 真机包**（`Nastart.app` 签名校验通过，`Nastart`: `b98fed2bf3accc45cb32a9e502cf449d8a277f01d80a604697ab8b7904ff614c`；`Nastart.debug.dylib`: `a909988307282e04cc0734a75582f7713ff46edec8058ab2d3f20147e802d2f3`）：
     - **iPad A16**（`00008120-000865400C920032`，USB `devicectl`）：`beforeKeys=28 afterKeys=28 equal=True changed=[]`，正常拉起。
     - **iPhone 18 Pro Max**（`00008160-001468D401A0000A`，Wi-Fi `devicectl`）：`beforeKeys=31 afterKeys=31 equal=True changed=[]`，正常拉起。
     - **iPhone 13**（`00008110-001E543122E0401E`，`iOS 16.3.1`，USB `ios-deploy`）：`beforeKeys=32 afterKeys=32 equal=True changed=[]`，`[100%] InstallComplete` 且 `--justlaunch` 拉起成功。

## 待现场真机确认项

- 本机 `devicectl` 不带电视截屏/遥控操作验证；Apple TV 新版封面主屏、底部全宽按键展开、遥控器选词跳转、以及 iPhone / iPad 目录封面兜底、动态氛围背景与 iPad 双栏歌词分栏待现场目视点按验收。
- 下一步开发聚焦播放器基础功能第 6 件：**睡眠定时**（`播完当前曲目后停止 / 15 / 30 / 60 分钟后停止`，同步覆盖 iOS 与 tvOS）。
