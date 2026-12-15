# 2026-12-06 Gemini 阶段交接：Audio Station 目录防护、移动首页重构、电视播放融底居中与跨端歌曲操作

## 1. 范围、基线与保留边界

- **工作区**：`/Users/lagransun/workspace/Nastart`
- **基线**：`main@9f6f095c` 加既有完整未提交与未跟踪工作树（未执行 `reset`、`clean`、覆盖或回退任何其他批次改动）。
- **延续保留项**：
  - 保留此前已完成的 `SYNO.AudioStation.Cover` `method=getcover` 空 `album_artist_name` 传参修正，及同授权/同版次/404 回填/200 原图优先/磁盘缓存严格校验。
  - **未执行任何真机覆盖安装或改机**（iPad、iPhone 13、iPhone 18 Pro Max、Apple TV 保持现状），交付代码、离线测试、模拟器回归与通用真机 `Release` 编译产物给 Muse／用户逐项上机验收。
  - **未改动真实 NAS 文件、目录结构、真实歌单、用户凭据、DSM 连接地址与证书策略**；全部分析与写操作回归均使用只读网页检查或隔离离线夹具完成。

## 2. 按顺序实现的四项任务与根因结论

### 2.1 目录循环与重复打开防护（优先落地）

- **真实 DSM 只读复现结论**（此前通过已授权 Safari 会话只读抓取 `SYNO.AudioStation.Folder`）：根级 `method=list` 返回两个同名 `"music"` 目录但服务端 ID 不同（`dir_1` 对应 `/music`，`dir_2` 对应 `/video/media/music` → `dir_30` → 专辑子目录），`title` 相同仅 `id`/`path` 不同。
- **代码根因**：
  1. 移动端 `AudioStationCategoryBrowserView` 从首页「曲库 → 文件夹」进入后未同步 `store.selectedTab = .folders`（默认仍为 `.albums`），导致 `openFolder` 触发 `loadActiveTab()` 时错刷专辑列表；且旧实现先同步改 `folderBreadcrumbs` 再异步请求，快速连点或乱序回包可导致层级与内容错位。
  2. 共享接口、iOS/iPadOS 与 Apple TV 端原先均未系统过滤自环（子项 ID 等于当前父 ID）、祖先环（子项 ID 已在面包屑路径中）及同父重复 ID 行。
- **改动**：
  - [AudioStationClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift)：新增 `AudioStationFolderNavigationState`（`sanitize`、`beginOpen`、`beginBreadcrumb`、`beginReloadCurrent`、`commit`、`fail`），严格依据服务端稳定 `id` 拦截自环、祖先循环、同父重复行、快速连点与乱序过期回包，同时保留合法同名但不同 `id` 的子目录；并在 `folders(_:id:offset:limit:)` 内部先行过滤自环与重复行。
  - [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift) 与 [TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)：双端 `AudioStationStore` / `TVAudioStationStore` 接入 `folderNavigation`；`openFolder` 与面包屑跳转直接执行目录请求并由代次守卫提交，同时在 `AudioStationCategoryBrowserView` 显式同步 `store.selectedTab = tab`。
- **回归测试**：
  - [AudioStationClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/AudioStationClientTests.swift)：`testFolderNavigationGuardsCycleDoubleTapOutOfOrderAndNavigateUp`、`testFoldersSanitizeSelfLoopDuplicateIDsAndPreserveLegitimateSameNameSubfolders`
  - [AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift)：`testAudioStationStoreFolderGuardsLoopDoubleTapStaleResponsesAndSameNameSubfolders`
  - [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：`testTVAudioStationStoreFolderGuardsLoopDoubleTapOutOfOrderAndSameNameSubfolders`

### 2.2 iPhone / iPad Audio Station 首页

- **改动**：
  - [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)：移除旧版仅展示两张且不可横滑的「我的专辑」大卡网格，改为单行直达入口「`我的专辑 · 查看全部`」（`audiostation.home.albums.all`，显示总数，直接推入完整专辑页而不绕道「曲库」）；下方「发现」展示前 24 张专辑并采用标准触屏横向封面架。
  - [AudioArtworkAppearance.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioArtworkAppearance.swift)：去掉「发现」卡片的当前项主题色描边、`.isSelected` 特征与强制分页吸附（改为 `.normal` `decelerationRate` 标准触屏横滑），为卡片封面与标题绑定稳定 `.id(album.id)`；通过 `FeaturedAlbumTouchTapRecognizer` 在横滑、快拨、反拨减速期间及短拖动后拦截点击（不误开详情，仅明确静态点按触发），并保留竖向拖动交回外层页面 ScrollView 与 VoiceOver 聚焦顺序 / 前后调节 / 激活能力。
  - 同步对齐 [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift) 中 4 条依赖旧两卡或旧视口溢出的首页 UI 用例及 [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) `--offline-audio-short-portrait` 测试夹具。

### 2.3 Apple TV 播放页构图与底部双组居中

- **改动**：
  - [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)：
    - `TVAudioArtworkLayout` 上移非铺满封面的中心纵坐标（`centerY = 0.355`），使方图/竖图主体完整清晰地停留在底栏上方而不被裁成 16:9；高清横图铺满画布，低清图按原像素保持小尺寸不放大冒充高清，无图维持原渐变主题。
    - `artworkBackdrop` 按电影详情融合效果将方图/竖图主体与外围同色模糊延展（`AudioNowPlayingBackdrop`）、外围径向暗角与底部影院渐暗叠加，前景采用柔化圆角并保留像素锐度。
    - `bottomControlDock` 将底部拆为上下两组各自居中：**第一组** `[上一曲, 播放/暂停, 下一曲]` 使用对称 `64×64` 占位槽，确保首曲缺「上一曲」或尾曲缺「下一曲」时中央播放/暂停键横坐标零偏移；**第二组** `[歌词, 队列, 更多]` 居中排在下方并统一 `34×34` 圆角按钮。保留全宽进度条、遥控焦点往返、Menu 两级返回、定位恢复播放意图与 `reduceMotion` 支持。
  - [TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift) 与 [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift)：新增 `--offline-audio-stage-nocturne`（《以父之名》/《夜曲》/《七里香》）首/中/尾曲与《夜曲》同帧对照回归，并按两行居中焦点对齐更新 `mode.lyrics -> .up -> transport.prev -> .right -> transport.play`。

### 2.4 跨端歌曲操作（加入歌单与真实喜欢区分）

- **服务端能力核实**：经同授权查看 `SYNO.API.Info` 与 Audio Station 网页脚本，确认群晖服务端支持 `SYNO.AudioStation.Playlist` `method=updatesongs`（POST `offset=-1&limit=0&songs=...`）增改个人/普通歌单并可用 `method=getinfo` 刷新结果，但**不提供跨端用户「喜欢」状态同步接口**（仅有首页容器 `SYNO.AudioStation.Pin` 与 1–5 星评分 `song_rating`/`setrating`）。因此严守边界：
  - 不把 Synology 星级评分或临时播放队列混作「喜欢」；
  - 明确区分并文案告知「喜欢（仅本机收藏）」，使用按服务器 URL 与用户名隔离的持久化本机存储（`AudioStationLocalFavoritesStore`），并由固定说明 `AudioStationSongFavoriteCapability.localDisclosure` 明示不会跨端或改动 NAS 评分/队列。
- **共享层**：
  - [AudioStationClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift)：补齐 `AudioStationPlaylist` 的 `library` / `isReadOnly` / `isEditable(in:)` / `editablePlaylists(from:in:)`（过滤系统预设 `__SYNO_AUDIO_SHARED_SONGS__` / `__SYNO_AUDIO_PERSONAL_SONGS__`、智能歌单与只读歌单），新增 `addSong(_:to:in:)`（写入前先查重，只读返回 `.readOnlyPermission`，写后重新调用 `playlistSongs` 刷新列表），新增 `AudioStationPlaylistActionResult`、`AudioStationSongFavoriteCapability`、`AudioStationLocalFavoritesStore`（含隔离 `UserDefaults` 注入）与跨端 `AudioStationTrackActionBridge`。
- **iPhone / iPad**：
  - [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)：`AudioStationStore` 接入 `favoritesStore`、`favoriteSongIDs`、`cachedPlaylistSongs`、账号切换/注销清理与 `authorizationGeneration` 防呆；曲目行（主库列表、`AudioStationTrackCollectionView` 详情、`AudioStationCategoryBrowserView` 分类）统一接入尾部紧凑操作菜单与长按上下文菜单（`喜欢／取消喜欢（仅本机收藏）`、`加入歌单…`）及心形本地收藏标识，并共享 `AudioStationPlaylistPickerSheet`。
  - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift) 与 [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：正在播放页「更多」面板顶部新增「曲目操作」区块（含本机喜欢切换、能力说明与内嵌可编辑歌单选择器，覆盖只读账号提示与防重/失败回显）。
- **Apple TV**：
  - [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) 与 [TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)：`TVAudioTrackRequest` 附带授权绑定的 `trackActions`，`TVAudioPlayerView.playbackOptions` 在原有五项选项下方新增大屏焦点按钮「喜欢／取消喜欢（仅本机收藏）」与「加入歌单…」及全屏模态 `TVAudioTrackActionOverlay`（支持 Menu 返回焦点）；主库曲目行与专辑/艺人/歌单详情曲目行均同步接入 `.contextMenu` 与心形标识。

## 3. 分层验证结果（均在最终代码定稿后通过）

| 层级 / 平台 | 执行命令要点 | 结果明细 |
| --- | --- | --- |
| 离线 SwiftPM 单测（Mac） | `swift test --package-path ios/Nastart/Packages/NetworkMedia --filter "AudioStation\|Subsonic\|WebDAV"` | **56/56 通过，0 失败**（`AudioStationClientTests` **18/18**、Subsonic `7/7`、发现/其他 `9/9`、WebDAV HTTP `18/18` + Resource `4/4`） |
| iPadOS 27.0 模拟器（`3488A178-6D7D-41ED-9A65-04D473854CE0`） | `xcodebuild test -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart`（`AudioLyricsTests` + 9 条 AudioStation UI） | `NastartTests/AudioLyricsTests` **36/36 通过**；`NastartUITests/OfflineMediaUITests` 定向 **9/9 通过**（首页直达、发现横滑与短拖/快拨/反拨防误开、竖拖交回、大小字号、iPad 横屏转屏与侧栏开关、五分类返回、目录全量分页、404 播放回填重开、曲目行与播放器「更多」歌单写入/查重/只读/本机喜欢） |
| iPadOS 26.5 模拟器（`8FC6EDD7-D863-4111-8574-A3BE21617F83`） | 同上 AudioLyrics + AudioStation UI | `AudioLyricsTests` **36/36 通过**；UI 定向 **8/9 通过**（`testAudioStationTabletOrientationAndSidebar` 因 iOS 26.5 模拟器未响应 `XCUIDevice.shared.orientation = .landscapeLeft` 旋转窗口留在竖屏导致触发竖屏覆盖侧栏拦截滚动；同测试在 iOS 27.0 模拟器 `3488A178` 正常横屏通过 `30.496s`） |
| iPhone 13 iOS 26.5 模拟器（`FB419079-E9C7-40A0-97D9-7F884CED5777`） | `xcodebuild test ... -only-testing`（7 条 iPhone UI） | **7/7 通过，0 失败**（`228.912s`） |
| Apple TV tvOS 27.2 模拟器（`79C34677-305D-44BD-9D8F-61D404FA3C13`，`ONLY_ACTIVE_ARCH=YES ARCHS=arm64`） | `xcodebuild test -project tvos/NastartTV/NastartTV.xcodeproj -scheme NastartTV` | `NastartTVTests/TVAudioAndPictureAdaptationTests` **17/17 通过**；`NastartTVUITests/TVLaunchTests` **5/5 通过**（含 `Nocturne` 首/中/尾曲与《夜曲》同帧构图、双组居中焦点、`playbackOptions` 曲目操作与歌单写入查重） |
| 通用真机架构 Release 编译（无覆盖装机） | `generic/platform=iOS` & `generic/platform=tvOS`（`CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES ARCHS=arm64`） | 均 **BUILD SUCCEEDED**：iOS `Release-iphoneos/Nastart.app/Nastart` SHA-256 `404e933a2d0e46346ce07e43197afbe97167ddabe8fbeb1ab4a1b6bae393bb39`；tvOS `Release-appletvos/NastartTV.app/NastartTV` SHA-256 `f25f7adbf7d022878880ae3e65bc1b77832df79ef4e48e1257c275f1a9affea4` |

## 4. 隔离前后截屏证据路径（均存放在仓库外对话草稿目录）

- Apple TV 修改前后与《夜曲》首/中/尾对比：
  - 旧布局基线：`/Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/scratch/tvos-audio-before/`
  - 新布局含《以父之名》首曲 / 《夜曲》中曲 / 《七里香》尾曲及 4 档分辨率融合：`/Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/scratch/tvos-audio-final/`
  - Apple TV「播放选项 → 曲目操作」与「歌曲操作」模态页：`/Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/scratch/tvos-final-shots/F53CAEA5-F041-45C8-8A5E-D92B81F15B28.png` 与 `8B63C077-106A-4152-9E1E-96DF5EABF7B4.png`
- iPad 首页、直达全部专辑、曲目行与播放器「更多」：`/Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/scratch/ipad-final-shots/`
- iPhone 13 首页、直达全部专辑、曲目行与播放器「更多」：`/Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/scratch/iphone-final-shots/`

## 5. 待 Muse / 用户真机验收清单（本次未动真机）

1. **目录实机验收**（iPhone / iPad / Apple TV）：进入 Audio Station → 曲库 → 文件夹 → 连点两个真实 `"music"` 目录（`/music` 与 `/video/media/music`），核实不发生跳转错乱、双层同名死循环、白屏或错回到专辑标签页，返回上一级/根目录正常。
2. **iPhone / iPad 首页实机验收**：核实已去掉「我的专辑」2 卡网格，首屏「我的专辑 · 查看全部」直达完整专辑视图；「发现」标准触屏横滑时无高亮色边与强制居中吸附，快拨/反拨/短拖不误进详情、竖向拖动顺畅交回页面，并核对 VoiceOver 聚焦顺序、前后切换与激活；同时核对此前 `getcover` 传 `album_artist_name=` 修补在《十一月的肖邦》《阳明山》《七里香》及退出重开缓存的真机表现。
3. **Apple TV 播放页面与实体遥控验收**：实播《夜曲》及有高宽比差异曲目，核实方图外围延展融底 + 主体完整清晰 + 底部渐暗无暴力裁切 16:9；核对首曲/中曲/尾曲底部两组居中时播放键位置不晃动、进度条与 ±15 秒跳转保留播放/暂停意图、Menu 两级返回、降低动态效果以及真实 AudioSeek / 实际音频出声。
4. **跨端歌曲操作实机验收**（可用非主用测试歌单，注意保护用户真实歌单）：分别在 iPhone、iPad、Apple TV 的曲目行上下文/行菜单及正在播放「更多/播放选项」测试「喜欢／取消喜欢（仅本机收藏）」（确认明确标注本地作用域且不修改 NAS 评分或播放队列）与「加入歌单…」（核实可写/只读/共享歌单过滤、写入后刷新生效、重复拦截与切账号边界）。
