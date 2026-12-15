# 2026-12-15 三端界面一致性 P2：共享模板收敛、大字号叠压修复、功能对比度补齐与防回归守门

## 承接与修复动机

1. 承接 Muse Batch 3 真机回执 [MUSE-2026-12-15-UI-CONSISTENCY-BATCH3-DEVICE.md](MUSE-2026-12-15-UI-CONSISTENCY-BATCH3-DEVICE.md)（`iPhone 13` / `iPad A16` 主程序 `170a9f66…`、`Apple TV 4K` `7f0065be…` 保数据覆装并完成启动台搜索详情/管理服务、`Audio Station` 歌手与专辑、`iPhone 13` 辅助字号 10 开发诊断真机回原项；`Navidrome` 原生授权曲库、真实双 App 分屏、原生 VoiceOver 与实体 Siri Remote 仍单列待现场）。
2. 在复核 Batch 3 `iPad` 深色 `AccessibilityXL`（辅助字号 10）`NavidromeCategoryBrowserView` 截图时，发现顶部大标题（`"艺术家"`）因缺失 `.navigationBarTitleDisplayMode(.inline)` 与 `.nastartListTopMargin(AppTheme.inlineContentSpacing)` 组合后向下叠压横向分段按钮 `"歌曲"`。
3. 在全站 P0/P1/Batch 2/Batch 3 迁移页复查中，清理仍遗留低对比 `.foregroundStyle(.secondary)` 的非图标静态功能文案、空态/错误说明、媒体元数据及只读信息卡键标签，全部统一升级为 `DeviceInformationStyle.note`（iOS，`≥ 7.54:1` / `10.31:1`）或 `TVTheme.note`（tvOS，`≥ 4.5:1`），同时刻意保留装饰性系统图标及 tvOS 白胶囊焦点行自带的自适应色。不改动 NAS、账号、端点、凭据、证书、配对、Plus 门控、CarPlay、TV Release 签名门槛及播放状态机。

---

## 本批源码改动

### 1. 大字号标题叠压修复 + 共享页模板提炼
- [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)：为 `NavidromeCategoryBrowserView` 补齐 `.navigationBarTitleDisplayMode(.inline)`，彻底消除大字号 `"艺术家"` 与分段栏 `"歌曲"` 垂直重叠；并切入 `.nastartInlineStackedPageList()`。
- [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)：提炼 `func nastartInlineStackedPageList() -> some View`（等价 `.nastartStackedPageList(continuousCanvas: true, topMargin: AppTheme.inlineContentSpacing)`），并将全工程 29 处稳定同语义列表/表单页统一收敛至该模板（涉及 [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)、[LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)、[LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)、[AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)、[LaunchpadDirectMediaSetupView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadDirectMediaSetupView.swift)、[LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift)、[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)、[DeviceStatusViews.swift](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift)、[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)、[GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)）。
- [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)：提炼 `func tvContinuousInformationPage() -> some View`（等价 `.tvPageTheme(continuousCanvas: true).tvInformationLayout()`），并将 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)（9 处）与 [TVTaskViews.swift](../../../../tvos/NastartTV/Sources/TVTaskViews.swift)（3 处）共 12 处信息/管理页面收敛至该模板，保留 `TVMediaDetailOfflineScene` 等海报页原结构不动。

### 2. 全量静态功能文案对比度补齐（iOS `91` 处 + tvOS `44` 处）
- **iOS (`DeviceInformationStyle.note`)**：升级 [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)（3 处）、[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)（`FileBrowserView` 13 处报错/空态/大小/时间文案）、[EmbyLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)（5 处）、[PlexLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/PlexLibraryView.swift)（3 处）、[LaunchpadDirectMediaSetupView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadDirectMediaSetupView.swift)（1 处）、[LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift)（1 处）、[LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)（6 处）、[LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)（17 处欢迎/HTTPS/证书/校验说明）、[AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)（18 处）与 [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)（24 处）。
- **Apple TV (`TVTheme.note`，仅静态非聚焦文本与只读键名)**：升级 [TVTaskViews.swift](../../../../tvos/NastartTV/Sources/TVTaskViews.swift)（2 处）、[TVEmbyView.swift](../../../../tvos/NastartTV/Sources/TVEmbyView.swift)（3 处）、[TVPlexView.swift](../../../../tvos/NastartTV/Sources/TVPlexView.swift)（3 处）、[TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift)（5 处）、[TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)（6 处）与 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)（25 处，含 `TVInformationCard` 字段键、文件空态/提示、容器端口/脱敏指纹与扫码说明）。

### 3. 三端 P2 防回归守门测试
- [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)：新增 3 项单元与源码契约守门：
  - `testP2NoteColorMeetsWCAGAAAcrossLightAndDarkCanvas`：校验 `DeviceInformationStyle.note` 在浅色（`#F9F9F7` / `#FFFFFF`）与深色（`#121214` / `#1C1C1E`）背景上均满足 WCAG AA `>= 4.5:1` 对比度。
  - `testP2MediaInformationPageLayoutThresholds`：校验 `< 900 pt` 与 `accessibilitySize == true` 时单栏收拢、`>= 900 pt` 标准字号时双栏及左栏 `[248, 320]` 边界。
  - `testP2MigratedViewsKeepContinuousCanvasAndInlineTitleContract`：扫描已迁移 Batch 2/3 文件无裸 `.nastartPageTheme()` 回退、严格文件无 `.foregroundStyle(.secondary)` 回退，并校验全部 `.nastartInlineStackedPageList()`＋`.navigationTitle(` 组合均有 `.inline` 约束以防大字号叠压。
- [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：新增 `testP2TVThemeNoteContrastMeetsWCAGAA` 与 `testP2TVMigratedViewsKeepContinuousCanvasContract`。
- [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)：`testBatch3MediaAndServiceConsistency` 在 `dark-ax10` 下直接几何断言 `navBar.frame.maxY <= songsTab.frame.minY + 1`；新增 `testP2AccessibilityXLAndReturnGuardrailsAcrossAudioAndLaunchpad`。
- [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift)：新增 `testP2TVFocusAndReadabilityGuardrails`。

---

## 最终验证（全部在最终源码改动后完成）

1. **`iPhone 13` 模拟器 (`FB419079-E9C7-40A0-97D9-7F884CED5777`)**：
   - 定向 UI：`OfflineMediaUITests` **`7/7`** 通过（`0` 失败，`254.006 s`，含 `testP2AccessibilityXLAndReturnGuardrailsAcrossAudioAndLaunchpad`、`testBatch3MediaAndServiceConsistency`、`testBatch2DevicesAndMineRoundTrip`、`testStackedLaunchpadServiceSheetsAndSearchSubpages`、`testStackedNavidromePlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow`、`testStackedAudioPlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow`、`testStackedSeriesPathFromLibraryToSeasonAndBack`）。
   - 7 套件单元测试（保留 Simulator Keychain 签名，去除 `CODE_SIGNING_ALLOWED=NO`）：共 **`311`** 项（`1` 既有跳过 `testDeviceEnvironmentPublicEndpoints`、`0` 失败，`29.634 s`；含 `AudioLyricsTests` `53/53`、`MediaPlaybackQueueTests` `21/21`、`MiniPlayerTests` `16/16`、`NonPlaybackPolicyTests` `204` 含 `1` 跳过、`SFTPTransportTests` `4/4`、`ServiceVisibilityIdentityTests` `2/2`、`TaskNotificationTests` `11/11`）。
2. **`iPad A16` 模拟器 (`E34E8DD8-0C53-4D24-BB2A-E896E7366544`)**：
   - 定向 UI：`OfflineMediaUITests` **`5/5`** 通过（`0` 失败，`140.166 s`），并目视核验对比度升级后导出的 `b3_dark_ax10_navidrome_category_aa.png`、`b3_dark_ax10_navidrome_artist_return_aa.png` 与 `p2_dark_ax10_audio_album_aa.png`（`"艺术家"` 内联无叠压、深色 `AccessibilityXL` 副标题对比度明显提升且行高可达）。
3. **`Apple TV 4K` 模拟器 (`52498E46-CF40-46DA-BDE2-1BF10826D7ED`，保留 Simulator Keychain 签名)**：
   - 单元测试：`NastartTVTests` **`144/144`** 通过（`0` 失败，`37.580 s`）。
   - 定向 UI：`NastartTVUITests/TVLaunchTests` **`3/3`** 通过（`0` 失败，`92.085 s`）。
4. **`NetworkMediaTests`（macOS，`NetworkMedia` 未做进一步改动）**：`swift test` **`470`** 项（含 `6` `impacket` 跳过、`0` 失败）＋ `Swift Testing` `4/4` 通过（随后重跑阶段出现过单次测试流卡顿，已确认 `NetworkMedia` 无改动）。
5. **通用无签名构建 (`ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`)**：
   - `generic/platform=iOS`：`Debug`、`Release` 均 **`BUILD SUCCEEDED`**。
   - `generic/platform=tvOS`：`Debug`、`Release` 均 **`BUILD SUCCEEDED`**。

---

## 真机与待续收口

- **仍需 Muse 真机窗口**（沿用 [Batch 3 真机回执](MUSE-2026-12-15-UI-CONSISTENCY-BATCH3-DEVICE.md) 中的真实未验项，加上本轮 P2 修复与全量对比度升级）：
  1. iPhone / iPad 在真实系统 `AccessibilityXL` 下检查 `Navidrome` 分类页顶栏内联标题与分段栏零叠压及副标题清晰度；
  2. 原生 **VoiceOver** 读屏焦点顺序、iPad 真实 **Split View** 动态换宽、真实授权 `Navidrome` 曲库与 `Emby`/`Plex` 目录及外置播放器选择器末行；
  3. Apple TV 实体 **Siri Remote** 方向键/Select/Back（Batch 2 帮助/隐私两级 Back + Batch 3 Emby / Navidrome 歌单→详情→Back）与电视十尺对比度。
