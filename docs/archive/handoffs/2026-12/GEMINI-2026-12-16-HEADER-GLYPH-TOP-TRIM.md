# `(e)` 残差 2 终项收口：Section 0 节头字形行盒顶偏削减至 `<= 2 pt`（承接 `MUSE-2026-12-16-TOP-SPACING-RECHECK-2.md`）

- 日期：2026-12-16
- 工作区：`/Users/lagransun/workspace/Nastart`（保留全部未提交改动，未执行 `git reset` / `clean` / `revert`，未覆装真机，未修改 NAS、账号、凭据、DSM 域名＋端口、证书策略、Agent 配对、Plus 门控/商品、CarPlay 或播放状态机）
- 承接真机回执：[MUSE-2026-12-16-TOP-SPACING-RECHECK-2.md](MUSE-2026-12-16-TOP-SPACING-RECHECK-2.md)（包 `d3cdeff3…` 在 `iPhone 13` iOS 16.3.1 与 `iPad A16` iPadOS 27.2.1 实测：`残差 1` 两机均 `16.0 pt`（`0.0` 差）已收敛；`残差 2` 两机节头帧高 `30 pt`、`frame gap 16.0 pt`、跨机差 `1.0–1.5 pt` 与 `iPad AXL` 首节头 `30 → 59 pt` 均通过，仅默认字号字形净空 `18.7–20.5 pt` 因字体行盒升部留白 `2.7–4.5 pt` 高出 `14–18 pt` 带）

## 一、顶偏收敛手段与数值推演

- **选定方案**（[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)）：
  - 新增设计令牌 `AppTheme.firstSectionHeaderGlyphTrim: CGFloat = 2.5`，并在 `NastartSectionHeader40` 中读取 `@Environment(\.dynamicTypeSize)` 与纯逻辑 `NastartSectionHeader40.glyphTopOffset(isFirstSection:accessibilitySize:)`：
    - 仅当 `isFirstSection == true && !typeSize.isAccessibilitySize` 时，对 `HStack` 内容施加 `.offset(y: -2.5)`；
    - 当 `typeSize.isAccessibilitySize == true`（`AX1–AX5`）或次级节头（`isFirstSection == false`）时，保持 `offset = 0`。
- **为何选择 `.offset(y: -2.5)`（而非改动 `frame gap` 或 `padding(.top)`）**：
  1. `frame gap` 与卡片页保持完全一致的 `16.0 pt`（UI 实测仍为 `16.0 pt`、AX 节头帧高保持模拟器 `28.0 pt` / 真机 `30.0 pt`），不破坏既有已通过几何与间距令牌；
  2. 只消减文本行盒内部 `~2.7–4.5 pt` 固有升部留白：`@2x`（`iPad`）精确对应 `-5 px`（`-2.5 pt`），`@3x`（`13`）对应 `-7..8 px`（`-2.33..-2.67 pt`），据 `d3cdeff3…` 基线推演（待 Muse 实机确认）：
     - `iPhone 13`：顶偏由 `2.7–3.0 pt` 降至约 `0.2–0.7 pt`（严格留在 `y107..137` 帧内、无上缘负坐标或裁切），字形净空预计由 `18.7–19.0 pt` 落入 `~16.2–16.7 pt`；
     - `iPad A16`：顶偏由 `4.0–4.5 pt` 降至 `1.5–2.0 pt`（`<= 2.0 pt`），字形净空预计由 `20.0–20.5 pt` 落入 `17.5–18.0 pt`；
     - 跨机差预计维持 `~1.3–1.8 pt`（`<= 3 pt`）；
  3. 字体大号下 `typeSize.isAccessibilitySize` 自动返回 `0`，保证 `AccessibilityXL / AX5` 保持既已验证的 `30 → 59 pt` 随 Dynamic Type 增高与零裁切／零叠压。
- **同规则全页覆盖**：因所有 Section 0 节头页（`设备`、`我的`、`播放器设置`、`设备→网络`、`证书`、`服务资源`、`我的→帮助→开发诊断`、`启动台管理`、`分组顺序`、`隐私与安全`、`导出数据`、`帮助与关于`）共用 `NastartSectionHeader40(isFirstSection: true)`，全部自动同步生效；次级节头保留 `isFirstSection: false` 与既有间隔（实机 `28.7–47.3 pt` 视觉间隔）。

## 二、改动文件清单

1. [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)：新增 `AppTheme.firstSectionHeaderGlyphTrim = 2.5` 与 `NastartSectionHeader40.glyphTopOffset(isFirstSection:accessibilitySize:)`，仅在标准字号（`!accessibilitySize`）的 `isFirstSection` 上对节头内容行盒施加 `-2.5 pt` 垂直微调。
2. [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)：在 `testFirstSectionHeaderMatchesCardFirstTopOriginWithoutInflatedHeight` 补齐 `NastartSectionHeader40.glyphTopOffset` 三分支断言与 `.accessibility5`（`AX5`）下首节头高度随 Dynamic Type 增高（`> 40 pt`）校验。

## 三、最终验证与截图证据（均在最后一次改码后执行）

1. **`iPhone 13` 模拟器（390 pt，iOS 26.5）**
   - 完整 `NastartTests`（保留模拟器钥匙串签名）：**970 executed, 3 pre-existing skipped（`NonPlaybackPolicyTests/testDeviceEnvironmentPublicEndpoints`、`PlaybackNextCoreTests/testPiPRestoreAndCloseHaveDifferentSessionLifetimes`、`PlaybackNextCoreTests/testPiPRetiredControllerCannotStopCurrentPendingRestore`）, 0 failed**。
   - 定向 `OfflineMediaUITests` 6 项（`testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights`、`testBatch2DevicesAndMineRoundTrip`、`testUnifiedTypographyAndCardAlignmentAudit`、`testSixScreensPolishConsistencyEdgeStates`、`testFreeUserCanUseStackedThemeWhileGlassDeckAndSyncStayGated`、`testP0DeviceFilesDetailAndReturnPath`）：**6 passed, 0 failed, 0 skipped**。
   - 实测 AX `TOP_GAP iPhone13`：`serviceDetail=16.0`、`appearance=16.0`、`devicesHeader=16.0 (h=28.0)`、`mineHeader=16.0 (h=28.0)`、`playerHeader=16.0 (h=28.0)`，`网络详情`（「当前连接」）与 `开发诊断`（「快捷操作」）首节头断言全过。
   - 截图像素核对（`-2.5 pt` 修后 `@3x`）：`devices` / `mine` / `player` / `diagnostics` 首行字形像素顶由 `122.0 pt` 移至 `119.67 pt`（`network` `119.33 pt`），字形高度完整保持 `14.0–14.33 pt` 无裁切；目视复核：[topgap-iphone-devices-v3.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-iphone-devices-v3.png)、[topgap-iphone-mine-v3.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-iphone-mine-v3.png)、[topgap-iphone-player-v3.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-iphone-player-v3.png)、[topgap-iphone-network-v3.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-iphone-network-v3.png)、[topgap-iphone-diagnostics-v3.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-iphone-diagnostics-v3.png)。
2. **`iPad (A16)` 模拟器（横屏 1180×820＋窄窗／AX10，iOS 26.5）**
   - 合并 `OfflineMediaUITests` 5 项（`testBatch2DevicesAndMineRoundTrip`、`testIPadSidebarMigrationAndStatePreservation`、`testSixScreensPolishConsistencyEdgeStates`、`testThreeThemeLaunchpadIsomorphismNavBarsAndRowHeights`、`testUnifiedTypographyAndCardAlignmentAudit`）：**5 passed, 0 failed, 0 skipped**。
   - 实测 AX `TOP_GAP iPad`：`serviceDetail=16.0`、`appearance=16.0`、`devicesHeader=16.0 (h=28.0)`、`mineHeader=16.0 (h=28.0)`、`playerHeader=16.0 (h=28.0)`，且 `AccessibilityXL` 窄窗深色下首节头与行均无裁切无叠压。
   - 目视复核更新截图（含 AXL 窄窗实屏）：[topgap-ipad-devices-v3.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-ipad-devices-v3.png)、[topgap-ipad-mine-v3.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-ipad-mine-v3.png)、[topgap-ipad-player-v3.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-ipad-player-v3.png)、[topgap-ipad-network-v3.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-ipad-network-v3.png)、[topgap-ipad-diagnostics-v3.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-ipad-diagnostics-v3.png)、[topgap-ipad-ax10-devices-v3.png](file:///Users/lagransun/.gemini/antigravity/brain/99a80f0b-8e41-4df8-8939-860756d283bb/topgap-ipad-ax10-devices-v3.png)。
3. **`Apple TV 4K (3rd gen)` 模拟器（tvOS 27.2，`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）**
   - `NastartTVTests`：**144/144 passed, 0 failed**；
   - `TVLaunchTests` 3 项（`testOfflineLightVideoServicesReturnToOriginalCards`、`testStackedSettingsRemoteMovesBetweenColumnsAndReturns`、`testOfflineMediaFirstLaunchpadResumeAndSourceFocus`）：**3/3 passed, 0 failed**。
4. **双平台通用 `Release` 无签名编译**
   - `generic/platform=iOS`（`CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`；
   - `generic/platform=tvOS`（`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO`）：`** BUILD SUCCEEDED **`。

## 四、待 Muse 真机最小定点复验

- `残差 1`、`frame gap`、`帧高 30pt` 与已通过的 `(a)(b)(c)(d)(f)(g)` 均不必重做全套，本轮仅由 Muse 在重建签名 Debug 保数据覆装 `iPhone 13` / `iPad A16` 后定点复核：
  1. `设备`、`我的`、`我的 → 播放器设置`（及抽查 `设备 → 网络`、`我的 → 帮助 → 开发诊断`）：核对 `Section 0` 帧高 `26–34 pt`、`frame gap ~16.0 pt`、首行字形像素净空落入 **`14–18 pt`**（跨机差 `<= 3 pt`）、默认字号与 `AXL` 下均无裁切／不粘连；
  2. 空闲窗口同步 `iPhone 18` 与前序独立现场项（Split View 真拖拽、VoiceOver 实听、Apple TV 遥控器配对）。
