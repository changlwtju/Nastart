# 2026-12-03 网络媒体库（WebDAV/FTP/SMB/SFTP）Cinema Hero、海报/头像修复、tvOS 焦点/原盘 ISO 播放及四端真机部署

- **完成日期**：2026-12-03
- **基线提交**：`9f6f095ceeb536ad1a2071d2000c45e148f57093`（包含同日早先完成的 Part 1 主题/图标/致谢/WebDAV 扫库重构未提交修改）
- **部署职责**：因 Muse 本周额度已耗尽，本轮所有代码修正、编译测试、四端真机签名保数据部署与启动核验均已直接完成，不再转交 Muse。

---

## 1. Part 2 核心修改内容

1. **海报加载可靠性与 FTP 并发登录风暴修复**：
   - 将 [LocalArtwork.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LocalArtwork.swift) `LocalArtworkReference.maximumBytes` 从 `2 MiB` 提升至 `8 MiB`（同步更新 [JellyfinCreditsSourceTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/JellyfinCreditsSourceTests.swift) 与 [TransportIntegrationTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/TransportIntegrationTests.swift) 对大封面界限的断言，新增 [LocalArtworkTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/LocalArtworkTests.swift) 5 MB 封面用例）。
   - 在 [LibraryViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryViews.swift) `NetworkLibrariesModel` 增加按 `(library.id, address, root, connectionID)` 校验与自动失效的 `cachedSources` 缓存，在海报加载、背景图、详情 NFO 与扫描间复用同一个 `FTPLibrarySource`（`FTPSessionHolder`）/ `WebDAVClient` / `SFTPLibrarySource` / `SMBLibrarySource`，避免滚动海报墙时对 FTP 并发发起过多连接导致登录拒连；并在 [LibraryPosterWall.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift) `NetworkLocalPoster` 为非取消瞬态失败增加 1 次延时重试（`350ms`）。
2. **WebDAV/FTP/SMB/SFTP 演职人员头像与详情页 Cinema Hero 升级（iOS / iPadOS / tvOS）**：
   - 在 [TMDBMetadata.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TMDBMetadata.swift)、[LocalMetadata.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LocalMetadata.swift) 与 [JellyfinCreditsSource.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/JellyfinCreditsSource.swift) 解码 TMDB `cast`/`crew` 的 `profile_path`（新增 `ImageSize.profile = "w185"`、`TMDBMatch.directorProfiles`、`LocalMediaDetails.Person.profilePath` 与 `MediaCredit.tmdbProfilePath`），在 `TMDBMatch.filling` 中同时兼容已有 NFO 演职表与导演头像补全；更新匹配缓存键为 `"match2|"`，同步更新 [LibraryPosterWall.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift) `NetworkCreditPortrait`（优先 Jellyfin，缺图或无 Jellyfin 时自动取 TMDB 头像，新增 [TMDBMetadataTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/TMDBMetadataTests.swift) 验证）。
   - 重构 [LibraryPosterWall.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift) `NetworkLocalMediaDetail`（tvOS 去掉外层 70pt 紫底框改用与 `TVDetailView` 一致的边到边 `MediaCinemaDetailHero` + `MediaEditorialSpecStrip` + `MediaFrostedOverviewCard` + `MediaCinemaPrimaryButtonStyle` + `MediaCinemaCircleIconStyle` + `.ignoresSafeArea(.container, edges: [.top, .horizontal])`；iOS/iPadOS 参照 `JellyfinMediaDetailView` 优化 `NetworkDetailBackdrop` 在竖屏 iPhone 优先全出血竖海报并与 iPad/无本地图降级一并萃取 `MediaAmbientPalette`、补充扩展名与分级 Spec Pill、统一 `tagline` 字重与快速编辑圆钮）。
   - 重构 [SeriesViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SeriesViews.swift) `NetworkSeriesPage`，将原本表单式剧集页升级为与 Jellyfin 对齐的 `MediaCinemaDetailHero` + `MediaAmbientBackdropCanvas`/影院画布 + 演职人员头像架 + 磨砂分季入口。
3. **Apple TV 顶栏防遮挡、遥控上下跳转及 FTP/SMB 入口完善**：
   - 在 [MediaPosterCard.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaPosterCard.swift) 为 tvOS 顶栏新增 `MediaLibraryCapsuleStyle` 并放宽 `MediaLibraryToolbar` 间距至 `24pt`；在 [LibraryPosterWall.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift) 为 `搜索`/`清除搜索`/`更多` 统一应用该胶囊样式消除选中「更多」高亮放大遮挡相邻「搜索」的问题，为顶部栏、分类横条、海报网格、附加视频与来源管理区补齐 `.focusSection()` 规范遥控上下焦点跳转，并将 `$editingTMDB`/`$editingFolder`/`$editing` 在 tvOS 改用 `.fullScreenCover` + `.onExitCommand`。
   - 在 [LibraryViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryViews.swift) 修复 tvOS 上 `NetworkSourceAddView` / `NetworkExistingConnectionView` 弹层的 `networkAppearance` 透传与菜单键退出，并在 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 明确标注对 WebDAV / FTP / FTPS / SMB / SFTP 媒体库的支持。
4. **全端网络媒体库 `.iso` 原盘镜像直接播放支持**：
   - 在 [Package.swift](../../../../ios/Nastart/Packages/UDFRead/Package.swift) 增加 `.tvOS(.v16)` 平台支持；在 [ISOPlaybackAdapter.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/ISOPlaybackAdapter.swift) 对 `makePlaybackTracker` 与 `CertificatePinStore` 增加 `#if os(iOS)` 条件编译。
   - 在 [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift) `NetworkLibraryPlayerPresentation`、`tvos/NastartTV/Sources/TVUnifiedPlayback.swift` `TVPlaybackSourceAdapter.network` 及 [NastartTV.xcodeproj/project.pbxproj](../../../../tvos/NastartTV/NastartTV.xcodeproj/project.pbxproj)（链接并嵌入 `UDFRead` 与 `ISOPlaybackAdapter.swift`）接入 `ISOPlaybackAdapter.prepare` / `.discImage` / `ISOPlaybackAdapter.release` 生命周期管理；移除 [LibraryPosterWall.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift) `canPlay` 对 `.iso` 的拦截，使 WebDAV/FTP/SMB/SFTP 中的 `.iso` 电影在 iPhone、iPad 与 Apple TV 均可直接起播。

---

## 2. 离线与模拟器验证结果（最终代码编辑后实跑）

| 套组 / 目标 | 命令或范围 | 结果 |
|---|---|---|
| `NetworkMediaTests`（非 HTTP） | `swift test --package-path ios/Nastart/Packages/NetworkMedia --skip HTTP --skip Integration` | **351 执行 / 6 跳过 / 0 失败** |
| `NetworkMediaTests`（WebDAV HTTP） | `swift test --package-path ios/Nastart/Packages/NetworkMedia --filter WebDAVMediaHTTPTests` | **13 执行 / 0 失败** |
| `NetworkMediaTests`（传输集成） | `swift test --package-path ios/Nastart/Packages/NetworkMedia --filter TransportIntegrationTests` | **18 执行 / 0 失败** |
| `iPhone 17e` 模拟器 `NastartTests` | `-workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -skip-testing:NastartTests/PlaybackNextCoreTests` | **367 执行 / 1 既有跳过 / 0 失败** |
| `tvOS 27.2` 临时模拟器 `NastartTV` | `ARCHS=arm64 ONLY_ACTIVE_ARCH=YES` 定向运行 `NastartTVTests` + 3 项离线 `NastartTVUITests` 焦点回归 | **84/84（`NastartTVTests`）+ 3/3（`TVLaunchTests`）/ 0 失败** |

*(说明：早期曾并发运行全量 `NastartTVUITests` 截图探针并因宿主磁盘接近满载 `No space left on device` 中断；清理 `/tmp/nastart-tv-dd` 释放空间后已改为严格串行完成上述全部终版验证。)*

---

## 3. 四端签名构建与真机保留数据部署记录

- **iOS / iPadOS Debug 包**（`DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/Build/Products/Debug-iphoneos/Nastart.app`，Profile `a2e036c3-11a9-445b-b4a1-8cf8d2baddfe` 至 `2026-12-08`，`codesign --verify --deep --strict` 通过）：
  - 主二进制 `Nastart` SHA-256：`5cc974b3f69d70ea073f4e692372cace0c615e05237efa6eeba108e1921d8dda`
- **tvOS Debug 包**（`DerivedData/NastartTV-bwxeuboltzwurngdhttuhszukhdv/Build/Products/Debug-appletvos/NastartTV.app`，Profile `ff45eac4-b164-4f7d-b041-2989752d7354` 至 `2026-12-08`，`codesign --verify --deep --strict` 通过且嵌入 `UDFRead.framework`）：
  - 主二进制 `NastartTV` SHA-256：`389beea966ab69ac5ffca08a73c73aec0d4580d8ab971a3293c6c243a77df2c3`
  - `NastartTV.debug.dylib` SHA-256：`7eab0a90763aa7c0b2d32cd7c6f443771b247aed65a1dc88831f712c1c35ccc1`
  - `Frameworks/UDFRead.framework/UDFRead` SHA-256：`b4797712a4be2e4e7e1db9f47785d55cdb874c9eccc1cd6d285fa37ae4c1b2b9`

| 设备 | 连接方式 | 安装与偏好校验 | 启动与存活核验 |
|---|---|---|---|
| `常立文的iPad`（`iPad15,7` / iPadOS 26.6 / `00008120-000865400C920032`） | USB 有线（CoreDevice） | `devicectl` 保数据安装成功；非诊断偏好 `28 -> 28` 零差异 | 拉起运行中 **PID 8009** |
| `Appletv`（`AppleTV14,1` / tvOS 27.2 / `00008110-000235903E99801E`） | 局域网（CoreDevice） | `devicectl` 保数据安装成功；非诊断偏好 `19 -> 19` 零差异 | 拉起运行中 **PID 6918** |
| `iPhone 13`（`iPhone14,5` / iOS 16.3.1 / `00008110-001E543122E0401E`） | USB（usbmux / `ios-deploy`） | 预备份后 `--no-wifi --nostart` 保数据安装 `InstallComplete`；非诊断偏好 `37 -> 37` 零差异 | USB DVT 拉起运行中 **PID 31802** |
| `iPhone 18 Pro Max`（`iPhone19,7` / iOS 27.0 / `00008160-001468D401A0000A`） | 局域网（CoreDevice） | `devicectl` 保数据安装成功；非诊断偏好安装前后/启动后均 `38 -> 38` 一致；**`REMEMBERED_HOST_PRESERVED: True`**（HTTPS+域名+端口未变） | 拉起运行中 **PID 51507** |

---

## 4. 真机现场仍待目视与遥控操作确认项（需连接真实 NAS / FTP / WebDAV 后操作）

- 本批已完成四端签名装机并均已冷启动拉起（原数据与登录地址全部无损），待用户在电视与移动端实际浏览验证：
  1. Part 1：流光主题展开容器卡片背景、各设置/状态页图标左缘垂直对齐、第三方致谢摘要与段落重排、WebDAV 库重扫速度与二次增量提速。
  2. Part 2：Apple TV 端 WebDAV/FTP 媒体库顶栏「更多/搜索」胶囊焦点互不遮挡及方向键上下跳转；WebDAV/FTP 影片与剧集 Cinema Hero 详情页、TMDB/NFO 演职人员头像及新扫描 FTP 海报加载；WebDAV/FTP/SMB `.iso` 原盘影片实际起播画面与跳转表现。
