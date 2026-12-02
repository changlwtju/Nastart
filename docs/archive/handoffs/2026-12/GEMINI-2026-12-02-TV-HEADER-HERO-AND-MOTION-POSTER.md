# 2026-12-02 Apple TV 启动台顶部栏收口、详情页剧照居中全宽与双端动态海报交付

**交接日期**：2026-12-02（紧随 `9c54553` 后的 Apple TV 主界面与影视视觉动效精修批）  
**私有真机证据目录**：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/20261202-tv-polish-motion/`

---

## 1. 解决的三类核心问题与源码改动

1. **Apple TV 启动台顶部栏混乱收口（[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)）**
   - 移除 `TVNASOverview` 顶部与浮动 Tab 栏重复的 `"启动台 / 设备状态与常用服务，一处掌握"` `TVPageHeading`、独立大图块刷新按钮，以及右侧三行堆叠状态文本（含静态 `"资源状态已更新"`）。
   - 收敛为单一水平 **DSM 主机顶部摘要栏**：左侧 `TVIconBadge` + `status.name` (`TVType.title`) + `model · DSM version`；右侧同一 `.focusSection()` 内置「在线绿点 · 运行时长」紧凑胶囊与匹配风格的 `刷新` 胶囊按钮（`TVCapsuleButtonStyle()`）。
2. **Apple TV 影片详情页简介全宽伸展与垂直居中（[MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift)、[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)、[TVEmbyView.swift](../../../../tvos/NastartTV/Sources/TVEmbyView.swift)、[TVPlexView.swift](../../../../tvos/NastartTV/Sources/TVPlexView.swift)）**
   - 取消 `MediaDetailSummary` 在 tvOS 下的 `maxWidth: 840` 硬限，改为 `.frame(maxWidth: .infinity, alignment: .leading)`，让简介完整延展至海报背景卡片右侧边缘；调整水平遮罩梯度（`[.black.opacity(0.80), .black.opacity(0.56), .black.opacity(0.38)]`）确保右侧文字在高亮海报区域同样清晰锐利。
   - `MediaDetailHero` tvOS 容器由 `ZStack(alignment: .bottomLeading)` + `HStack(alignment: .bottom)` 改为 `ZStack(alignment: .leading)` + `HStack(alignment: .center, spacing: 36)`（`.frame(minHeight: 540)`、上下留白 `44`），使左海报与右侧片名/标签/简介/操作按钮在海报背景框内垂直居中，消除顶部大块空隙。
   - 顺带将 `TVEmbyDetailView` 与 `TVPlexDetailView` 同步迁入 `MediaDetailHero` + `TVHeroSecondaryButtonStyle()`，保持三家媒体服务在 Apple TV 上同一套高级卡片质感。
   - 将 `TVOverviewLayout.shouldCollapse` 的测算字号同步到 `26pt`。
3. **双端通用「动态海报 / 背景展示」动效（[MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift)、[MediaPosterCard.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaPosterCard.swift)、[TVJellyfinClient.swift](../../../../tvos/NastartTV/Sources/TVJellyfinClient.swift)、[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)）**
   - 在共享 `NetworkMedia` 中新增纯 SwiftUI GPU 合成的 `MediaMotionBackdrop`：为所有平台的 `MediaDetailHero` 背景（**iPhone / iPad / Apple TV 全端的 Jellyfin、Emby、Plex 与 SMB/WebDAV 媒体详情页**）、iOS `JellyfinHeroSlide` 精选头图及 tvOS `TVLibraryArtwork` 提供温和 Ken Burns 慢速推拉平移（`1.01 <-> 1.08`、`16s` 往返，自动遵循 `@Environment(\.accessibilityReduceMotion)`）与柔和流光径向高光氛围。
   - 在 `TVBackdrop` 与 `TVJellyfinClient.backdropURL(_:index:width:)` 补充多张背景图轮播交叉淡入（当条目存在多张 `BackdropImageTags` 时每 10 秒淡入切换）。
   - 为 `MediaDetailHero` 竖版海报与 `MediaPosterCard` 全端墙卡片增加渐变高光描边，并在 tvOS `MediaPosterFocusFrame` 增加焦点斜向玻璃光泽掠影。

---

## 2. 本批自动化测试验证

- `swift test --package-path ios/Nastart/Packages/NetworkMedia`：`407` 执行 / `6` 既有跳过 / `0` 失败
- `NastartTVTests`（临时 `tvOS 27.2` 模拟器，测后销毁 `TEMP_TV_CLEANED`）：`83` 执行 / `0` 失败
- `NastartTVUITests`（`testOfflineSettingsNASNativeConfirmCancelAndFocus` & `testOfflinePlayerServicesRemainReadableAndMenuReturns`）：`2` 执行 / `0` 失败
- `NastartTests`（`iPhone 17e`，跳过实机播放队列 `-skip-testing:NastartTests/PlaybackNextCoreTests`）：`366` 执行 / `1` 既有跳过 / `0` 失败

---

## 3. 真机构建签名、保数据部署与启动截图核对

- **iOS Debug 包**（`Nastart.app/Nastart`）：`IOS_CODESIGN_OK`，SHA-256 `68eebef2aa8a0038d995b20d3c9c37149b3a8241ac9b13514a6d1bb5504a9b87`（`2026-12-02 20:21:30`）
- **tvOS Debug 包**（`NastartTV.app/NastartTV`）：`TV_CODESIGN_OK`，SHA-256 `781d6f15ca0988b29941e4c9745fc91b294d08832404e12c83a2b671ec1ffa32`（`2026-12-02 20:22:15`）

| 设备 (`UDID`) | 停止旧 PID | 保数据偏好核对 | 启动截图验证 |
| :--- | :--- | :--- | :--- |
| `iPhone 18 Pro Max` (`00008160-001468D401A0000A`) | `49818` | `PRE_KEYS: 39 -> POST_KEYS: 39` (`diff_keys: []`)，`REMEMBERED_HOST_PRESERVED: True` | `post-install-launch.png` 正常展示 `DS918+`（`CPU 10%`、`内存 21%`、`硬盘 5%`）。 |
| `常立文的iPad` (`00008120-000865400C920032`) | `7685` | `PRE_KEYS: 29 -> POST_KEYS: 29` (`diff_keys: []`)，`REMEMBERED_HOST_PRESERVED: True` | `post-install-launch.png` 正常展示 `DS918+`（`CPU 20%`、`内存 21%`、`硬盘 5%`）。 |
| `Appletv` (`00008110-000235903E99801E`) | `6675` | `PRE_KEYS: 19 -> POST_KEYS: 19` (`diff_keys: []`) | `post-install-launch.png` 已收敛顶部单一 DSM 状态摘要＋`刷新`胶囊与底部度量/Docker。 |
| `iPhone 13` (`8536819316572190` ECID) | 未连接配对 | 未更新（仍为 Wave 2B `00b44ffe…`） | 待设备解锁配对。 |
