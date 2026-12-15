# Audio Station 三端首页重构与 Apple TV 正在播放舞台改版交接（2026-12-07）

## 1. 任务范围与隔离边界

- 保留 `/Users/lagransun/workspace/Nastart` 当前完整未提交工作树，拆分为两项逻辑独立改版交付：
  1. **Audio Station 首页对齐 Navidrome 基准（iPhone / iPad / tvOS）**；
  2. **Apple TV 正在播放舞台与 Siri Remote 遥控布局重构（`TVAudioPlayerStageView` / `bottomControlDock`）**。
- **严守边界（未改动，未降级）**：未改动播放器引擎、播放队列与续播/Seek/歌词同步语义、认证与证书固定（TLS pin）策略、真实 NAS 文件与歌单、用户保存端点/凭据；未自动部署或覆装任何真机。

## 2. 改版一：Audio Station 首页对齐 Navidrome（iPhone / iPad / tvOS）

### 2.1 共享组件与 iOS / iPadOS 改动
- **[AudioArtworkAppearance.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioArtworkAppearance.swift)**：
  - 收紧 `AudioStatTileCard` 垂直内边距并合并无障碍元素（`accessibilityElement(children: .combine)`）；为 `AudioVinylAlbumShelfCard` 新增 `fillWidth` 自适应宽屏填充参数。
  - 新增共享首页展示组件：`AudioHomeCategoryTileItem`、`AudioHomeCompactCategorySection`（iPhone 常驻 4 列主分类 + 下方紧凑「文件夹 · 按目录直读」横条；iPad 宽屏 `>= 680pt` 单行 5 列；`.accessibilitySize` 或 `< 340pt` 窄屏自动切换 2 列大卡片避免截断）、`AudioRealAlbumsShowcase`（首屏 `真实专辑` + 单一 `全部` 按钮，iPad 宽屏展示多列 `LazyVGrid`、iPhone 展示紧凑横向黑胶书架）与 `AudioHomePlaylistsShowcase`。
- **[AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)**：
  - 移除重复的「曲库」中转卡（`audiostation.home.collection`）与「我的专辑 · 查看全部」双入口，直接由 `AudioHomeSearchRow` → `AudioHomeCompactCategorySection`（含 `专辑` / `歌曲` / `歌手` / `歌单` + 独有 `文件夹`）→ `AudioRealAlbumsShowcase`（`surface: .home`，`audiostation.home.albums.all` 直达全部专辑列表）构成首屏；将「发现」（`AudioStationDiscoveryShelf`）与「我的歌单」（`AudioHomePlaylistsShowcase`，只读标记 `只读`）下移，服务器版本与刷新收纳进右上角菜单；移动端保留底部迷你播放器与标签栏。
- **[NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)**：
  - 复用 `AudioHomeCompactCategorySection`、`AudioRealAlbumsShowcase` 与 `AudioHomePlaylistsShowcase`，保持 `NavidromeStore` 后端与状态逻辑不变。
- **[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)**：
  - 同步新首页单入口结构：确认不再出现重复 `audiostation.home.collection` 入口、「发现」位于 `真实专辑` 之下、iPad 横屏首屏可见 `>= 3` 张 `audiostation.home.album.*` 真实专辑卡片、大字号用例校验 `audiostation.home.album.合成歌手|合成专辑 1|0`，并适配短视窗下先小幅滑动再对「发现」横滑/防遮挡采样。

### 2.2 tvOS 首页对齐
- **[TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)**：
  - 顶栏精简为「更多」（含服务端状态/版本/交付模式/「刷新媒体库」/「断开连接」）+「正在播放」；首屏按「搜索 → 紧凑单行五分类（专辑/歌曲/歌手/歌单/文件夹）→ 真实专辑多列网格（`albumsGrid`）」排布，将「发现」（`tvDiscoveryShelfSection`）与「我的歌单」（`tvPlaylistShelfSection`）下移至首屏下方。
  - 通过 `ScrollViewReader` + `focusedHomeID`/`rememberedHomeID` + `.defaultFocus(..., "tv.audiostation.stat.albums")` 在进入子页后按 `Menu` 返回时恢复原焦点与滚动位置。
- **[TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift)**：
  - 同步收紧分类横条（`tvNavidromeStatTilesSection`）、将刷新迁入「更多」弹窗、优化 `albumsContent` 多列密度并保留返回焦点与滚动位置。

## 3. 改版二：Apple TV 正在播放舞台与 Siri Remote 遥控（`TVAudioPlayerStageView` / `bottomControlDock`）

- **[TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)**：
  - **画幅与封面分型（`TVAudioArtworkLayout` + `TVAudioStageArtworkBackdropView`）**：
    - 移除明显圆角实体封面卡片与硬阴影；高清 16:9 横幅（`fillsCanvas`）直接影院级全屏铺底；
    - 方图/竖图完整保留构图主体（垂直占位约 `0.06...0.88`，不裁切人头或底部文字），利用边缘水平/垂直渐隐羽化融入同图低频氛围背景（`AudioNowPlayingBackdrop`）；
    - 低清缩略图（`isLowResolution = !fillsCanvas && min(pixels.width, pixels.height) < 600`）严禁放大（`scale <= 1.0`）以免模糊；无封面时呈现平静深色主题渐变背景（不伪造海报）。
    - 底部大范围暗化遮罩保障读字清晰。
  - **底部三区控制坞（`bottomControlDock`）与全屏歌词**：
    - 全宽可操作进度条横跨内容区（`scrubberBar`）；其下一行分为左、中、右三区：**左侧**展示曲名、艺人/专辑副标题与「更多」按钮（内置单曲/列表循环、随机、倍速、从头播放、睡眠定时、停止播放、音频输出及喜欢/加入歌单等曲目操作）；**中央**仅保留「上一曲」「播放/暂停」「下一曲」三键，首/尾曲隐藏不可用上一曲/下一曲时不偏移「播放/暂停」中心位置并配合焦点救援；**右侧**独立放置「歌词」与「队列」。全屏歌词沿用同一 `TVAudioPlaybackSession`，切入切出共享曲目与实时进度。
  - **Siri Remote 焦点导航与减弱动态**：
    - 初始焦点落在「播放/暂停」；上移进进度条、下移回「播放/暂停」；左右通过显式 `.onMoveCommand` 贯穿左/中/右三区并跳过首/尾曲缺失槽位不落空焦；从歌词/队列/更多按一次 `Menu` 返回对应入口按钮，二次退出舞台并保留后台播放；全面遵守 `accessibilityReduceMotion`。
  - 新增静态无动画 16:9 渲染入口 `TVAudioStageStaticPreview`（支持 `showParticles` / `particleTime`）供精确画幅与微粒同帧渲染核验。
  - 新增 `TVAudioStagePreferences`、`TVAudioAmbientParticlePolicy`、`TVAudioAmbientParticle` 与 `TVAudioAmbientParticlesView`，在两侧延展区提供可关闭、低亮度、不闪烁且不参与焦点的轻微漂浮粒子层；暂停、打开歌词/队列/更多、退后台或开启「减少动态效果」时立即停振保静；无封面场景固定使用静态平静主题（`isPlaying: false`）。
- **[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)**：
  - 在 `TVPlayerSettingsView` 的「音频播放」分组新增「背景微粒」（`tv.settings.audio_particles`）持久开关（与播控面板内的「背景微粒」共享 `TVAudioStagePreferences.particlesEnabledKey`）。
- **[TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)**：
  - 更新 `testTVAudioArtworkKeepsSquareAndPortraitEdgesAndDoesNotMagnifyThumbnailsAcrossTheStage`（断言低清图 `scale == 1.0` 且 `isLowResolution == true`）、新增 `testTVAudioAmbientParticlePolicyStopsWhenPausedOrHiddenAndStaysInWings`（验证两翼边界 `x <= 0.24W` / `x >= 0.76W` 与停振条件），并新增 `testRenderYequFourArtworkStatePreviews` 与 `testRenderYequStaticVsParticlesAndShortVideo` 导出《夜曲》四态 `1920x1080` 验证图、静态 vs 微粒同帧对比图及 `1280x720` 4s 短录像。
- **[TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift)**：
  - 同步覆盖新版精简顶栏/五分类焦点、全屏横幅判定、歌词与进度条/三区播控稳定性、首/中/尾曲播放键居中、背景微粒开关及选项面板曲目动作。

## 4. 可视化产出（已通过 `read_file` 实图核对）

- **改版前预设计稿**：
  - 首页对比线框图（1600×1020）：`home_before_after.png`（会话 Artifact 目录）
  - Apple TV 16:9 封面播放态低保真线框（1280×720）：`tv_player_lofi_cover.png`
  - Apple TV 16:9 歌词与三区控制坞低保真线框（1280×720）：`tv_player_lofi_lyrics.png`
- **改版后 SwiftUI 实渲染图（同尺寸 `1920x1080` 《夜曲》四态预览）**：
  - 高清方图完整融底：`yequ_square.png`
  - 16:9 高清横幅全屏铺底：`yequ_banner.png`
  - 低清缩略图禁放大居中融入：`yequ_lowres.png`
  - 无封面平静主题背景：`yequ_noart.png`
  - 《夜曲》静态版 vs 微粒版同帧对比：`yequ_tv_static.png` / `yequ_tv_particles.png`，及 24fps 4s 两翼微粒短录像 `yequ_tv_particles.mp4`
- **iPhone / iPad 全屏音频播放页布局补充（[AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)）**：
  - 不套用 Apple TV 布局：在紧凑模式（`!wide`，iPhone 与 iPad 竖屏）将 `compactStageSwitcher`（「封面｜歌词」）移至 `mediaStage` 上方居中（两种视图入口坐标一致且支持点选与 VoiceOver），保留封面点按与歌词点行，并通过 `AudioStageSwipePolicy`（`minimumDistance = 22`、`horizontalEdgeInset = 16`、`dominanceRatio = 1.65`）与 `suppressStageTapUntil` 在内容区内支持「封面左滑 → 歌词」与「歌词右滑 → 封面」，短拖回弹、拒绝屏幕边缘手势、纵/斜向滑词、进度条与队列手势，切换保持同曲、同进度与播放/暂停状态（不新增设置开关）；
  - 将 `quickAirPlayButton`（`audio.player.airplay_quick`）全端移至 `toolbar` 顶栏右侧靠近但不合并进「⋯」（打开系统输出列表）；
  - `compactBottomBar` 仅在底部右侧保留明确标注「播放队列」的独立胶囊按钮（`playback.queue.open`），与曲名右侧「加入歌单」（`audio.player.quick_playlist_button`）区分；取消底部混排，保持进度条、播放主控与封面尺寸不变（`.accessibility2` 大字号 390pt 下 `342x342` 未缩小、零重叠）；iPad 横屏沿用已通过的歌词/队列侧栏与旋转状态保持（顶栏标为「播放队列」）。
  - 《夜曲》对照截图（模拟器实截）：`iphone_yequ_cover.png`、`iphone_yequ_lyrics.png`、`iphone_yequ_queue.png`、`iphone_yequ_large_text.png`（`.accessibility2`），以及 `ipad_yequ_cover.png`、`ipad_yequ_lyrics.png`、`ipad_yequ_queue.png`。

## 5. 编译与模拟器测试结果

> 以下均在对应平台最终代码版本上实跑完成并确认通过；**未覆装真实设备，实体 Siri Remote、真实 NAS 环境及真机物理屏显继续由 Muse 验收**。

| 检查项 | 目标 / 条件 | 结果 | 覆盖与备注 |
| --- | --- | --- | --- |
| `NastartTests`（最终 iOS 改码后） | iPhone Simulator (`FB419079-E9C7-40A0-97D9-7F884CED5777`) | **102/102 通过，0 失败** | `AudioLyricsTests` 51/51（含 `testAudioStageSwipePolicyRequiresClearHorizontalDragInsideStage`）、`CertificatePinStoreTests` 3/3、`MediaPlaybackQueueTests` 21/21、`MiniPlayerTests` 16/16、`TaskNotificationTests` 11/11 |
| `NastartUITests/OfflineMediaUITests`（最终 iOS 改码后） | iPhone Simulator (`FB419079-E9C7-40A0-97D9-7F884CED5777`) | **13/13 音频与播放页用例通过，0 失败** | 含 `testAudioNowPlayingKeepsControlsAndQueuePosition`（封面左滑/歌词右滑/短拖回弹/纵滑与边缘拦截/播停保意）、`testAudioNowPlayingYequLayoutAndLargeTextSnapshots`（封面/歌词/队列/`390pt` `.accessibility2` 大字号零重叠）及全部音频/首页用例 |
| `NastartUITests/OfflineMediaUITests`（最终 iOS 改码后） | iPad Simulator (`E34E8DD8-0C53-4D24-BB2A-E896E7366544`) | **10/10 平板与播放页用例通过，0 失败** | 含 `testAudioNowPlayingKeepsControlsAndQueuePosition`、`testAudioNowPlayingYequLayoutAndLargeTextSnapshots`、旋转与侧栏、首页拖拽/短拖防误开/大字号/五分类往返/直达全专辑 |
| `Nastart` Generic iOS Release | `generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED** | 无签名通用 Release 编译通过 |
| `NastartTVTests`（最终 tvOS 改码后） | Apple TV Simulator (`79C34677-305D-44BD-9D8F-61D404FA3C13`), `ONLY_ACTIVE_ARCH=YES` | **115/115 通过，0 失败** | 含 `TVAudioAndPictureAdaptationTests`（24/24，含微粒停振/两翼边界）、`TVClientTests`（26/26，含静态/微粒对比与 4s 短录像导出）等 |
| `NastartTVUITests`（最终 tvOS 改码后） | Apple TV Simulator (`79C34677-305D-44BD-9D8F-61D404FA3C13`), `ONLY_ACTIVE_ARCH=YES` | **11/11 定向音频用例通过，0 失败** | `testOfflineAudioStation*` 5 项、`testOfflineAudioStage*` 3 项、`testOfflineAudioSongActionsInOptionsPanel`（含 `tv.audio.transport.particles`）、`testOfflineNavidromeAlbumGridKeepsQueueOrder`、`testOfflineMediaServicesRemoteReachesNavidromeAndSeparatesAuthorization` |
| `NastartTV` Generic tvOS Release | `generic/platform=tvOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED** | 无签名通用 Release 编译通过 |

## 6. 转交 Muse 真机签装与实体遥控验收清单

1. **前置核对与独立窗口**：
   - iPhone 13 / iPad（及已恢复连通的 **iPhone 18 Pro Max**）使用当前工作树保数据覆盖安装，核对新可执行文件 SHA-256、保留原保存端点（iPhone 18 保留原 DSM 域名与端口）与偏好键值一致，无调试环境变量普通启动；
   - **Apple TV 4K**：若 CoreDevice `4016` 尚未恢复，先保持阻塞记录（不计为产品失败）；恢复后独立保数据更新 `NastartTV` 再执行实体遥控验收。
2. **Audio Station 首页（iPhone / iPad / Apple TV）**：
   - 核对首屏顺序与 `Navidrome` 一致：搜索 → 紧凑分类（含 `文件夹`）→ `真实专辑`（无大统计卡、无重复「查看全部」、推荐与歌单下移）；
   - iPhone 窄屏、大字号及 VoiceOver 焦点顺序（底部迷你播放器与标签栏正常）；全屏音频播放页紧凑态顶部居中「封面｜歌词」、内容区「封面左滑→歌词 / 歌词右滑→封面」（短拖回弹且不与纵滑歌词/点按/进度条/边缘手势冲突，保持同曲同进度与播放/暂停）、顶栏右侧紧邻「⋯」的快捷 AirPlay、底部右侧明确标注「播放队列」（与曲名旁「加入歌单」区分）及封面/进度条/主控零重叠不缩小；iPad 横竖屏宽屏多列 `真实专辑` 与既有歌词/队列侧栏及旋转保持；Apple TV 进子页按 `Menu` 返回确认停留在原分类/专辑焦点与滚动位置。
3. **Apple TV 正在播放与实体 Siri Remote（DS One 风格与三区控制坞）**：
   - 对比《夜曲》方图/高清横图/低清图/无图实际呈现，及两翼微粒静态/开启动态切换：方图主体完整且羽化融底、无圆角白边卡片感、不裁人头与文字、低清图不强拉放大糊屏、无图固定静态、微粒仅在两侧微弱慢漂且暂停/切歌词/开队列/开「更多」或开启「减少动态效果」时立即停振；底部渐变区与字幕对比清晰、不掉帧；
   - 实体遥控核：初始焦点落「播放/暂停」；`Up` 进进度条、`Down` 回「播放/暂停」；`Left/Right` 流畅横跨左「更多」、中三键、右「歌词/队列」，首/尾曲缺失上一曲/下一曲时不丢焦不偏移中心键；打开歌词/队列/更多（含「背景微粒」开关）后一次 `Menu` 返回原入口、二次退出舞台保持后台播放；可并入先前待验的真实出声（有声录像/近距麦）一并取证。

## 7. 真机回执登记与辅助字号首页搜索行修补（2026-12-07 晚）

- **依据回执**：[MUSE-2026-12-07-AUDIO-HOME-AND-TV-STAGE-DEVICE-RECEIPT.md](MUSE-2026-12-07-AUDIO-HOME-AND-TV-STAGE-DEVICE-RECEIPT.md)
  - 4 台设备（iPhone 13、iPhone 18 Pro Max、iPad A16、Apple TV 4K）已完成该轮保数据覆装，偏好键值保持、iPhone 18 原 DSM 域名/端口未改。
  - **真机已确认项（不重写、不重复设计验证）**：两部 iPhone 首屏顺序与《夜曲》紧凑全屏布局（固定顶部「封面｜歌词」、顶栏快捷 AirPlay 开系统输出、右下「播放队列」区分「加入歌单」、18 pt 短拖不误切、封面左滑进歌词/歌词纵滑不误回/歌词右滑回封面、暂停保持 00:04/00:20 及队列/拖动后播停意图保持）；Apple TV 开发通道 4K 单帧 00:43 可见人物头部与底部字保留、两翼融底微粒、进度条与三组控件及「歌词」焦点（仅单帧）。
  - **发现并本轮单独修补的真机排版问题**：iPhone 18 系统字号设为 Accessibility Large 时，`AudioHomeSearchRow` 中「专辑漫游」与搜索并排，导致搜索提示被挤成「搜索歌…」（窄屏甚至缩为「搜索...」+「专辑...」），且文件夹行「按目录直读」与横架长专辑名单行易挤换行。
  - **仍留待 Muse 补验项（未标通过）**：两部 iPhone VoiceOver 实际读屏顺序/连续拨动/激活；iPad 新版触控、横屏歌词/队列与旋转；Apple TV 实体 Siri Remote 上下/跨三组/首尾边界/两级 Menu 返回、低清与无图、微粒在各状态停振与「更多/设置」同步、减少动态效果、近距离物理扬声器实声；自然私网→4G、Navidrome 原生写入边界与真实冷门/长无损。
- **本轮精确代码改动**：
  - **[AudioArtworkAppearance.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioArtworkAppearance.swift)**：为 `AudioHomeSearchRow` 增加 `showsInlineRoam(hasRoamAction:containerWidth:dynamicTypeSize:)`（仅非辅助字号且 `containerWidth >= 340` 时并排显示「专辑漫游」；辅助字号或 `< 340pt` 窄屏下搜索独占整行、取消固定高度 `44` 改用 `minHeight: 44` 与两行折行容量并配齐 `accessibilityLabel`）；新增 `AudioHomeRoamButton`；`AudioHomeCompactCategorySection` 文件夹行在辅助字号/窄屏下将「按目录直读」垂直收纳至「文件夹」下方；`AudioShelfHeader` 辅助字号支持 `ViewThatFits` 防止标题与尾部按钮挤压截断；`AudioVinylAlbumShelfCard` / `AudioPlaylistShelfCard` 辅助字号放宽两行标题；
  - **[AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)** 与 **[NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)**：传入 `containerWidth`、`searchAccessibilityID`/`roamAccessibilityID`；搜索行隐藏「专辑漫游」时将其移入「发现」区块头部（`AudioHomeRoamButton`）与顶栏「⋯」菜单（`audiostation.menu.roam` / `navidrome.menu.roam`），并将 Audio Station 展开后内联搜索框同样改为弹性 `minHeight: 44`；
  - **[AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift)** 与 **[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)**：新增 `testAudioHomeSearchRowAdaptiveLayoutPolicy`，扩展 `testAudioStationLargeTypeKeepsLibraryOrderAndClearEntry` 断言搜索独占整行/完整标签、阅读顺序（搜索 → 分类 → 文件夹 → 真实专辑 → 发现「专辑漫游」）、底栏 TabBar 不受挤压，并新增 `testAudioStationStandardTextKeepsCompactInlineSearchAndRoam` 守护普通字号紧凑布局。
- **本轮验证结果（全部在最终编辑后实跑）**：
  - `NastartTests`（iPhone 13 模拟器 `FB419079-E9C7-40A0-97D9-7F884CED5777`）：**103/103 通过，0 失败**（`AudioLyricsTests` 52/52、`CertificatePinStoreTests` 3/3、`MediaPlaybackQueueTests` 21/21、`MiniPlayerTests` 16/16、`TaskNotificationTests` 11/11）；
  - `NastartUITests/OfflineMediaUITests`（iPhone 13 模拟器）：**14/14 音频主页与播放页用例通过，0 失败**；
  - `NastartUITests/OfflineMediaUITests`（iPhone 18 Pro Max 模拟器 `F4428824-7995-4681-AC94-7728A99C65AA`）：**2/2 辅助大字号与标准字号对照用例通过，0 失败**；
  - 前后对照图（Artifact 目录）：修前 `audiostation_large_before.png`；修后 `audiostation_large_after.png`、`audiostation_large_after_discovery_roam.png`、`audiostation_standard_after.png`、`iphone18_large_after.png`、`iphone18_large_after_discovery_roam.png`、`iphone18_standard_after.png`。
