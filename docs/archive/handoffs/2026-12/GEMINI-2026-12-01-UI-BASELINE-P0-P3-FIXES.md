# 2026-12-01 UI 基线 P0–P3 优化批交接

- **执行方**：Gemini
- **输入基线**：[2026-12-01 竞品对标与 UI 基线](MUSE-2026-12-01-COMPETITOR-AND-UI-BASELINE.md)（基线单二进制包 `528e4eef`）

## 一、P0–P3 根因与代码改动

1. **P0 #1 — Audio Station 播放闪退与迷你条（iPhone 13 崩溃日志取证）**：
   - 从 iPhone 13 读取本轮复现崩溃日志 `Nastart-2026-12-01-201648.ips`（仅只读导出）：`AudioStationLibraryView.launchPlayback(song:in:fromBeginning:)` 触发 `SwiftUI` `_assertionFailure`（`EXC_BREAKPOINT / SIGTRAP`）。
   - 根因：[AppTabRootView.swift](../../../../ios/Nastart/Nastart/App/AppTabRootView.swift) 仅注入了 `.environment(\.appPlaybackHost, playbackHost)` 而未注入 `.environmentObject(playbackHost)`，而 [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)（以及同模式的 [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)）声明 `@EnvironmentObject private var playbackHost: AppPlaybackHost`，致点击曲目或「播放全部」访问 `playbackHost` 时进程立即崩溃。
   - 修复：将 `AudioStationLibraryView` 与 `NavidromeLibraryView` 统一改为 `@Environment(\.appPlaybackHost)` 并安全解包（缺失时记录诊断日志、不再强断言崩溃），同时在 `AppTabRootView` 根视图与媒体库 `.fullScreenCover` 同步补注 `.environmentObject(playbackHost)`，恢复播放启动及最小化后底栏 `MiniPlayerBar` 呈现。
2. **P1 #2 — 「我的」第 7 行「第三方许可与致谢」图标错位**：
   - 根因：[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) 第 1–6 行使用 `NastartSettingsItemLabel`（16pt 中等字重 + 28×28 浅橙圆角底板），第 7 行直接使用裸 `Label("mine.licenses.title", systemImage: "doc.text")`。
   - 修复：扩展 [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) 的 `NastartSettingsItemLabel` 支持 `(titleKey:fallback:symbol:)`，第 7 行直接复用统一圆角底板与居中排版（适配深浅色及 iPhone/iPad/tvOS）。
3. **P1 #3 — 事项「监测项」两行同名「服务」与截断**：
   - 修复：在 [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift) 为 `ReminderWatchRow` 增加 `titleKey` / `symbolName` 参数及 2 行自适应详情文本，在 `zh-Hans`/`en` `Localizable.strings` 补齐 `tasks.watch.title.agent`（「Agent 配对」）与 `tasks.watch.title.storage`（「存储空间」），配对行与存储行标题、图标明确区分且副标题不截断。
4. **P1 #4 — 电影详情标题优先展示干净片名**：
   - 修复：在 [LocalMetadata.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LocalMetadata.swift) 新增 `MediaFilenameParser.resolveDisplayTitles(rawTitle:originalTitle:)`，当媒体库条目名呈原始发布文件名格式（含分辨率/编码/来源标签与分隔符）时，优先提取 `originalTitle` 或清洗中文前导片名作主标题，将原始文件名退至次级元信息并在 [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) `JellyfinLibraryStore.mapItem` 接入。
5. **P2 #5 — iPad 表单/列表页可读列宽自适应**：
   - 修复：[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) `NastartReadableWidth` 不再固定 `maxWidth = 720`，改为 `readableWidth(for:)` 按容器宽度自适应（`<= 820` 时 `containerWidth - 32`，宽屏下按 `0.88` 比例延展并上限 `1080`），改善 Devices / Tasks / Mine / 外观 / 服务详情 / 添加 NAS 等页面的横向留白比例。
6. **P2 #6 — Launchpad「媒体」在域登录下对齐显示 Jellyfin**：
   - 根因：[DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift) `unverifiedFallbackEndpoint` 原排除了 `jellyfin` 与 `emby` 容器，导致 13 等外网/域名会话在局域网直探不可达且无匹配反代规则时 `endpoint == nil`、`isLaunchpadVisible == false` 从 Launchpad「媒体」消失（仅保留在「存储与媒体」）。
   - 修复：移除该特判排除，使 `jellyfin`/`emby` 与 `radarr`/`sonarr` 统一保留私网 LAN 兜底地址。
7. **P2 #7 — 「添加 NAS」表单重组**：
   - 修复：保持既有 DSM 与 Agent 认证模型不变，在 [LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift) 重组 `DSMConnectionFlowView`：顶部置「快速导入」（局域网发现 + Agent 扫码/配对码入口）；中段聚焦连接信息（内/外网、HTTP/HTTPS 分段、主机、默认端口与「访问地址」实时预览）及账号密码；路径、2FA、仅使用指定地址、证书信任及记忆开关默认收入底部「高级选项」折叠区（非空路径或固定地址时自动展开）。
8. **P3 #8 / #9 / #10**：
   - **#8**：[TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift) 将 Debug 通知按钮拆为「Debug · 测试本地通知」与副行「15 秒后送达」，避免括号内断行。
   - **#9**：[AudioStationClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift) 与 [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift) 过滤 `year <= 0`（消除 `"0"` 副标题），补齐 `song_count` 读取，无副标题数据时隐藏副行。
   - **#10**：[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) `JellyfinResultGrid` 新增 `SearchKeyboardObserver` 动态底部避让及 `.scrollDismissesKeyboard(.interactively)`，防止键盘遮挡搜索结果标题。

## 二、离线与模拟器验证结果

1. `cd ios/Nastart/Packages/NetworkMedia && swift test`
   - **402 项执行，6 项既跳过，0 失败**（含 `AudioStationClientTests` 3/3 与 `LocalMetadataTests` 含 `testResolveDisplayTitlesPromotesCleanNameOverReleaseFilename`）。
2. `xcodebuild test -workspace Nastart.xcworkspace -scheme Nastart -destination "platform=iOS Simulator,id=AA9731E7-B98F-4721-914C-7BFD0337FD33" ENABLE_DEBUG_DYLIB=NO`（`iPhone 17e` 模拟器）
   - **16 项执行，0 失败**：`MiniPlayerTests` 11/11（含 `testAudioStationViewWorksWithEnvironmentPlaybackHostWithoutEnvironmentObjectCrash`）、`CertificatePinStoreTests` 3/3、`NonPlaybackPolicyTests` 2/2（`testDockerServiceDiscoveryKeepsLANAddressWhenDSMLoginUsesADomain`、`testReadableWidthAdaptsToWidePadViewports`）。
3. `xcodebuild test -workspace Nastart.xcworkspace -scheme Nastart -destination "platform=iOS Simulator,id=0956FBC7-5407-4FF5-B6F7-9F92D3EB8454" ENABLE_DEBUG_DYLIB=NO`（`iPad (A16)` 模拟器）
   - **32 项执行，0 失败**：`MiniPlayerTests` 11/11、`TaskNotificationTests` 11/11、`LaunchpadAgentHealthTests` 8/8、`NonPlaybackPolicyTests` 2/2。

## 三、待 Muse 真机签名重编与验收范围

- **iPhone 13（iOS 16.3.1）**：覆盖安装新签名单二进制 Debug 包后验证：
  1. Audio Station 专辑曲目行点击与「播放全部」正常播放不闪退，最小化出现 `MiniPlayerBar`（视频退出维持无迷你条不变）；
  2. 「我的」第 7 行浅橙圆角底板在深浅色模式对齐第 1–6 行；
  3. 「事项」监测项显示「Agent 配对」/「存储空间」无截断，Debug 15 秒通知无括号断句；
  4. Launchpad「媒体」包含 Jellyfin（与 Radarr/Sonarr 同组）；
  5. 《功夫》等电影详情主标题显示干净片名、原始文件名退至次级；
  6. Audio Station 专辑列表不出现 `"0"` 副标题；「添加 NAS」三段布局与地址预览正常；Jellyfin 搜索无键盘遮挡。
- **iPad（A16，iPadOS 26.6）**：横/竖屏下验证 Devices/Tasks/Mine/服务详情/外观/添加 NAS 宽度延展正常（不再缩成约 550pt 窄条）、第 7 行浅橙底板深浅色对齐、Jellyfin 搜索键盘避让及上述共有项。

## 四、2026-12-02 P2 #6 返工根因与修复补录（`caa3a787` 实机排查）

- **证据对照**：对比同包 `caa3a787` 在双机的实测产物，iPad 为「10 项可见（媒体 3：Jellyfin、Radarr、Sonarr）+ 33 项其他 = 43」，iPhone 13 为「9 项可见（媒体 2：Radarr、Sonarr）+ 34 项其他 = 43」。`shot13_p0p3_24_jellyfin_in_other.png` 中 `Jellyfin` 状态为 `在线`（绿点）、`Docker 端口直连 · 已识别 Web UI`。
- **根因定位**：`Jellyfin` 默认属性已为 `.media` + `isLaunchpadVisible == true` + `.recognizedWebUI`；13 独有进入「其他已发现服务与容器」唯一路径是本地 `UserDefaults`（`nastart.launchpadServiceVisibility.v1`）历史保留了 `serviceVisibilityOverrides["container|jellyfin|..."] == false`。同时由于「管理启动页服务」与「其他已发现服务与容器」按纯字母排序将 `Jellyfin` 埋在 34 项中的第 13 行以后（首屏 AX 未渲染、`shot13_p0p3_21_manage_services.png` 仅露第 1 行「存储管理器」），且抽屉副标题统一写为「未识别网页、后端组件或已停止项目」，造成「归组错位且管理页查无此项」的假象。
- **代码修复**（保留用户显式隐藏与 iCloud 同步契约，不破坏 `ServiceVisibilityIdentityTests`）：
  1. [NASModels.swift](../../../../ios/Nastart/Nastart/Core/Models/NASModels.swift)：在 `LaunchpadDefaultVisibilityPolicy` 新增 `isManuallyHidden(_:overrides:)`、`hiddenSortRank(for:isManuallyHidden:)` 与 `sortedHiddenServices(_:overrides:)`，将手动隐藏与已识别 Web UI 排在隐藏区最前（Tier 0 > 有端点未知服务 > 无可访问入口）。
  2. [LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)：`LaunchpadServiceManagementView` 在「启动页显示」上方单独置顶「已手动隐藏」分区（首屏可见并标注 `已手动隐藏` 徽章），「已隐藏服务」区不再被无端点 API 项淹没。
  3. [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)：`OtherDiscoveredServicesDrawer` 复用 `sortedHiddenServices`，并在存在手动隐藏项时切换为「含 N 项已手动隐藏及 M 项未识别/后端/已停止项目」及行内「已手动隐藏」标注。
- **补录验证**：`xcodebuild test -workspace Nastart.xcworkspace -scheme Nastart -destination "platform=iOS Simulator,id=AA9731E7-B98F-4721-914C-7BFD0337FD33" ENABLE_DEBUG_DYLIB=NO` 执行 **22 项（0 失败）**：`CloudSyncRecordSplitTests` 7/7、`MiniPlayerTests` 11/11、`ServiceVisibilityIdentityTests` 2/2、`NonPlaybackPolicyTests` 2/2（含新增 `testJellyfinContainerDefaultsToMediaGroupAndHiddenSortSurfacesManuallyHiddenFirst`）。

## 五、2026-12-02 音频复播缺陷返工（iPhone 18 `5f5b679a` 会话释放后点曲目/播放全部无响应）

- **根因定位**（对照 `2026-12-01-iphone18` 实机现场 `shot18_29_album_detail.png` / `shot18_88_album_detail2.png`）：
  1. `23:36` 首播曲目《00 周杰伦-Fantasy.Plus》时本地尚无断点（`savedResumeSeconds == nil`），`handleSongTap` 跳过确认框直接起播并在约 `5s` 写入断点；随后 `23:47` 播放 Jellyfin 视频触发 `playbackHost?.stopAudio()` 释放音频会话。
  2. `00:24` 再次推入子页面 [AudioStationTrackCollectionView](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift) 时，「播放全部」按钮与曲目行均错误走回父视图 `AudioStationLibraryView.handleSongTap`，在有断点后仅改变**已被 `NavigationStack` 遮挡的父视图**上的 `@State pendingPlayContext`，导致子页面顶层 `.confirmationDialog` 静默不弹出、既无播放器启动也无报错；同模式的 [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)（专辑/歌单详情子视图）亦存在相同隐患。
  3. 此外，[GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) `GreenfieldPlaybackPresenter.Coordinator` 中：`close()` 在 `isChangingAudioPresentation == true` 时直接早退并丢失 `afterClose`；`visiblePresenter()` 若遇正在退出动画的弹窗/确认框（如刚点选「继续播放 / 从头播放」正收起的 `.confirmationDialog`）立即 `present(...)` 会被 UIKit 丢弃并使 `currentID` 长期卡死无响应。
- **代码修复**：
  1. [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)：抽出共享 `.audioStationResumeConfirmation`（确认或取消后显式清空绑定并在 `onDisappear` 复位）；`AudioStationTrackCollectionView` 改接 `onLaunchPlayback`，其中「播放全部」与根列表一致直接传 `fromBeginning: true` 起播，点单曲若命中本地断点则由当前可见的 `AudioStationTrackCollectionView` 自身弹出 `.confirmationDialog`。
  2. [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)：同步抽出 `.navidromeResumeConfirmation`，为 `NavidromeAlbumDetailView` / `NavidromeArtistDetailView` / `NavidromePlaylistDetailView` 的「播放全部」直连 `playFromBeginning: true`，单曲断点确认由当前子页面自行呈现。
  3. [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)：`GreenfieldPlaybackPresenter.Coordinator` 新增 `closePending` 与 `retryWorkItem`——过渡期间收到 `close()` 会在 `present`/`dismiss` 回调完成后立刻接续 `close()` 并执行 `afterClose`；`visiblePresenter()` 在顶层控制器处于 `isBeingDismissed` / `isBeingPresented` 时沿 `transitionCoordinator` 或短暂重试等待后再展示；若 UIKit 静默丢弃 `present` 则自动清理失配 `currentID` 重试。
- **模拟器回归**：
  - [MiniPlayerTests.swift](../../../../ios/Nastart/NastartTests/MiniPlayerTests.swift) 新增 `testReplayAudioAfterMinimizedStopAndDismissingDialogPresentsNewPlayer`（复现起播→最小化→`stopAudio()`→`UIAlertController` 收起过渡中复播新曲）与 `testCloseDuringActiveAudioTransitionInvokesAfterCloseForNewPlayer`。
  - `iPhone 17e`（`AA9731E7-B98F-4721-914C-7BFD0337FD33`）：执行 **24 项，0 失败**（`MiniPlayerTests` 13/13、`CloudSyncRecordSplitTests` 7/7、`NonPlaybackPolicyTests` 2/2、`ServiceVisibilityIdentityTests` 2/2）。
  - `iPad (A16)`（`0956FBC7-5407-4FF5-B6F7-9F92D3EB8454`）：执行 **19 项，0 失败**（`MiniPlayerTests` 13/13、`VideoPlayerGestureAndPictureTests` 6/6）。
