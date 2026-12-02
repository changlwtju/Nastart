# 2026-12-02 详情页 2.5D 光效运镜 + Wi-Fi 无预告 12 秒正片精选片段循环（四终端同步上线）

**交接日期**：2026-12-02（紧随 `b7cd8970` 后按用户确认路线落地实现）  
**私有真机证据目录**：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/20261202-25d-clip-preview/`

---

## 1. 落地实现清单

1. **端侧显著 2.5D 运镜与双色氛围光效（所有网络保底生效）**（[MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift)）
   - 将 `MediaMotionBackdrop` 推拉缩放幅度提升至 `1.02 <-> 1.13`、斜向平移 `±18pt X / ±10pt Y`（`14s` 往返），叠加暖琥珀（`0.94, 0.50, 0.28`）与冷影院蓝（`0.24, 0.52, 0.88`）双色漂移氛围光晕及投影微流光；前景竖版海报同步加入 5pt 轻盈浮沉视差（`posterFloat`）。
2. **Wi-Fi / 有线网络下无 `-trailer` 时自动播 12 秒正片高光静音循环（防蜂窝流量与防全片拉流）**
   - 新增跨平台契约 `MediaLivePreviewSource`（区分 `.trailer` 与 `clipDuration: 12` 的 `.highlightClip`，`highlightStartSeconds(forDuration:)` 对 2 分钟以上影片自动取约 `18%` 偏移点，限制在 `[30s, 900s]` 内以避开片头黑屏/演职员表）。
   - 新增 `MediaLiveNetworkPolicy`（基于 `NWPathMonitor` 实时识别非昂贵/非受限的 `.wifi` 或 `.wiredEthernet` 接口），蜂窝网络下自动关闭片段拉流并退回 2.5D 动态剧照。
   - `LiveTrailerController` 支持两套循环：本地真预告走 `AVQueuePlayer` + `AVPlayerLooper`；正片片段走有界 `AVPlayer`（`preferredForwardBufferDuration = 4.0`）+ `0.5s` 周期监测，在 `>= 12s` 时无缝回跳 `clipOrigin` 循环，离屏或拉起正片播放（`previewPaused`）立即停止释放。
   - 详情头图胶囊区分显示「`实况预告`」与「`实况片花`」（iOS/iPadOS 支持点按切换静音/开声，Apple TV 保持非焦点提示）。
3. **四端全来源同步接入与显式开关**
   - **Jellyfin（iPhone / iPad）**：[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) `JellyfinLibraryStore.livePreviewSource(for:allowClip:)` 与 `JellyfinDetailHeader` 接入。
   - **Jellyfin（Apple TV）**：[TVJellyfinClient.swift](../../../../tvos/NastartTV/Sources/TVJellyfinClient.swift) 与 [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) 的 `TVJellyfinSpotlightCarousel` 与 `TVDetailView` 全部接入（1280x720 / 4 Mbps HLS 有界流 + `StartTimeTicks`）。
   - **Emby（iPhone / iPad / Apple TV）**：[EmbyClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/EmbyClient.swift)、[EmbyLibraryStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryStore.swift)、[EmbyLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift) 与 [TVEmbyView.swift](../../../../tvos/NastartTV/Sources/TVEmbyView.swift) 统一接入 `LocalTrailers` 与 12 秒精选片段（自签名证书主机安全绕过直接流）。
   - **外观开关**：[AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift) 新增 `liveClipPreviewOnWiFi`（默认开启），并在 [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)（`appearance.liveClipPreviewOnWiFi`）、[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)（`tv.appearance.liveClipPreviewOnWiFi`）与双语 [en.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) / [zh-Hans.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) 对齐开放控制。

---

## 2. 本批自动化测试验证（全部在最终改动后通过）

- `swift test --package-path ios/Nastart/Packages/NetworkMedia`：`407` 执行 / `6` 既有跳过 / `0` 失败
- `NastartTVTests`（含新增 [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift) `testLivePreviewHighlightOffsetBounds`，临时 `tvOS 27.2` 模拟器测后已销毁）：`84` 执行 / `0` 失败
- `NastartTVUITests`（`testOfflineSettingsNASNativeConfirmCancelAndFocus` & `testOfflinePlayerServicesRemainReadableAndMenuReturns`）：`2` 执行 / `0` 失败
- `NastartTests`（`iPhone 17e`，`-skip-testing:NastartTests/PlaybackNextCoreTests`）：`366` 执行 / `1` 既有跳过 / `0` 失败

---

## 3. 全部 4 台真机签名部署与保数据核验

- **iOS Debug 包**（`Nastart.app/Nastart`）：`IOS_CODESIGN_OK`，SHA-256 `36bf25a206a786ae8c3954ea6bb0adc88d8773eade031d23991bf01309dad94c`（`2026-12-02 21:05:04`）
- **tvOS Debug 包**（`NastartTV.app/NastartTV`）：`TV_CODESIGN_OK`，SHA-256 `60dc5ce247b2f45bfa089819c9a11fd909997007190b2c8a7ff84466ab552ea0`（`2026-12-02 21:05:23`）

| 设备 (`UDID` / 通道) | 停止旧 PID | 保数据偏好核对 | 启动与截图验证 |
| :--- | :--- | :--- | :--- |
| `iPhone 18 Pro Max` (`00008160-001468D401A0000A`, devicectl) | `50023` | `PRE_KEYS: 39 -> POST_KEYS: 39` (`diff_keys: []`)，`REMEMBERED_HOST_PRESERVED: True` | 截屏正常展示 `DS918+`（`CPU 25%` / `RAM 21%` / `硬盘 5%`）。 |
| `常立文的iPad` (`00008120-000865400C920032`, devicectl) | `7719` | `PRE_KEYS: 29 -> POST_KEYS: 29` (`diff_keys: []`)，`REMEMBERED_HOST_PRESERVED: True` | 截屏正常展示 `DS918+`（`CPU 26%` / `RAM 21%` / `硬盘 5%`）。 |
| `Appletv` (`00008110-000235903E99801E`, devicectl) | `6690` | `PRE_KEYS: 19 -> POST_KEYS: 19` (`diff_keys: []`) | 截屏正常展示单栏 DSM 顶栏与 `Docker 服务`（`CPU 24%` / `内存 21%`）。 |
| `iPhone 13` (`00008110-001E543122E0401E`, USB iOS 16.3.1) | `31133` | `PRE_KEYS: 38 -> POST_KEYS: 38` (`diff_keys: []`)，`REMEMBERED_HOST_PRESERVED: True` | USB 启动 PID `31162` 截屏正常展示 `DS918+`（`CPU 29%` / `RAM 21%` / `硬盘 5%`）。 |
