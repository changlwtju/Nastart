# 2026-12-14 剧集详情动态字号即时收栏与 Apple TV 单集标题裁切修复

依据真机回执 [MUSE-2026-12-14-FINGERPRINT-STACKED-UI-AND-SERIES-BATCH3-DEVICE.md](MUSE-2026-12-14-FINGERPRINT-STACKED-UI-AND-SERIES-BATCH3-DEVICE.md)（工作树 `/Users/lagransun/workspace/Nastart`，未执行 `reset`/`clean`，未重测 DSM／播放／已过容器指纹，未改签名、配对、账号、端点、证书、CarPlay 禁用与 TV Release CloudKit 门槛，未自行覆装真机）。

## 1. 根因与修复内容

### 1.1 iPad 已打开剧集详情时系统字号调整（`3 -> 10 -> 3`）不即时收栏
- **根因**：
  - [LibraryPosterWall.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift) 与 [SeriesViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SeriesViews.swift) 在 `.navigationDestination` 显式传入 `.environment(\.dynamicTypeSize, typeSize)`；当 `NetworkSeriesPage` 已推入栈后，处于退栈底层的父视图 `typeSize` 保持初始 `.large` 冻结，阻断系统字号变化向已打开详情与下级 `NetworkSeasonPage`／`NetworkLocalMediaDetail` 传播。
  - [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) 与 [OfflineMediaScene.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/OfflineMediaScene.swift) 原先对离线测试根节点硬写了 `.dynamicTypeSize(large ? .accessibility2 : .large)`。
- **修复**：
  - 在 [SourceContext.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SourceContext.swift) 为 `NetworkMediaAppearance` 增加默认 `nil` 的 `offlineDynamicTypeSize` 与 `OfflineDynamicTypeModifier`（仅用于 `--offline-ui-text-size large` 离线场景，正式环境保持 `nil` 不注入覆写）。
  - 移除 `LibraryPosterWall.swift` 与 `SeriesViews.swift` 四个 `.navigationDestination` 上的 `.environment(\.dynamicTypeSize, typeSize)` 冻结传入。
  - 在 `NetworkSeriesPage` 与 `NetworkLibraryPosterWall`（`#if os(iOS)`）同步监听 `UIContentSizeCategory.didChangeNotification`（`preferredContentSizeCategory.isAccessibilityCategory`），确保已打开详情页在系统字号 `3 -> 10` 时无需返回重进即刻收成单栏，且 `stackedSeasonSelectorCard` 在单栏模式下继续保留 `isSelected` 高亮与 `.isSelected` 辅助特质（选中第 2 季不丢失）；恢复 `10 -> 3` 时即刻恢复双栏并延续选中第 2 季。
  - `NetworkLibraryPosterWall`（`#if os(iOS)`）增加 `lastOpenedPosterID` 与 `ScrollViewReader`（`restorePosterScrollAnchor`），从详情返回海报墙时定位至原海报按钮 `anchor: .center`，保留返回锚点。`tvOS` 海报墙焦点恢复（`restorePosterFocusIfNeeded`）保持零改动。

### 1.2 Apple TV 27.2 右栏单集标题上缘裁切防护
- **根因与修复**：
  - 在 [MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift) 的 `MediaEpisodeRow`（`#if os(tvOS)`）：为文本 `VStack` 增加 `.padding(.vertical, 4)` 顶部／底部保护边距、`spacing: 6`、标题 `.lineSpacing(3)`、`.frame(maxWidth: .infinity, minHeight: artworkWidth * 9 / 16, alignment: .topLeading)` 与垂直居中箭头，避免 CJK 多行字体上缘升部紧贴容器或裁剪边界。
  - 在 [SeriesViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SeriesViews.swift) 的 `stackedTVEpisodesCard` 保持 `VStack` 行内 `.padding(.horizontal, 14).padding(.vertical, 12)` 与 `NetworkTVActionStyle(inset: true)` 的 `.padding(24)` 留白，未改动左栏海报回焦与播放器主控。

### 1.3 离线夹具与定向回归补充
- [OfflineMediaScene.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/OfflineMediaScene.swift)：将 `NavigationStack` 拆入不受外层 `@State` 切换影响的 `OfflineStackedSeriesNavigationHost`，提供 `--offline-ui-live-text-toggle` 离线切换按钮测试已打开详情期间字号变化；扩充第 2 季夹具至 6 集，覆盖短标题（`S2E1 短题` 无封面、`S2E4` 无封面、`S2E6` 无封面）、两行中文长标题（`S2E2`/`S2E3` 带 16:9 封面）及 3+ 行截断长标题（`S2E5` 带 16:9 封面）。
- [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)：新增 `testStackedSeriesPathLiveFontSizeToggleWhileSeriesDetailIsOpen`（iPad 横屏入详情选第 2 季 → 实时切换大字号立即单栏且保留选中态 → 恢复标准字号恢复双栏 → 返回保持原海报可见可点击），并在测试末尾恢复竖屏避免后续窄屏测试受遗留方向影响。
- [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift)：扩展 `testOfflineStackedSeriesPathSwitchesSeasonAndRestoresOriginalPosterFocus`，校验短／多行／截断及有／无封面各单集行高 `>= 126 pt`、横轴不越界（`0...1920`）、进详情返回保留 `S2E2` 焦点且行高完整、再按 `Menu` 回焦原剧集海报。

## 2. 本轮最终编辑后验证结果

- `swift test --package-path ios/Nastart/Packages/NetworkMedia --filter MediaPresentationTests`：**`8/8`** 通过（`0` 失败）。
- `swift test --package-path ios/Nastart/Packages/NetworkMedia --filter ServiceWebUIProberTests`：**`7/7`** 通过（`0` 失败）。
- iPad A16 模拟器（`E34E8DD8-0C53-4D24-BB2A-E896E7366544`）`NastartUITests` 定向 4 项（含新增实时字号切换与窄屏／大字号收拢／返回）：**`4/4`** 通过（`0` 失败）。
- iPhone 13 模拟器（`FB419079-E9C7-40A0-97D9-7F884CED5777`）`NastartUITests` 定向 3 项：**`3/3`** 通过（`0` 失败）。
- Apple TV 27.2 模拟器（`8AC459A5-42DE-48F5-8003-C26B19B4E969`）`NastartTVUITests` 定向 2 项：**`2/2`** 通过（`0` 失败）；`NastartTVTests`：**`138/138`** 通过（`0` 失败）。
- 通用无签名构建（`CODE_SIGNING_ALLOWED=NO`）：`generic/platform=iOS`（Debug、Release）与 `generic/platform=tvOS`（Debug、Release）全部 **`BUILD SUCCEEDED`**。

## 3. 转交 Muse 真机复验清单（仅两项修复＋既定硬件待验）

1. **iPad（`1180×820 pt` 横屏，栈列主题，SMB《庆余年（2019）》）**：打开剧集详情选中第 2 季后，保持停留在详情页将系统字号调为 `10`：核实无需返回海报墙重进，当前详情页立即收为单栏且保留「第 2 季」选中态；再将系统字号调回 `3` 并返回海报墙：核实即刻恢复双栏且返回海报墙仍定位在原海报处。另按原矩阵单独补真分屏（Split View）与原生 VoiceOver。
2. **Apple TV 27.2（深色、栈列，SMB《庆余年（2019）》第 2 季）**：进入剧集详情切换第 2 季、右移进入单集列并从第 2 集详情按 `Back` 返回列表与原海报：核实右栏短标题／长中文标题与有／无封面单集行上缘均无裁切，且二级返回仍准确回焦原剧集海报。物理 Siri Remote 操作仍单独列为待验。
3. **边界保持**：不重测 DSM、播放链路或已通过的容器指纹；不改签名、配对、账号、端点、证书、CarPlay 禁用与 TV Release CloudKit 门槛。
