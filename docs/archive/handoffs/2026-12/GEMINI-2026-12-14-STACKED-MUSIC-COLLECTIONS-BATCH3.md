# 栈列第 3 批扩面：音乐媒体库（歌单／艺术家／目录集合）双端迁移交接

承接 [STACKED-APP-LAYOUT-REVIEW.md](../../../design/STACKED-APP-LAYOUT-REVIEW.md) 与 [GEMINI-2026-12-13-FINGERPRINT-STACKED-UI-AND-SERIES-BATCH3.md](GEMINI-2026-12-13-FINGERPRINT-STACKED-UI-AND-SERIES-BATCH3.md)，在 `/Users/lagransun/workspace/Nastart` 当前完整工作树推进栈列第 3 批音乐媒体库剩余集合／艺术家／歌单路径；未改动 `cleanGrid`/`glassDeck`、播控主控、AirPlay A/B 候选（仍待 Muse 实声）、签名、配对、端点或证书策略。

## 1. 代码改动范围

- **iOS / iPadOS（[NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)、[AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)）**：
  - `NavidromeArtistDetailView` 接入 `NastartStackedPage`：仅在 `commandCenter` 且有效 Plus 权益下，iPad 宽窗左侧展示 `.nastartStackedGroup()` 艺术家摘要卡（封面/图标、简体名称、专辑数，`navidrome.artist.stacked.summary`），右侧呈现专辑列表并在进入专辑后保留返回锚点；iPhone、iPad 窄窗及辅助大字号自动收成单栏顶部摘要＋专辑列表；`cleanGrid`/`glassDeck` 原样保留。
  - `NavidromePlaylistDetailView` 接入 `NastartStackedPage`：宽窗左侧渲染 2×2 拼图封面 `SubsonicPlaylistCollageThumb`、曲目数/总时长及 `NastartPillButtonStyle`「播放全部／加入队列」（`navidrome.playlist.stacked.summary`），右侧为曲目列表；单栏栈列模式显示横向摘要行；非栈列主题保持原按钮分组不动。
  - `AudioStationTrackCollectionView` 将原先仅限 `album != nil` 的分栏扩展至歌单、艺术家等集合详情（新增可选 `playlist` 与 `collectionSymbol` 参数并透传至各调用点）：宽窗左侧呈现 `AudioStationPlaylistCollageThumb` 拼图或类别图标摘要与「播放全部」（`audiostation.collection.stacked.summary`），窄窗自动收拢为单栏摘要（`audiostation.collection.summary`），非栈列保持原样。
- **tvOS（[TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift)、[TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)）**：
  - `TVNavidromePlaylistView` 统一改为 `TVAlbumDetailSplitContainer` + `TVAlbumTrackRowContent` / `TVAlbumTrackRowStyle`，与 `TVNavidromeAlbumView` 共享播放时长格式化，支持左栏封面/元数据/「全部播放」与右栏 `01..N` 曲目间遥控 `→` / `←` 焦点切换、在播高亮与退出播控回焦。
  - `TVNavidromeArtistView` 在栈列下采用左栏艺术家摘要（`tv.navidrome.artist.stacked.summary`）+ 右栏 `TVStackedRowStyle()` 专辑分组列表，配合 `rememberedAlbumID` 在进出专辑后精确恢复遥控焦点到来源专辑；同时为 `artistsContent` 与 `playlistsContent` 补齐 `.focusSection()`，修复从顶部标签栏按方向键向下进入稀疏网格时不易落焦的问题。
  - `TVAudioStationCollectionPage` 移除非专辑分支的旧竖排重复实现，使艺术家、歌单与目录集合共享 `TVAlbumDetailSplitContainer` 双栏结构与左右切栏焦点逻辑，保留全部既有 `tv.audiostation.collection.*` 标识与 `keepCollectionScoped` 边界。
- **离线隔离回归夹具与 UI 测试（[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)、[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)、[NastartTVApp.swift](../../../../tvos/NastartTV/Sources/NastartTVApp.swift)、[TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift)）**：
  - 扩充 `#if DEBUG` 离线场景 `--offline-stacked-collection-tracks` 与 `--offline-navidrome-collections`，使用合成回环数据验证 Audio Station 与 Navidrome 的歌单／艺术家双端交互与窄窗收拢。

## 2. 最终编辑后实测与构建证据

- `iPhone 13`（iOS 26.5 模拟器）`NastartUITests / OfflineMediaUITests` 定向 5 项：**`5/5`** 通过（`0` 失败，含新增 `testStackedAudioPlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow` 与 `testStackedNavidromePlaylistAndArtistUseSplitSummaryOnWideAndCollapseOnNarrow` 及既有专辑／收藏／发现测试）。
- `iPad A16`（iOS 26.5 模拟器）`NastartUITests / OfflineMediaUITests` 定向 5 项：**`5/5`** 通过（`0` 失败，含 iPad 横屏分栏→竖屏收单栏、平板横竖排切换与歌单/艺术家双路径）。
- `iPhone 13` `NastartTests` 5 套件（`AudioLyricsTests` `53/53`、`AudioPlaylistRecentsCarPlayTests` `10/10`、`MediaPlaybackQueueTests` `21/21`、`MiniPlayerTests` `16/16`、`NonPlaybackPolicyTests` `201` 含 `1` 跳过）：执行 **`301`** 项（`1` 跳过，`0` 失败）。
- `Apple TV`（tvOS 27.2 模拟器）：`NastartTVTests` **`138/138`** 通过（`0` 失败）；`NastartTVUITests / TVLaunchTests` 定向 6 项 **`6/6`** 通过（`0` 失败，含新增 `testStackedAudioPlaylistRemoteMovesBetweenSplitColumnsAndRestoresFocus` 与 `testStackedNavidromePlaylistAndArtistSplitRemoteNavigation`）。
- 通用架构无签名构建（`CODE_SIGNING_ALLOWED=NO`）：`generic/platform=iOS`（Debug、Release）与 `generic/platform=tvOS`（Debug、Release）4 项全部 **`BUILD SUCCEEDED`**。

## 3. 交 Muse 最小真机核对要点（可与前序 Debug 签装同批核验）

1. 在「编排 / 栈列」主题下（保留原签名、配对、DSM 端点、证书校验及既有待验项，不自行修改网络或 NAS）：
   - **iPad / iPhone**：在已授权的 Audio Station 与 Navidrome 中各打开 1 个**歌单**与 1 位**艺术家**：核对 iPad 横屏左栏摘要/拼图 + 右栏清单、转竖屏或切手机窄屏时收成单栏、点进单曲/专辑后再返回原歌单或艺术家时不丢定位。
   - **Apple TV 4K**：在已授权 Audio Station 或 Navidrome 歌单及艺术家页核对双栏呈现、遥控 `→` / `←` 切换播放与曲目列、进出播放器或专辑详情后遥控焦点回到原按钮/原专辑，以及从标签栏向下直达歌手/歌单网格焦点顺畅。
2. 既有的 **iPhone → MacBook 音频 AirPlay A/B 实声对照**（[GEMINI-2026-12-14-AIRPLAY-AUDIO-STATIC-DIAGNOSTICS-AND-AB.md](GEMINI-2026-12-14-AIRPLAY-AUDIO-STATIC-DIAGNOSTICS-AND-AB.md)）、**TV 实体 Siri Remote**、**iPad Split View** 与 **VoiceOver** 各自保持独立待验，不以离线通过替代。
