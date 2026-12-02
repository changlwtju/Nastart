# 2026-12-02 全端电影级 Cinema Hero 详情页与 DS One 对标 UI/UX 精修

- **完成日期**：2026-12-02
- **真机包身份**：
  - `Nastart.app/Nastart`（Debug，SHA-256 `0b99cdc252ceef58285815f81316678e4dbab8fd6381c11eaf61d33886902fda`，构建时间 `2026-12-02 23:49:11 +0800`）
  - `NastartTV.app/NastartTV`（Debug，SHA-256 `2813629976d694230e0a48f8fe618b101c5a2604cea58fd7a8bbef1d9dacdcaf`；`NastartTV.debug.dylib` `5823ada4c11fcde1feca943ddbbefef175de8f8f8973e1b5302c1bd2fd3130b0`，构建时间 `2026-12-02 23:49:06 +0800`）

---

## 1. 核心功能与 UI 重塑内容

1. **海报主色调实时萃取与氛围画布（`NetworkMedia` 跨端共享）**：
   - 新增 [MediaAmbientPalette.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaAmbientPalette.swift)（`CGImage`/`Data`/`UIImage` 16×16 采样加权下半幅主色，限制过亮亮度并输出影院级渐变色带）与 `MediaAmbientBackdropCanvas`；重构 [AudioArtworkAppearance.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioArtworkAppearance.swift) 复用 `MediaAmbientPalette` 像素采样逻辑消除重复计算，[MediaPresentationTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/MediaPresentationTests.swift) 新增色板萃取与过亮钳制单测。
2. **iPhone / iPad Cinema Hero 全出血详情页落地**：
   - 在 [MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift) 新增 `MediaCinemaDetailHero`、`MediaEditorialTitleBlock`、`MediaEditorialSpecStrip`、`MediaFrostedOverviewCard` 与 `MediaCinemaPrimaryButtonStyle` / `MediaCinemaAuxButtonStyle` / `MediaCinemaCircleIconStyle`；海报全出血延伸至透明导航栏下方（保留下拉弹性放大 + 上滑 `0.35x` 视差，底部平滑羽化融于主色调氛围底板），居中 ClearLogo（无图回退衬线/粗体标题）、单行参数/毛玻璃规格胶囊（评分 / 日期 / 分类 / 规格）与单一支配级毛玻璃播放大胶囊+紧凑辅助按钮。
   - 同步接入 Jellyfin（[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)，补齐 `.logo` ImageType 与 `logoURL(for:)`）、Emby（[EmbyClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/EmbyClient.swift) `Images/Logo`、[EmbyLibraryStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryStore.swift)、[EmbyLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)）、Plex（[PlexLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/PlexLibraryView.swift)）与本地网络影库（[LibraryPosterWall.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift)）。
3. **Apple TV 全屏 Cinema Detail 重构（对齐 DS One TV 样式）与焦点精确对齐**：
   - 取消外部圆角卡片外框，改为 **100% 边缘到边缘全屏幕剧照背景**（`.ignoresSafeArea(.container, edges: [.top, .horizontal])` + 双向压暗渐变 + 左侧对齐 ClearLogo + 2 行元数据与规格胶囊 + 圆角毛玻璃简介框 `MediaFrostedOverviewCard` + 渐变主播放胶囊 + 圆形毛玻璃图标副按钮，去掉左下角冗余小竖海报），覆盖 [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)（新增 [TVModels.swift](../../../../tvos/NastartTV/Sources/TVModels.swift) `ImageTags` 与 [TVJellyfinClient.swift](../../../../tvos/NastartTV/Sources/TVJellyfinClient.swift) `logoURL`）、[TVEmbyView.swift](../../../../tvos/NastartTV/Sources/TVEmbyView.swift) 与 [TVPlexView.swift](../../../../tvos/NastartTV/Sources/TVPlexView.swift)。
   - 修复 Hero 内横向移动 (`tv.play` ↔ `tv.play.restart`) 重复触发 `vertical.scrollTo("tv.detail.hero")` 与水平安全区 80pt 坐标偏移导致的 `testOrderedDetailFocusRoundTrip` 焦点判定错位问题，恢复原生焦点帧率与屏幕全局坐标 pixel-for-pixel 对齐。
4. **iOS DS One 对标 P0/P1 精修**：
   - [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) 收口为高密度一屏双分组卡（`defaultMinListRowHeight = 44` 与紧凑分组头）；[TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift) 统一 `TaskRow` 活动/待办/历史徽章色彩语义；[EmbyLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift) `EmbyCatalogView` 升级为 2/3 列 `16:9` 媒体库封面卡 + 搜索胶囊 + 横向「继续观看」货架。

---

## 2. 最终源码后测试结果（零新增失败）

- **`NetworkMedia` SwiftPM**（`swift test --package-path ios/Nastart/Packages/NetworkMedia --skip HTTP --skip TransportIntegration`）：**371 项执行 / 6 项既有跳过 / 0 失败**。
- **`iPhone 17e` iOS 模拟器 `NastartTests`**（`-skip-testing:NastartTests/PlaybackNextCoreTests`）：**366 项执行 / 1 项既有跳过 / 0 失败**（`** TEST SUCCEEDED **`）。
- **`Apple TV 4K (3rd gen)` tvOS 27.2 临时模拟器**：`NastartTVTests` **84/84 通过** + `NastartTVUITests` 离线 4 项（`testOrderedDetailFocusRoundTrip`、`testOfflineHeroActionsRecoverWhenRetryAndOverviewDisappear`、`testCastEdgesMoveUpToHeroAndDownToRelatedShelf`、`testOfflineTasksFocusSwitchingAndHeaderButtons`）**4/4 通过 / 0 失败**（`** TEST SUCCEEDED **`）。

---

## 3. 全四台真机保数据更新核验

| 设备 (`UDID` / 通道) | 偏好前后核对 | 域名保留 / 启动状态 |
| :--- | :--- | :--- |
| `Appletv` (`00008110-000235903E99801E`, `devicectl`) | `PRE_KEYS: 20 -> POST_KEYS: 20` (`diff_keys: []`) | 嵌入库与严格签名校验通过，已拉起运行 |
| `常立文的iPad` (`00008120-000865400C920032`, `devicectl`) | `PRE_KEYS: 29 -> POST_KEYS: 29` (`persistent_diff: []`，仅 StoreKit/diagnostics 运行态变化) | `REMEMBERED_HOST_PRESERVED: True`，已拉起运行 |
| `iPhone 18 Pro Max` (`00008160-001468D401A0000A`, `devicectl`) | `PRE_KEYS: 39 -> POST_KEYS: 39` (`persistent_diff: []`，仅 `diagnostics.entries.v1` 运行态变化) | `REMEMBERED_HOST_PRESERVED: True`，已拉起运行 |
| `iPhone 13` (`00008110-001E543122E0401E`, USB `ios-deploy` / `pymobiledevice3`) | `PRE_KEYS: 38 -> POST_KEYS: 38` (`persistent_diff: []`, `all_diff: []`) | `REMEMBERED_HOST_PRESERVED: True`，已拉起 `PID 31359` |
