# 2026-12-03 DS One P1 音频主界面重构与 P2 相册/文件缩略图网格升级交接

- **完成日期**：2026-12-03
- **基线提交**：`9f6f095ceeb536ad1a2071d2000c45e148f57093`（基于此前同工作区 Part 1 + Part 2 修改叠加）
- **开发与发布职责**：因 Muse 本周额度耗尽，本轮设计落地、单元测试、双端模拟器验证与真机签名部署均直接完成，无转交。

---

## 1. 核心代码修改

1. **P1 音频主界面重构（iOS / iPadOS / tvOS）**：
   - 在 [AudioArtworkAppearance.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioArtworkAppearance.swift) 新增共享组件：`AudioShelfHeader`（iOS + tvOS 可用）及 `AudioHomeSearchRow`、`AudioFeaturedAlbumCarousel`、`AudioStatTileCard`、`AudioVinylAlbumShelfCard`、`AudioPlaylistShelfCard`。
   - 重构 [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)：将 `AudioStationDeliveryMode` 与蜂窝 MP3 开关收入顶栏 `···` 菜单；为 `AudioStationStore` 增加分 Tab `hasMore` 追踪与并发 `loadOverview(dsmSession:)`；将主屏重排为「搜索行 / 专辑漫游 + 精选专辑焦点轮播 + 4 格统计入口卡（歌曲/歌手/专辑/歌单）+ 我的歌单横向货架 + 我的专辑黑胶封套货架」，并抽取 `AudioStationCategoryBrowserView` 承接完整分类列表与文件夹层级浏览。
   - 重构 [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)：首屏同步升级为「内联搜索 / 专辑漫游 + 断点恢复队列条 + 精选专辑焦点轮播 + 4 格统计入口卡（曲目/歌手/专辑/歌单）+ 我的歌单横向货架 + 我的专辑排序筛选与黑胶封套货架」，抽出 `NavidromeCategoryBrowserView` 并参数化 `SubsonicArtworkThumb`；补充 `NavidromeLibraryView.estimatedHomeSongCountText(albums:hasMoreAlbums:)`。
   - 对齐 tvOS [TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift) 与 [TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift)：将顶栏直通/转码设置按钮收敛至「更多」`confirmationDialog`（与「刷新」胶囊并列），新增 4 格可聚焦统计入口卡（`.focusSection()`），并在 `TVAudioStationView` 首屏补充并发 `loadOverview()` 与横向「我的歌单」货架。

2. **P2 相册 / 文件目录主界面升级（iOS / iPadOS）**：
   - 在 [NASModels.swift](../../../../ios/Nastart/Nastart/Core/Models/NASModels.swift) 新增 `FileBrowserViewMode`（`.list` / `.grid` 切换）与 `FileBrowserMediaFilter`（`.all` / `.media` / `.images` / `.videos`）。
   - 在 [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 抽取共享缩略图加载视图 `FileMediaThumbnailView`（复用只读 `AppDataStore.loadFileThumbnail(_:sourceID:)`），为 `FileBrowserView` 顶栏添加快捷布局切换钮与菜单「视图模式」选择器；在缩略图网格模式下展示多媒体筛选条（全部 / 图片与视频 / 仅图片 / 仅视频）+ 照片/视频数量统计、可折叠目录卡（紧凑 2 列 / 宽屏 3 列）及 1:1 方形 4 列 / 6 列多媒体缩略图网格 `FileGridThumbnailCell`（视频带右下角角标）。

3. **回归单测补充**：
   - 在 [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift) 新增 `DSONEAudioAndPhotoTests`（覆盖 `testNavidromeEstimatedHomeSongCountText`、`testAudioStationStoreHasMoreDefaultsAndDisconnectReset`、`testFileBrowserViewModeToggleAndMediaFilter`）。

---

## 2. 离线与模拟器验证结果（最终代码修改后实跑）

| 套组 / 目标 | 命令或范围 | 结果 |
|---|---|---|
| iOS 模拟器 `NastartTests` | `-workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -destination id=AA9731E7-B98F-4721-914C-7BFD0337FD33 -skip-testing:NastartTests/PlaybackNextCoreTests` | **370 执行 / 1 既有跳过 / 0 失败** |
| iOS 定向 `DSONEAudioAndPhotoTests` | `-only-testing:NastartTests/DSONEAudioAndPhotoTests` | **3 / 3 通过 / 0 失败** |
| tvOS 27.2 临时模拟器 `NastartTVTests` | `xcodebuild test -project tvos/NastartTV/NastartTV.xcodeproj -scheme NastartTV -only-testing:NastartTVTests ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`（测后自动删除临时模拟器） | **84 / 84 通过 / 0 失败** |

---

## 3. 真机签名编译与保留数据部署核对（2026-12-03 07:37–07:40）

- **iOS / iPadOS Debug 包**（`DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/Build/Products/Debug-iphoneos/Nastart.app`，Profile `a2e036c3-11a9-445b-b4a1-8cf8d2baddfe` 至 `2026-12-08`，`codesign --verify --deep --strict` 通过，构建时间 `2026-12-03 07:37:16`）：
  - 主二进制 `Nastart` SHA-256：`5b351a7ebfd4aabaff57013570185f86133f5fb86911bd756b592ba2aad208f5`
- **tvOS Debug 包**（`DerivedData/NastartTV-bwxeuboltzwurngdhttuhszukhdv/Build/Products/Debug-appletvos/NastartTV.app`，Profile `ff45eac4-b164-4f7d-b041-2989752d7354` 至 `2026-12-08`，`codesign --verify --deep --strict` 通过，构建时间 `2026-12-03 07:38:02`）：
  - 主二进制 `NastartTV` SHA-256：`7507dd36a6027640df7b2d7c9f0327f7fd865d98a2e3a41672675ce1decaef32`
  - `NastartTV.debug.dylib` SHA-256：`2c53400b083d249d795a3f30b7a29052adceabd329822f2d6cab86fbf0ead6de`
  - `Frameworks/UDFRead.framework/UDFRead` SHA-256：`2cd4dc67dbac08fff394c4a7f6309ea4dd4b1993808cf7916e1683e98611ba17`

| 设备 | 连接方式 | 安装与偏好校验 | 启动与存活状态 |
|---|---|---|---|
| `常立文的iPad`（`iPad15,7` / iPadOS 26.6 / `00008120-000865400C920032`） | USB 有线（CoreDevice） | `devicectl` 保数据覆装成功；非诊断偏好 `28 -> 28`（`diff=[]`） | 冷启动运行中 **PID 8022** |
| `Appletv`（`AppleTV14,1` / tvOS 27.2 / `00008110-000235903E99801E`） | 局域网（CoreDevice） | `devicectl` 保数据覆装成功；非诊断偏好 `19 -> 19`（`diff=[]`） | 冷启动运行中 **PID 6924** |
| `iPhone 13`（`iPhone14,5` / iOS 16.3.1 / `00008110-001E543122E0401E`） | USB（usbmux / `ios-deploy` + `pymobiledevice3`） | 预备份后 `--no-wifi --nostart` 覆装 `[100%] InstallComplete`；非诊断偏好 `37 -> 37`（`diff=[]`） | DVT 拉起运行中 **PID 31831** |
| `iPhone 18 Pro Max`（`iPhone19,7` / iOS 27.0 / `00008160-001468D401A0000A`） | 局域网（`available (paired)`） | **本轮受阻未安装**：两次尝试均因设备锁定/休眠返回 `CoreDeviceError 4016 (0xFB0)`（`CurrentlyAssertableStates = ()`），未改动设备原装与偏好 | **未更新**（维持前版，待唤醒或连接线缆后补装并复核 `connect.remembered.host`） |

---

## 4. 后续待办

1. **解锁/接入 `iPhone 18 Pro Max` 后补装最新包（`5b351a7e…`）**，并在安装前后及冷启动后核对 `connect.remembered.host` 保持原域名+端口不变。
2. **真机目视验收与详情页微调**：请在 `iPad` / `iPhone 13` / `Apple TV`（及补装后的 `iPhone 18 Pro Max`）实测 P1 Audio Station / Navidrome 首屏与分类跳转、P2 设备文件浏览器的「缩略图网格 / 列表」切换及多媒体筛选，并将真机目视后的详情页微调点（如 ClearLogo 尺寸位置、主副按钮、亮图遮罩对比度、剧集选集工具条或底栏媒体信息卡片，以及对应端）反馈给我继续精准打磨。
