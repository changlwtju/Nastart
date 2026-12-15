# 栈列第 3 / 5 批：媒体库列表、文件浏览列表与外置播放器表单全面收口交接

- 日期：2026-12-14
- 依据方案：[STACKED-APP-LAYOUT-REVIEW.md](../../../design/STACKED-APP-LAYOUT-REVIEW.md)
- 代码来源：`/Users/lagransun/workspace/Nastart` 当前完整工作树（未 reset / clean / revert；未改动 Plus 门控、商品定价、NAS、证书、播放器主控或 tvOS）

## 1. 本批改动范围

1. **扫清 iOS 主工程所有剩余 `.nastartPageList()` 遗漏（第 3 批媒体目录＋第 2 批文件列表收口）**
   - [EmbyLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)：`EmbyLoginView` 接入 `.nastartStackedRoot()`。
   - [PlexLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/PlexLibraryView.swift)：`PlexLoginView`（移除冗余 `.scrollContentBackground(.hidden)`）与 `PlexCatalogView` 接入 `.nastartStackedRoot()`。
   - [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)：`NavidromeCategoryView`、`NavidromeFavoritesCollectionView` 与 `NavidromeRecentCollectionView` 统一切为 `.nastartStackedPageList()`（移除重复的 `.scrollContentBackground(.hidden)` / `.nastartPageTheme()` 链）；`NavidromeLoginView` 与内嵌的专辑／艺术家／歌单详情列表补齐 `.nastartStackedRoot()`。
   - [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)：`AudioStationCategoryBrowserView`、「我喜欢」与「最近播放」切为 `.nastartStackedPageList()`；登录表单与专辑／集合内嵌列表补齐 `.nastartStackedRoot()`。
   - [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)：`FileBrowserView` 列表分支补充 `.nastartStackedRoot()`。

2. **第 5 批播放器附属列表表单收口（不动播放器主控、视频画面与音视频引擎）**
   - [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)：`SharedPlaybackExternalPicker`（外置播放器选取表单）将条目收进 `Section { ... }.nastartListSection()`，统一应用 `.nastartStackedPageList()` 与 `.navigationBarTitleDisplayMode(.inline)`。

3. **回归单测测试夹具修复**
   - [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)：`AppearanceStoreInjectionTests.testBatch1CommandCenterIsFreeWhileGlassDeckAndCloudSyncPauseNonDestructivelyOnExpiry()` 在跑全量 `NastartTests` 时受 `NASTART_NO_ICLOUD` 编译宏影响（`database == nil` 会重置 `sync.icloud.enabled.v1`），改为注入隔离的 `MockCloudSyncDatabase()`，确保 Debug / Release 下均可稳定校验过期保留偏好行为。

## 2. 离线自动化与构建验证（最后一次编辑后）

- **iPad A16 模拟器（`E34E8DD8-0C53-4D24-BB2A-E896E7366544`，先 `shutdown` + `boot` 清除历史横屏锁态）**：
  - `NastartUITests / OfflineMediaUITests`（5 项：`testStackedAudioPlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow`、`testStackedNavidromePlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow`、`testStackedMineSplitKeepsAppearancePaneWhenDebugPlusTogglesOffOnPad`、`testStackedSeriesPathCollapsesOnNarrowPortraitWindow`、`testStackedLaunchpadServiceSheetsAndSearchSubpages`）：**5/5 passed, 0 failures**。
- **iPhone 13 模拟器（`FB419079-E9C7-40A0-97D9-7F884CED5777`）**：
  - `NastartUITests / OfflineMediaUITests`（4 项：`testStackedAudioPlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow`、`testStackedNavidromePlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow`、`testStackedLaunchpadServiceSheetsAndSearchSubpages`、`testStackedDevicesAndTasksSubpagesUnderFreeEntitlement`）：**4/4 passed, 0 failures**。
  - `NastartTests` 指定 8 套件（`AppearanceStoreInjectionTests` `7/7`、`AudioLyricsTests` `53/53`、`AudioPlaylistRecentsCarPlayTests` `11/11`、`MediaPlaybackQueueTests` `21/21`、`MiniPlayerTests` `16/16`、`NonPlaybackPolicyTests` `201` 含 `1` 跳过、`TaskNotificationTests` `11/11`、`VideoPlayerGestureAndPictureTests` `8/8`）：**328 executed, 1 skipped (pre-existing), 0 failures**。
  - *附注*：全量 `NastartTests`（960 项）此前实测中唯一与本次无关的失败项为既有的 `PlaybackNextCoreTests.testPiPRetiredControllerCannotStopCurrentPendingRestore`（[PlaybackNextCoreTests.swift#L11243](../../../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift#L11243)，在无硬件 PiP 的模拟器上 `AVPictureInPictureController` 返回 `nil`），本次未改动播放器测试。
- **通用 iOS 无签名构建（`ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`）**：`Debug` 与 `Release` **均 `BUILD SUCCEEDED`**。

## 3. 交 Muse 最小真机核对要点（可随下一轮 iOS Debug 签装顺带核验）

1. 在免费「栈列」下抽查 **Emby / Plex / Navidrome / Audio Station** 登录页、目录与「我喜欢 / 最近播放」及 **设备 → 文件** 列表行高与边距，以及视频播放器外置打开弹窗（`SharedPlaybackExternalPicker`）的组距与收起行为。
2. 原定的 **Plus Sandbox / CloudKit 前置核查**（[GEMINI-2026-12-14-PLUS-BATCH1-CLOSEOUT-AND-SANDBOX-PREFLIGHT.md](GEMINI-2026-12-14-PLUS-BATCH1-CLOSEOUT-AND-SANDBOX-PREFLIGHT.md)）、**Audio AirPlay A/B 实声** 与 **TV 实体遥控** 各自独立继续。
