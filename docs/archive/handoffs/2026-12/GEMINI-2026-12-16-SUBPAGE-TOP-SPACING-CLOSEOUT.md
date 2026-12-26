# 子页顶距双残差修复与三主题/行高令牌真机回归收口

- 日期：2026-12-16
- 工作区：`/Users/lagransun/workspace/Nastart`（保留全部未提交改动，未执行 `git reset` / `clean` / `revert`，未覆装真机，未修改 NAS、账号、凭据、DSM 域名＋端口、证书策略、Agent 配对、Plus 门控/商品、CarPlay 或播放状态机）
- 承接真机回执：[MUSE-2026-12-16-LAUNCHPAD-ISOMORPHISM-VERIFICATION.md](MUSE-2026-12-16-LAUNCHPAD-ISOMORPHISM-VERIFICATION.md)（包 `59ac87a4…` 已在 `iPhone 13` / `iPad A16` / `iPhone 18`（清流）真机通过 `(a)` 三主题同构与需关注弹窗、`(b)` 行高令牌 `56–57 / 60–61 / 68`、`(c)` 我的与各主 Tab/主题列表连续顶栏、`(d)` 主题预览去假行、`(f)` `13` 与 `iPad` 100% 滑杆最大辅助字号、`(g)` `iPad` 侧栏回归；仅 `(e)` 子页顶距留有两条残差）

## 一、两条顶距残差根因与代码修复

### 1. 残差 1：iOS 16（`iPhone 13` iOS 16.3.1）无节头 `List`/`Form` 首卡顶距 `35 pt`（规格 `16 pt`）
- **根因**：[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) 的 `nastartListTopMargin` 此前使用 `#available(iOS 17.0, *) { contentMargins(.top, spacing, for: .scrollContent) }`，在 iOS 16 上退回 `self`，使 `AppearanceSettingsView`（`Form`）与 `ServiceDetailView`（`List`）保留了 UIKit `.insetGrouped` 默认首组 `~35 pt` 顶部留白（比 iOS 17+/iPadOS 27 `16 pt` 多出 `19 pt`）。
- **修复**：在 [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) 为 `#unavailable(iOS 17.0)` 补入仅作用于 `spacing > 0` 且无 Section 0 节头的 `NastartLegacyListTopMarginBridge` 与可单测纯策略 `NastartLegacyListInsetPolicy.contentTopInsetAdjustment`：动态读取 `UICollectionView` 首项 `frame.minY`，当原值 `> targetSpacing + 2` 时仅向该视图施加 `targetSpacing - nativeFirstRowMinY`（例：`16 - 35 = -19 pt`）的 `contentInset.top` 并首帧对齐 `contentOffset`（保持滚动指示器不取负值），iOS 17+ 仍走原生 `contentMargins(.top, ...)`。

### 2. 残差 2：节头开头页（`设备` / `我的` / `播放器`）顶距 `35–50.5 pt` 且跨机差 `11–16 pt`
- **根因**：`NastartSectionHeader40` 此前无区分地对首节（Section 0）施加 `.frame(minHeight: 40, alignment: .bottom)`，在 UIKit 节头自带 `~14 pt` 上基线间隙基础上又叠出 `~20 pt` 空白；同时 iOS 17+（`iPad`）再额外叠入 `nastartListTopMargin(16)`，导致 `我的` 首节字形净空被推至 `50.5 pt`（`13` 上为 `35 pt`）。
- **修复**：
  - 在 [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) 为 `NastartSectionHeader40` 新增 `isFirstSection: Bool = false`，并为 `nastartInlineStackedPageList(topMargin:)` 提供可选 `topMargin` 参数；当 `isFirstSection == true` 时省略上方 `minHeight: 40, alignment: .bottom` 额外占位，仅保留 `.padding(.top, 2).padding(.bottom, 4)`。
  - 在以节头开篇的列表/表单页（[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 根页与文件列表、[DeviceStatusViews.swift](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift) `DeviceStatusView` 无负载卡态、[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) `MineView` 根页 / `LaunchpadGroupOrderView` / `PlayerSettingsView` / `PrivacySettingsView` / `DataExportView` / `HelpAboutView`）将首节头标记 `isFirstSection: true` 并传 `topMargin: 0`（其余次级节头保留 `40 pt`）。

## 二、改动文件清单

1. [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)：新增 `NastartLegacyListInsetPolicy`、`NastartLegacyListTopMarginBridge`、`NastartSectionHeader40(isFirstSection:)` 与 `nastartInlineStackedPageList(topMargin:)`。
2. [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)：`DevicesView`、`FileBrowserView` 首节头设 `isFirstSection: true` 与 `.nastartListTopMargin(0)`。
3. [DeviceStatusViews.swift](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift)：`DeviceStatusView` 按 `showsUtilization` 适配首节头与 `topMargin`，保持 `ServiceResourcesView` / `PackageServicesView` 默认 `.nastartInlineStackedPageList()`。
4. [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)：`MineView` 根页、`LaunchpadGroupOrderView`、`PlayerSettingsView`、`PrivacySettingsView`、`DataExportView` 与 `HelpAboutView` 首节头设 `isFirstSection: true` 并传 `topMargin: 0`。
5. [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)：新增 `testLegacyListTopInsetAdjustmentTargets16PointsWithoutOverAdjusting`（验证 `35 -> -19`、有节头返回 `nil`、已为 `16` 返回 `nil`）。
6. [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)：在 `testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights` 补入 `ServiceDetail` / `Appearance` `16.0 pt` 与 `Devices` / `Mine` / `Player` 首节头紧致顶距断言；为 `testIPadSidebarMigrationAndStatePreservation` 增加窄窗残留后的 `.landscapeRight`→`.landscapeLeft` 旋转唤醒保护。

## 三、最终验证与截图证据

1. **`iPhone 13` 模拟器（390 pt，iOS 26.5）**
   - 完整 `NastartTests`（保留模拟器钥匙串签名）：**969 executed, 3 pre-existing skipped（`NonPlaybackPolicyTests/testDeviceEnvironmentPublicEndpoints`、`PlaybackNextCoreTests/testPiPRestoreAndCloseHaveDifferentSessionLifetimes`、`PlaybackNextCoreTests/testPiPRetiredControllerCannotStopCurrentPendingRestore`）, 0 failed**。
   - 定向 `OfflineMediaUITests` 6 项（`testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights`、`testBatch2DevicesAndMineRoundTrip`、`testUnifiedTypographyAndCardAlignmentAudit`、`testSixScreensPolishConsistencyEdgeStates`、`testFreeUserCanUseStackedThemeWhileGlassDeckAndSyncStayGated`、`testP0DeviceFilesDetailAndReturnPath`）：**6 passed, 0 failed, 0 skipped**。
   - 实测 `TOP_GAP iPhone13`：`serviceDetail=16.0`、`appearance=16.0`、`devicesHeader=0.0`、`mineHeader=0.0`、`playerHeader=0.0`（均已目视核对最新 `b2-light-devices-root` / `b2-light-mine-root` / `b2-light-mine-player` 截图）。
2. **`iPad (A16)` 模拟器（横屏 1180×820＋窄窗，iOS 26.5）**
   - 组合 `OfflineMediaUITests` 5 项中 4 项（`testBatch2DevicesAndMineRoundTrip`、`testSixScreensPolishConsistencyEdgeStates`、`testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights`、`testUnifiedTypographyAndCardAlignmentAudit`）**4/4 passed**（`TOP_GAP iPad`：`serviceDetail=16.0`、`appearance=16.0`、`devicesHeader=0.0`、`mineHeader=0.0`、`playerHeader=0.0`，已目视核对截图）；
   - 因前序 `--offline-ui-p1-narrow` 用例留存窄窗旋转状态，`testIPadSidebarMigrationAndStatePreservation` 在组合包首跑超时于横屏等待，重启清理 `iPad` 模拟器窗口状态后单独执行 **`1 passed, 0 failed`**。
3. **`Apple TV 4K (3rd gen)` 模拟器（tvOS 27.2）**
   - `NastartTVTests`：**144/144 passed, 0 failed**；
   - `TVLaunchTests` 3 项（`testOfflineLightVideoServicesReturnToOriginalCards`、`testStackedSettingsRemoteMovesBetweenColumnsAndReturns`、`testOfflineMediaFirstLaunchpadResumeAndSourceFocus`）：**3/3 passed, 0 failed**。
4. **双平台通用 `Release` 无签名编译**
   - `generic/platform=tvOS`（`Release`，`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`；
   - `generic/platform=iOS`（`Release`，`CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`。
5. **文档与格式检查**
   - 执行 `python3 scripts/check_documentation.py && git diff --check` 通过。

## 四、待 Muse 复验与尚未关闭项

- 对照 `MUSE-2026-12-16` 上一轮真机已通过项（`(a)(b)(c)(d)(f)(g)`）不必重跑全套，仅需基于当前工作树重建 iOS 签名 Debug 保数据覆装并定点复核：
  1. **iPhone 13（iOS 16.3.1）**：核对 `外观`、`服务详情` 首卡顶距从 `35 pt` 收敛至 `16 pt`（`y ≈ 107`），`设备`、`我的`、`播放器` 首节字形净空约 `~14–16 pt`；
  2. **iPad A16（iPadOS 27.2.1）**：核对 `设备`、`我的`、`播放器` 首节字形净空从 `30.5–50.5 pt` 降至约 `~14–16 pt`，并与 `iPhone 13` 跨机差收敛至 `<= 2–3 pt`；
  3. **iPhone 18 Pro Max（空闲窗口）**：补采栈列 / 流光三主题启动台对照并恢复用户原「流光」主题；
  4. **独立待现场项**：iPad 双 App 真分屏拖拽、原生 VoiceOver 实听、Apple TV 遥控器+PIN 配对后十尺实拍与回焦。
