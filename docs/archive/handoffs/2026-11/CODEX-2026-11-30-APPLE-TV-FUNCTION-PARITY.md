# Codex 交接：第 7 号大目标「Apple TV 功能对照」实现与真机部署（2026-11-30）

## 1. 背景与范围

依据 [Nastart 大目标总纲](../../../project/BIG-TARGETS-ROADMAP.md) 第 7 号大目标（**电视对照 iOS：登录读库、功能对照、焦点/返回、完整音字幕与 HDR 覆盖**）及 [Apple TV 与 iPhone/iPad 功能对照](../../../project/APPLE-TV-FUNCTION-PARITY.md)，在当前在位设备（Apple TV 4K、iPad A16、iPhone 13；iPhone 18 Pro Max 随用户外出不在家）基础上补齐 Apple TV 相对移动端的四大关键能力缺口。

## 2. 本批实现与修改文件

### 2.1 共享策略模型 (`NetworkMedia`)
- 新增 [TVPlaybackPreferences.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TVPlaybackPreferences.swift)：
  - `TVSubtitleSizePreset`（偏小 48pt / 标准 58pt / 放大 68pt / 特大 78pt）、`TVSubtitleVerticalPosition`（偏下 20 / 标准 52 / 偏上 96）与 `TVSubtitlePreferences`（支持 `±0.5s` 微调并限幅在 `-10.0...10.0` 秒，持久化至 `tv.subtitle.preferences.v1`）。
  - `TVDynamicRangeMode`（自动匹配片源 / 优先 HDR10·杜比视界 / 锁定 SDR）、`TVResolvedHDRMode` 与 `TVHDRPreferences`（结合 `AVPlayer.eligibleForHDRPlayback` 与片源 `VideoRangeType` 决定输出动态范围并持久化至 `tv.hdr.preferences.v1`）。
  - `SidecarSubtitleMatcher`：基于视频路径筛选同目录下 `.srt` / `.ass` / `.ssa` / `.vtt` 旁路字幕（同名与中文标记 `.zh/.chs/.cht/.sc/.tc` 优先排序）。
- 新增 [TVPlaybackPreferencesTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/TVPlaybackPreferencesTests.swift)（3 项单测）。

### 2.2 Apple TV Emby 原生登录、读库与服务接入
- 新增 [TVEmbyView.swift](../../../../tvos/NastartTV/Sources/TVEmbyView.swift) 并注册至 [project.pbxproj](../../../../tvos/NastartTV/NastartTV.xcodeproj/project.pbxproj)：
  - 支持账号密码与 API Key 选用户登录、断点继续观看、媒体分区/目录分页下钻、片源详情与原生播放（直连优先、失败回落 HLS 转码）。
- 更新 [TVAccountVault.swift](../../../../tvos/NastartTV/Sources/TVAccountVault.swift)：
  - 新增规范化端点隔离的 `embySlot(for:)` 及 `saveEmbySession` / `loadEmbySession` / `hasEmbySession` / `clearEmbySession`、`embyDeviceIdentifier`。
- 更新 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)：
  - 在启动台发现服务详情、「连接管理」独立「其他影音服务器」入口及服务集成状态中接入 `TVEmbyEntry` 与独立 Plex / Navidrome 直达入口（NAS 未登录前亦可独立直连）。

### 2.3 Jellyfin 功能对照、音字幕断点恢复、旁路字幕与 HDR 覆盖
- 更新 [TVModels.swift](../../../../tvos/NastartTV/Sources/TVModels.swift) 与 [TVJellyfinClient.swift](../../../../tvos/NastartTV/Sources/TVJellyfinClient.swift)：
  - `TVUserData` 与 `TVMediaItem` 新增 `isFavorite`、`isPlayed`、`videoDynamicRangeHint`；`TVJellyfinClient` 新增 `favoritesOnly` 过滤查询与 `setFavorite(_:isFavorite:)` / `setPlayed(_:isPlayed:)` 接口。
- 更新 [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)：
  - `TVMediaGrid` 顶栏新增「仅看收藏 / 全部内容」切换 (`tv.media.favorites`)；`TVDetailView` 动作区及 `MediaDetailFocusMap` 纳入「收藏」(`tv.detail.favorite`) 与「标为已看」(`tv.detail.played`)。
  - `TVPlaybackPresentation` 顶栏展示真实检出的 HDR / 杜比视界 / HLG / SDR 徽标；「字幕」面板接入字号、垂直位置与 `±0.5s` 时间微调；「更多设置」面板接入动态范围与 HDR 输出切换；所有子选项保留 `.onExitCommand` 逐层返回控制栏，防止误退出播放器。
- 更新 [TVUnifiedPlayback.swift](../../../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift) 与 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)：
  - `TVPlaybackSourceAdapter.Resource` 承载外挂字幕清单、`savedAudioTrackID`、`savedSubtitleTrackID`、`savedSubtitlesDisabled` 与 `contentDynamicRangeHint`，覆盖 `.file`、`.network`、`.jellyfin`、`.plex` 与新增 `.emby`。
  - `TVNASFiles` + `TVNASPlayerView` 自动匹配同目录旁路字幕并通过 `TVExternalSubtitleDataSource`（ID `10_000+`）注册进 `TVKSPlaybackControls`；`.readyToPlay` 后按断点自动还原音轨/字幕轨（若无禁用标记则自动激活同目录首条外挂字幕）。
  - `TVUnifiedPlaybackControls` 将 `TVHDRPreferences` 映射至 `KSOptions.destinationDynamicRange`（`.auto` 且未预设片源标签时保持 `nil` 以保留原生 HDR10/杜比视界透传），并在 `stop()` 调用 `options.playerLayerDeinit()` 释放 `preferredDisplayCriteria`。
  - 「我的 → 播放器」(`TVPlayerSettingsView`) 增补 HDR 输出策略与默认字幕样式全局设定。
- 更新 [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：
  - 新增 `testTVEmbySessionIsolationAndJellyfinParityFields` 与 `testTVUnifiedControlsSubtitlePreferencesHDRAndSidecar`。

## 3. 单元测试与签名构建验证

1. `NetworkMediaTests`（过滤 `TVPlaybackPreferencesTests|TaskAutomationTests|EmbyClientTests|MediaServiceDiscoveryTests`）：**29 项执行，0 失败**（其中 `TVPlaybackPreferencesTests` 3/3、`TaskAutomationTests` 3/3、`EmbyClientTests` 7/7、`MediaServiceDiscoveryTests` 16/16）。
2. `NastartTVTests`（Xcode 27.2 / `Apple TV 4K (3rd generation)` `tvOS 27.2` 临时模拟器，执行后 `trap` 销毁）：**82/82 通过（0 失败）**（含新增 Emby 槽位隔离/Jellyfin HDR 解码、音字幕样式与旁路匹配用例）。
3. 签名设备包与校验：
   - `NastartTV.app`（Xcode 27.2 `Debug-appletvos`）：`codesign --verify --deep --strict` 通过；可执行文件 SHA-256 `d0fffd68a512fc1c890112255c7df3b92bfb696f75dbc7b4918891f185478493`。
   - `Nastart.app`（Xcode 26.6 `Debug-iphoneos`）：`codesign --verify --deep --strict` 通过；可执行文件 SHA-256 `639dbce831cf7d736e2346e2277cfbe005ed8ca12263ab7563d211a2e496b556`。

## 4. 在位真机部署结果（2026-11-30）

| 设备 | UDID | 结果 | 偏好核对 / 说明 |
| --- | --- | --- | --- |
| Apple TV 4K (`Appletv`) | `00008110-000235903E99801E` | **已安装并启动** (`devicectl`) | `tvos-prefs-before/after` 18 项非诊断键完全一致 |
| iPad (A16) (`常立文的iPad`) | `00008120-000865400C920032` | **已安装并启动** (`devicectl`) | `ipad-prefs-before/after` 28 项非诊断键完全一致 |
| iPhone 13 (`iOS 16.3.1`) | `00008110-001E543122E0401E` | **已安装** (`ios-deploy -W` USB) | 保留 33 项非诊断键 |
| iPhone 18 Pro Max | `00008160-001468D401A0000A` | **未安装（外出未在家）** | 用户外出携带，晚间带回后可统一补装最新包 |

私有证据目录：`~/Library/Application Support/Nastart/DebugEvidence/2026-11-30-target7/`（未入库）。
