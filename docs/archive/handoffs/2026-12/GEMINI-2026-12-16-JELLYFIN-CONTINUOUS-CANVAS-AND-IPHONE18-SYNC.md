# Jellyfin 媒体库与剩余辅助页连续画布／AA 对比度收口及 `iPhone 18` 补验同步（2026-12-16）

- 日期：2026-12-16
- 工作区：`/Users/lagransun/workspace/Nastart`（保留全部未提交改动，未执行 `git reset` / `clean` / `revert`，未覆装真机，未修改 NAS、账号、凭据、DSM 域名＋端口、证书策略、Agent 配对、Plus 门控/商品、CarPlay 或播放状态机）
- 关联文档：
  - [MUSE-2026-12-16-TOP-SPACING-RECHECK-3.md](MUSE-2026-12-16-TOP-SPACING-RECHECK-3.md)（含 19:03–19:20 `iPhone 18 Pro Max` 补装与全项抽验）
  - [GEMINI-2026-12-16-CONTINUOUS-CANVAS-AND-IPAD-CONNECT-CLOSEOUT.md](GEMINI-2026-12-16-CONTINUOUS-CANVAS-AND-IPAD-CONNECT-CLOSEOUT.md)

## 一、同步 `iPhone 18 Pro Max` 真机补装与补采（Muse 19:03–19:20）

- 依据 [MUSE-2026-12-16-TOP-SPACING-RECHECK-3.md](MUSE-2026-12-16-TOP-SPACING-RECHECK-3.md) `## iPhone 18 补装与补采`：
  - `iPhone 18 Pro Max`（`00008160-001468D401A0000A`，iOS 27.3 / `24C69`）已 USB 保数据覆装至签名 Debug `30498f7b…`，安装与恢复终态后 `42` 键偏好非运行时键 `0` 改动，原 `https://lagransun.cn:5001`、固定地址、证书策略、未配对 Agent 与终态流光（`glassDeck`）+ 跟随系统全部保持。
  - **三主题启动台对照（栈列/清流/流光）逐帧一致**：`launchpad.nas.summary`（`16/132/408/60`）、`DS918+` 常规字重、`launchpad.open.networkLibrary`（`60` 高）、`需关注 5 项`（`380/288/44/40`）、服务行（`60/61`）与右对齐状态、`TabBar` 四入口全部一致，流光预览无假媒体行。
  - **我的页顶栏（流光浅/暗）**：像素采样连续渐变，无 `#FFFFFF` 纯白断层。
  - **`(e)` 顶距抽检**：`外观与主题` 与 `DSM 服务详情` 首卡顶距均为 **`16.0 pt`**；`设备`/`我的`/`播放器设置` Section 0 帧高 **`28 pt`**（`26–34 pt` 带内）、`frame gap 16.0 pt`。仅因 iOS 27.3 系统字体行盒顶偏 `2.33–2.67 pt`，使三页 `@3x` 字形净空落在 **`18.33 / 18.67 pt`**（较 `≤ 18 pt` 仅高 `1–2 px`）。为避免冒然加大 `-2.5 pt` 负偏在 iOS 16 `iPhone 13`（当前字形顶距帧顶 `0.33–0.67 pt`）造成上缘 `1 px` 裁切，代码侧暂保持 `AppTheme.firstSectionHeaderGlyphTrim = 2.5`，按帧级全项收敛建档。

## 二、Jellyfin 媒体库与辅助页连续画布／WCAG AA 收口

针对全工程源码巡检发现的 Batch 3 / P2 遗留缺口，完成以下最小收口（保留 `JellyfinSeriesView` / `JellyfinMediaDetailView` 暗色剧场背景与 `LaunchpadView` 黑底视频播放器不改）：

1. **[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)**
   - `JellyfinLibraryView`：将孤立 `.background { NastartThemeBackground() }` 升级为 `.nastartPageTheme(continuousCanvas: true)` + `.navigationTitle(service.name)` + `.navigationBarTitleDisplayMode(.inline)`，使启动台直入（`LaunchpadLayoutViews`）与媒体管理页（`LaunchpadMediaLibraryViews`）表现完全一致（对齐 `Emby` / `Plex` / `Navidrome` / `Audio Station`）。
   - `JellyfinFavoritesView`、`JellyfinSearchView`、`JellyfinCollectionView`、`JellyfinMusicAlbumView`：全部从 `.nastartPageTheme()` 升级为 `.nastartPageTheme(continuousCanvas: true)`，移除 `JellyfinHomeView`、`JellyfinResultGrid`、`JellyfinCollectionView` 内层冗余 `.background { NastartThemeBackground() }`。
   - 对比度收口：`JellyfinShelfHeader` 计数标签从 `.foregroundStyle(.tertiary)` 升级为 `DeviceInformationStyle.note`；`JellyfinLoginView`、`JellyfinHomeView`（连接状态与空态图标/说明）及 `JellyfinPosterCard` 副标题从 `.foregroundStyle(.secondary)` 升级为 `DeviceInformationStyle.note`。
2. **[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)**
   - `LocalFilePreviewScreen`：`.nastartPageTheme()` 升级为 `.nastartPageTheme(continuousCanvas: true)`。
3. **[AudioAirPlayDiagnostics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioAirPlayDiagnostics.swift)**
   - `AudioAirPlayComparisonScene`：调试对照 `Form` 接入 `.nastartInlineStackedPageList()` 与 `.navigationBarTitleDisplayMode(.inline)`。
4. **[NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)**
   - 扩展 `testP2MigratedViewsKeepContinuousCanvasAndInlineTitleContract`：覆盖上述全部 `15` 份 iOS 视图文件禁回退 `.nastartPageTheme()` / `.nastartStackedPageList()`，锁定 `LaunchpadView.swift` 仅余黑底视频播放器 1 处 `.nastartPageTheme()`，并核对 `tvos/NastartTV/Sources/` 仅 `TVViews.swift` 保留 `TVMediaDetailOfflineScene` 1 处 `.tvPageTheme()`（与 `TVClientTests` 对齐）。

## 三、全端验证结果

- **App 视图改动后 UI 回归（[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)、[AudioAirPlayDiagnostics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioAirPlayDiagnostics.swift) 最后编辑之后执行，应用源码此后未再变动）**：
  - `iPhone 13` 定向 `OfflineMediaUITests` `8/8 passed`（`TOP_GAP iPhone13 serviceDetail=16.0, devicesHeader=16.0 h=28.0, mineHeader=16.0 h=28.0, appearance=16.0, playerHeader=16.0 h=28.0`）；
  - `iPad (A16)` 定向 `OfflineMediaUITests` `7/7 passed`（`TOP_GAP iPad serviceDetail=16.0, devicesHeader=16.0 h=28.0, mineHeader=16.0 h=28.0, appearance=16.0, playerHeader=16.0 h=28.0`）。
- **最终编辑（`NonPlaybackPolicyTests.swift` 与恢复 `TVViews.swift`）后执行**：
  - `iPhone 13` 完整 `NastartTests`：**970 executed, 3 pre-existing skipped**（`testDeviceEnvironmentPublicEndpoints`、`testPiPRestoreAndCloseHaveDifferentSessionLifetimes`、`testPiPRetiredControllerCannotStopCurrentPendingRestore`）, **0 failed**；
  - `Apple TV 4K (3rd gen)`（`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）：`NastartTVTests` **144/144 passed**；`TVLaunchTests` 重点 3 项（`testOfflineLightVideoServicesReturnToOriginalCards`、`testOfflineMediaFirstLaunchpadResumeAndSourceFocus`、`testStackedSettingsRemoteMovesBetweenColumnsAndReturns`）**3/3 passed**；
  - 双平台通用无签名 `Release` 构建：`generic/platform=iOS`（`CODE_SIGNING_ALLOWED=NO`）与 `generic/platform=tvOS`（`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO`）均 `** BUILD SUCCEEDED **`。

## 四、剩余待真机验证项

- **`iPhone 18` 本轮前置待验清零**（除 iOS 27.3 行盒 `1–2 px` 是否另需微调已交付拍板之外，三主题同构/16 pt/流光顶栏均过）。
- 下次签名更新周期由 Muse 按需抽检（不需重做 `(e)` 或三主题首页）：
  1. `Jellyfin` 主页 / 收藏 / 搜索 / 片库网格 / 音乐专辑在流光（`glassDeck`）与浅暗模式下的连续顶栏与计数对比度；
  2. 前序 `LaunchpadConnectionViews`（iPad 横屏大字号连接失败横幅）与 `ThirdPartyAcknowledgementsView`；
  3. 独立现场项：iPad 双 App Split View 拖拽、原生 VoiceOver 实听、手势轻滑返回、AirPlay 接收端实声对照，以及 Apple TV 实体 Siri Remote 配对与回焦。
