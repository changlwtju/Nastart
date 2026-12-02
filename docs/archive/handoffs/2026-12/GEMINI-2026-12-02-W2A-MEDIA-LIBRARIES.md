# 2026-12-02 Phase 2 Wave 2A（`T09` + `T10` / `A-P1-06`：媒体库检索、分页与续播对齐）月度交接

## 一、本批范围与代码改动（12 处文件）

本批基于 `94c5092` 完成 `T09`（媒体库补全、分页、搜索、专辑展开与续播一致性）及 `T10` / `A-P1-06` 收口：

1. **Plex 续播时间戳优先级与子节点分页**
   - [PlexClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/PlexClient.swift)：`PlexMetadataWire` 与 `PlexMediaItem` 解析 `viewCount`、`lastViewedAt`、`updatedAt`；新增 `PlexMediaItem.serverResumeTimestamp` 与 `PlexResumePosition.seconds(for:localPosition:localUpdatedAt:)`，在服务端状态更新于本地或已完播（`(viewCount ?? 0) > 0 && (viewOffsetMs ?? 0) == 0`）时清理陈旧本地进度；新增 `childrenPage(_:ratingKey:start:size:)`（使用 `X-Plex-Container-Start` / `X-Plex-Container-Size` 返回 `(items, totalSize)`），原 `children(_:ratingKey:)` 复用 `childrenPage(..., size: 200).items`。
   - [PlexClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/PlexClientTests.swift)：新增 `testResumePositionRespectsTimestampsAndChildrenPageUsesContainerWindow`。
   - [PlexStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/PlexStore.swift)：新增 `childrenPage(ratingKey:start:)`（每页 `60`），`resumeSeconds(for:)` 委托给 `PlexResumePosition.seconds(...)`。
   - [PlexLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/PlexLibraryView.swift)：`PlexItemLink` 与 `PlexDetailView` 接入 `@ObservedObject private var resume = LocalPlaybackResumeStore.shared`；`PlexChildrenView` 支持基于 `nextOffset` / `hasMore` / `loadPage()` 的增量「加载更多」。

2. **Emby 库内全局视频搜索**
   - [EmbyClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/EmbyClient.swift)：`EmbyClient.items(...)` 支持 `searchTerm: String? = nil`（传入 `Recursive=true`、`SearchTerm`、`IncludeItemTypes=Movie,Series,Episode,Video`）。
   - [EmbyClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/EmbyClientTests.swift)：新增 `testItemsPassesSearchTermRecursiveAndVideoItemTypes`。
   - [EmbyLibraryStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryStore.swift) & [EmbyLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)：新增 `searchQuery`、`searchResults`、`isSearching`、`runSearch()`（`clearActiveSession()` 同步清空）及 `EmbyCatalogView` 内联搜索与结果货架。

3. **Navidrome 专辑分页加载**
   - [NavidromeStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeStore.swift) & [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)：专辑页大小由 `60` 提升至 `100`，新增 `hasMoreAlbums`、`isLoadingMoreAlbums`、`loadMoreAlbums()` 与列表底部的「加载更多专辑」按钮。

4. **Audio Station 全页签分页、目录/歌单搜索与专辑内检索**
   - [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)：页大小提升至 `200`；5 个页签（`albums` / `songs` / `artists` / `folders` / `playlists`）均支持 `hasMoreActiveTab` / `isLoadingMore` / `loadMoreActiveTab()`；新增 `loadAllSongs`（`maxCollectionPages = 20`，上限 `4000` 首）服务于 `loadAlbumSongs` 与 `loadArtistSongs`；`foldersSection` 与 `playlistsSection` 接入 `searchText` 过滤；`AudioStationTrackCollectionView` 新增 `searchQuery` 与 `.searchable(text: $searchQuery, prompt: "搜索曲目或艺术家")`。

5. **Jellyfin 音乐专辑跳转与曲目展开**
   - [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)：新增 `JellyfinEntryKind.musicAlbum`，将 `BaseItemKind.musicAlbum` 映射为 `.musicAlbum`（不再回退为单曲 `.audio`）；新增 `JellyfinLibraryStore.loadAlbumTracks(albumID:)`，并在 `JellyfinMediaRouteView` 中将 `.musicAlbum` 路由至 `JellyfinMusicAlbumView`。

## 二、离线测试、构建产物与三机实装核对

所有验证均在最终代码编辑完成后执行：

- **Swift Package 单元测试（`NetworkMediaTests`）**：
  - `swift test --filter "PlexClientTests|EmbyClientTests|SubsonicClientTests|AudioStationClientTests"`：**20/20 通过**（`AudioStationClientTests` 4/4、`EmbyClientTests` 8/8、`PlexClientTests` 3/3、`SubsonicClientTests` 5/5）。
- **iOS 主工程单元测试（`iPhone 17e` 模拟器 `AA9731E7-B98F-4721-914C-7BFD0337FD33`）**：
  - `xcodebuild test -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart`：**30/30 通过（`** TEST SUCCEEDED **`）**（`AppearanceStoreInjectionTests` 6/6、`CloudSyncStatusTests` 9/9、`MiniPlayerTests` 13/13、`ServiceVisibilityIdentityTests` 2/2）。
- **签名安装包核对（`2026-12-02`）**：
  - `Nastart.app`（`IOS_CODESIGN_OK`）：SHA-256 `30386a29a68dd632206f43326197de5cf87bfded595bb9b5048746335f56f4a2`
  - `NastartTV.app`（`TV_CODESIGN_OK`）：SHA-256 `09f076ad7545e1d282b177c08c112865f69a61b8ec56ad76c8785f983d876c00`
- **保留数据覆装与偏好零漂移核对**（证据目录：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/20261202-w2a/`）：
  - **iPad (A16)**（`00008120-000865400C920032`，`iPad15,7`，`iPadOS 26.6`）：PID `7357` -> `7381`，偏好 `29 -> 29`（`diff_keys=[]`），首屏截图 `post-install-launch.png`（`1640x2360`）。
  - **Apple TV 4K**（`00008110-000235903E99801E`，`AppleTV14,1`，`tvOS 27.2`）：PID `6449` -> `6461`，偏好 `19 -> 19`（`diff_keys=[]`），首屏截图 `post-install-launch.png`（`3840x2160`）。
  - **iPhone 13**（`00008110-001E543122E0401E`，`iPhone14,5`，`iOS 16.3.1`）：PID `30432` -> `30461`，偏好 `38 -> 38`（`diff_keys=[]`），首屏截图 `post-install-launch.png`。
  - **iPhone 18 Pro Max**：随用户外出（`unavailable`），本批未触碰。
- **iPhone 13 WDA 真机链路验证**：
  - 通过「存储与媒体 → Audio Station → 电影大灌篮原声」实测打开 `AudioStationTrackCollectionView`，确认 `XCUIElementTypeSearchField`（`搜索曲目或艺术家`）可交互渲染并截屏存证 `audiostation_album_searchable.png`，随后返回 `DS918+` 首页。
