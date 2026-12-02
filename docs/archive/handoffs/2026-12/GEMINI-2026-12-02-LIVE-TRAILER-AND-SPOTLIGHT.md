# 2026-12-02 实况动态海报、本地预告流与 Apple TV 精选轮播全端同步

**交接日期**：2026-12-02（紧随 `152a5f44` 后的双端实况动态海报与预告预览批）  
**私有真机证据目录**：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/20261202-live-motion-poster/`

---

## 1. 设计取舍与三端新增能力

1. **跨端实况预告播放层 `MediaLiveTrailerOverlay`**（[MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift)）
   - 基于轻量 `AVQueuePlayer` + `AVPlayerLooper`（`AVPlayerLayer` `.resizeAspectFill`，禁用外部投屏与亮屏锁，前向缓冲 `1.5s`）在 `0.85s` 静止防抖后起播本地预告片；就绪后以 `0.7s` 交叉淡入覆于 Ken Burns 剧照上方，若无本地预告或网络/解码失败则静默维持动态剧照轮播。
   - **静音与防冲突机制**：在 iPhone/iPad 详介页左上角提供「实况预告 + 静音/开声」一键切换胶囊；在 Apple TV 详介页与精选栏保留不抢占焦点的「实况预告 · 静音」标识；正片播放拉起时（`trailerPaused == true`）及页面退场自动暂停清理播放器。
   - 接入 `appearance.livePosterPreview` 全局开关（默认开启，并协同遵守系统 `accessibilityReduceMotion`）。
2. **Apple TV 媒体库精选轮播与本地预告流**（[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)、[TVJellyfinClient.swift](../../../../tvos/NastartTV/Sources/TVJellyfinClient.swift)、[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)）
   - 新增 `TVJellyfinClient.localTrailerStreamURL(for:)` 请求 Jellyfin `/Users/{userID}/Items/{id}/LocalTrailers` 并协商兼容直连或转码流。
   - `TVLibraryView` 顶部新增 `TVJellyfinSpotlightCarousel`（整合继续观看与最新添加前 5 部作品，支持背景 Ken Burns、多剧照轮播、实况预告自动起播、遥控聚焦自动暂停切换及「查看详情 / 下一部」快捷操作）。
   - `TVDetailView` 详情头图接入 `localTrailerStreamURL` 与 `playback != nil` 互斥暂停。
   - `TVAppearanceSettings` 新增「实况动态海报与预告预览」开关（`tv.appearance.livePosterPreview`）。
3. **iPhone / iPad 多剧照轮播、本地预告流与 Emby 详情背景**（[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[EmbyLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)、[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)、[AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)）
   - `JellyfinMediaEntry` 保留最多 4 张 `backdropImageTags`；`JellyfinLibraryStore` 新增 `imageURL(..., backdropIndex:)`（调用 `Paths.getItemImageByIndex`）与 `localTrailerStreamURL(for:)`（按容器自动选静态直连或 `master.m3u8` 8 Mbps 限制流）。
   - `JellyfinHeroCarousel`（`JellyfinHeroSlide`）与 `JellyfinDetailHeader` 均接入 `JellyfinCyclingBackdrop` 多剧照 8 秒平滑轮播，`JellyfinDetailHeader` 同时挂载 `MediaLiveTrailerOverlay` 并在发起正片播放时互斥暂停。
   - `EmbyDetailView` 详情头图背景由纯黑改为柔和模糊海报（`EmbyArtwork.blur(radius: 14)`），纳入动态背景质感。
   - `AppearanceSettingsView` 新增「实况动态海报与预告预览」开关（[en.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)、[zh-Hans.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) 保持双语对齐）。

---

## 2. 本批编译与自动化回归结果

- `plutil -lint` 双语 `.strings`：`OK`
- `swift test --package-path ios/Nastart/Packages/NetworkMedia`：`407` 执行 / `6` 既有跳过 / `0` 失败
- `NastartTVTests`（临时 `tvOS 27.2` 模拟器，测后已清除 `TEMP_TV_CLEANED`）：`83` 执行 / `0` 失败
- `NastartTVUITests`（`testOfflineSettingsNASNativeConfirmCancelAndFocus` & `testOfflinePlayerServicesRemainReadableAndMenuReturns`）：`2` 执行 / `0` 失败
- `NastartTests`（`iPhone 17e`，`-skip-testing:NastartTests/PlaybackNextCoreTests`）：`366` 执行 / `1` 既有跳过 / `0` 失败

---

## 3. 真机部署签名与保数据核验

- **iOS Debug 包**（`Nastart.app/Nastart`）：`IOS_CODESIGN_OK`，SHA-256 `6ce9795a5cb7d626ddae141af0bc5dbbaac28ee8933eb3fd23cbef0482266a8c`（`2026-12-02 20:41:09`）
- **tvOS Debug 包**（`NastartTV.app/NastartTV`）：`TV_CODESIGN_OK`，SHA-256 `9109d382c4d2beb5918ab6b013cf1df93b3b6cb446c8d2882840c0989da28e9b`（`2026-12-02 20:41:29`）

| 设备 (`UDID`) | 停止旧 PID | 偏好与主机保留检查 | 启动截图 |
| :--- | :--- | :--- | :--- |
| `iPhone 18 Pro Max` (`00008160-001468D401A0000A`) | `50001` | `PRE_KEYS: 39 -> POST_KEYS: 39` (`diff_keys: []`)，`REMEMBERED_HOST_PRESERVED: True` | 首页与遥测展示正常。 |
| `常立文的iPad` (`00008120-000865400C920032`) | `7711` | `PRE_KEYS: 29 -> POST_KEYS: 29` (`diff_keys: []`)，`REMEMBERED_HOST_PRESERVED: True` | 首页与遥测展示正常。 |
| `Appletv` (`00008110-000235903E99801E`) | `6685` | `PRE_KEYS: 19 -> POST_KEYS: 19` (`diff_keys: []`) | 保留当前媒体库入口与设置现场，正常启动。 |
| `iPhone 13` (`00008110-001E543122E0401E`, iOS 16.3.1 USB) | `31112` | `PRE_KEYS: 38 -> POST_KEYS: 38` (`diff_keys: []`)，`REMEMBERED_HOST_PRESERVED: True` | USB 通道保数据覆装，PID `31133` 正常启动并截屏验证。 |
