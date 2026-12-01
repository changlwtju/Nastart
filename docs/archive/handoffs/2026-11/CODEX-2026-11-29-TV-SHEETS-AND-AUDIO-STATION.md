# 2026-11-29 Apple TV 弹窗全宽修复与全端 Audio Station（音频直通）接入

## 本轮背景与目标

按用户 2026-11-29 现场反馈推进两项任务：
1. **Apple TV 弹窗宽度压缩排查与修复**：长按音乐/文件夹查看「文件信息」时被系统默认 `.sheet` 压缩到竖窄卡片（路径换行十余行、日期多行折断）；全面排查所有同类 tvOS `.sheet` 弹窗并彻底放宽展示尺寸。
2. **Audio Station 全端页面与音频直通接入**：在「存储与媒体」（与 Jellyfin 同级）、Launchpad 与媒体服务发现中接入群晖 **Audio Station** 原生浏览页面与「音频直通（原流直出）/ 兼容转码（MP3 / WAV）」选项，覆盖 **iPhone、iPad 与 Apple TV**。

## 代码改动清单

1. **Apple TV 弹窗宽度全面排查与修复**：
   - [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)：
     - 将长按触发的 `TVNASFileInformation`（`文件信息`）、`TVNASFileSortOptions`（`文件排序`）、`TVTaskEditor`（`添加事项`）、`TVTaskDetail`（`事项详情`）及 `TVServiceQRView`（`服务扫码页`）全部由系统窄 `.sheet` 改为 `.fullScreenCover` + `.tvPageTheme()` + `.tvPageInsets()`，并统一补充右上角「关闭」按钮与遥控器 `Menu/Back` 返回。
     - 优化 `TVInformationCard` 左侧键列宽度（`200 / 230pt`），使长路径与时间信息在宽屏卡片中横向舒展显示。
   - [LibraryViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryViews.swift)：
     - `#if os(tvOS)` 下将 `NetworkSourceAddView` 与 `NetworkExistingConnectionView` 由 `.sheet` 同步改为 `.fullScreenCover`（与此前已改全屏导航的 `NetworkConnectionsView` 保持一致）。
2. **Audio Station REST 客户端与音频直通核心**：
   - [AudioStationClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift)：
     - `AudioStationDeliveryMode`：`directPassthrough`（`SYNO.AudioStation.Stream method=stream`，跳过 NAS 转码原流直出 FLAC/ALAC/WAV/APE/DSD）、`transcodeMP3`（`method=transcode&format=mp3&bitrate=320000`）、`transcodeWAV`（`method=transcode&format=wav`）；新增 `AudioStationPassthroughPreferences` 持久化「传输模式」与「蜂窝网络省流自动转码」。
     - 显式鉴权校验：`verifySession` 查询 `SYNO.API.Info` 并实际请求 `SYNO.AudioStation.Info (method=getinfo)` 确认套件启用及当前账号权限，明确区分 `packageNotInstalled` 与 `permissionDenied`，不将 DSM 登录直接当作音乐服务授权；支持独立登录 `signIn`、专辑/艺术家/全部歌曲/文件夹/播放列表浏览、封面 `Cover` URL、歌词 `Lyrics` URL 与 `unwrapLyricsJSON` 解包，以及 `+` 到 `%2B` 的安全编码。
   - [SourceContext.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SourceContext.swift)、[LibraryViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryViews.swift)、[MediaServiceViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaServiceViews.swift)：
     - `NetworkMediaDestinations` 增加 `audioStation` / `audioStationSubtitle`，在「存储与媒体 → 媒体库」中直接展示 **Audio Station**（与 Jellyfin/Emby 并列），并在「媒体服务 → 音乐 → Audio Station」启用原生校验与打开入口（同时保持未认证公开探测 `MediaServiceProbe` 不碰未登录路径的既有约束）。
3. **iOS / iPadOS 与 tvOS Audio Station 原生页面及直通联动**：
   - iOS / iPadOS：[AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)（已注册至 [iOS 工程](../../../../ios/Nastart/Nastart.xcodeproj/project.pbxproj)），接入 [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)、[ServiceCardView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/ServiceCardView.swift)、[LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)、[LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift) 与 [DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift)；提供「音频直通 / 兼容转码 / 蜂窝省流」设置区与 5 维浏览（专辑 / 文件夹 / 歌曲 / 艺术家 / 列表），播放时通过 `AppPlaybackHost` + `FolderPlaybackSession` 接入全屏播放器（含 iPad 双栏、目录与官方封面、官方歌词 JSON 解包、[AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) 迷你条及续播断点）。
   - Apple TV：[TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)（已注册至 [tvOS 工程](../../../../tvos/NastartTV/NastartTV.xcodeproj/project.pbxproj)），接入 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 的 `TVStorageEntry` 与 `TVNASOverview`「存储与媒体」，支持 10-foot 宫格浏览、直通切换，并直接拉起新版 Spotify/DS audio 风格 [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)（同步支持 `AudioStationClient.unwrapLyricsJSON` 解包与无全局 NAS 账号时的独立会话传入）。
4. **测试**：
   - [AudioStationClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/AudioStationClientTests.swift)：覆盖未安装/无权限拒绝、`stream` 直通与 `transcode` URL、`+` 编码、蜂窝策略与歌词 JSON 解包。

## 验证结果

1. **`NetworkMediaTests`（SwiftPM macOS）**：`AudioStationClientTests` + `MediaServiceDiscoveryTests` **17/17 通过，0 失败**。
2. **`NastartTests`（`iPhone 17e` Simulator，`arm64`）**：`AudioLyricsTests` + `MediaPlaybackQueueTests` + `MiniPlayerTests` **46/46 通过，0 失败**（`** TEST SUCCEEDED **`）。
3. **`NastartTVTests`（临时 `Apple TV 4K` Simulator，`tvOS 27.2`，`arm64`）**：`-only-testing:NastartTVTests` **76/76 通过，0 失败**（`** TEST SUCCEEDED **`；测毕已清理临时模拟器）。
4. **四端真机保留数据更新并拉起**：
   - **Apple TV**（`00008110-000235903E99801E`，`tvOS 27.2`，Wi-Fi `devicectl`）：`NastartTV.app`（`16be7fef…` / `cb2cd043…`）安装完成，`beforeKeys=18 afterKeys=18 equal=True changed=[]`，正常拉起 `PID 5090`。
   - **iPad A16**（`00008120-000865400C920032`，USB `devicectl`）：`Nastart.app`（`183f8c3f…` / `a24ae2a6…`）安装完成，`beforeKeys=28 afterKeys=28 equal=True changed=[]`，正常拉起。
   - **iPhone 18 Pro Max**（`00008160-001468D401A0000A`，Wi-Fi `devicectl`）：`Nastart.app`（`183f8c3f…`）安装完成，`beforeKeys=31 afterKeys=31 equal=True changed=[]`，正常拉起。
   - **iPhone 13**（`00008110-001E543122E0401E`，`iOS 16.3.1`，USB `ios-deploy`）：`Nastart.app`（`183f8c3f…`）安装完成，`beforeKeys=32 afterKeys=32 equal=True changed=[]`，正常拉起。

## 待现场实测确认

- 请在 **Apple TV** 上再次长按音乐/文件夹打开「文件信息」与排序面板，确认文字和路径已全宽展开无挤压；并在 Apple TV 与 iPhone / iPad 的「存储与媒体 → Audio Station」验证你 NAS 上刚安装的 Audio Station 授权校验、专辑封面与直通原流播放。
- 下一步开发继续推进播放器基础功能第 6 件：**睡眠定时**（兼顾 iOS 与 tvOS）。
