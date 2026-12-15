# Nastart Plus 第一批权益调整与到期非破坏保留交接

- 日期：2026-12-14
- 依据文档：[Plus 权益整改方案](../../../product/PLUS-ENTITLEMENT-PROPOSAL-2026-12-14.md)
- 代码来源：当前完整工作树（未执行 reset / clean / revert；不改 NAS、账号、证书、签名或 App Store Connect）

## 1. 本批落地范围（Batch 1）

1. **开放「栈列」外观（`commandCenter`）给所有免费与过期用户（iPhone / iPad / Apple TV）**
   - iOS / iPadOS：[AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift) 将 `LaunchpadTheme.isPremium` 收窄为 `self == .glassDeck`（仅「流光」需 Plus）；新增 `LaunchpadTheme.resolved(canUsePremiumThemes:)` 与 `EntitlementStore.effectiveLaunchpadTheme(_:)`。
   - iOS / iPadOS 视图层：[AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)、[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)、[NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)、[AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)、[MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) 统一改为通过 `effectiveLaunchpadTheme` 解析实际渲染主题，允许免费与到期用户直接选用并保留「栈列」。
   - Apple TV：[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) 将 `TVLaunchpadTheme.requiresPlus` 改为 `self == .glassDeck`，同步更新 `TVPlusEntitlement.effectiveTheme(rawTheme:hasPlus:)` 让 `cleanGrid` 与 `commandCenter` 对非 Plus 放行；同时修复 `TVActiveStackedTheme` 与 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 中 `TVInformationCard` 的 `#else`（Release）分支直接返回 `false` 的硬编码，改调 `TVPlusEntitlement.effectiveTheme(rawTheme: theme, hasPlus: false)`，并补全 `TVDisconnectedLaunchpad` 通过 `effectiveTheme` 解析。

2. **清理 Plus 权益页与文案中未实现/误导权益，仅保留可实证能力**
   - [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift) 裁剪 `PlusFeature` 为 `iCloudSync` 与 `advancedThemes`（移除未落地的 `unlimitedCards` / `multipleDevices` / `moreReminders`）。
   - [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) `NastartPlusOverview` 精简为仅两张能力卡片（「流光高级外观」「自动 iCloud 云同步」），移除“更多启动台卡片 / 更多提醒与监测项”占位展示。
   - [zh-Hans.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) 与 [en.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) 同步更新 `plus.*` 权益描述，明确「清流」「栈列」免费、仅「流光」与自动 iCloud 云同步需 Plus，且到期不删除本机已配置数据。

3. **tvOS 订阅到期／无权益时的非破坏保留**
   - [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 移除 `TVAppearanceSettings`（切换开关、`.onAppear`、`.onChange(of: hasPlus)`）与 `TVPlusView` 中的 4 处强制覆盖 `theme = TVLaunchpadTheme.cleanGrid.rawValue`。
   - 原先用户保存 `glassDeck`（流光）后若到期或未激活 Plus，系统仅在渲染层面通过 `TVPlusEntitlement.effectiveTheme` 非破坏回退为 `cleanGrid`，偏好键值保持 `glassDeck` 不被洗掉，恢复 Plus 后自动回归；原选 `commandCenter`（栈列）则保持不回退。
   - 同时为 `OfflineRootStoresHost`（`#if DEBUG`）补入 `--offline-ios-free-entitlement` 启动夹具与 `CloudSyncStore(defaults: suite)` 注入，供离线自动化直接验证「我的 → iCloud 同步」在免费态的真实锁定状态。

## 2. 本轮未改动项（留待第 2 批及决策项）

- 未改动 NAS 服务端、账号体系、证书策略、设备签名或 App Store Connect 商品与价格。
- 未改动核心免费路径（文件/媒体浏览、独立影音库、基础音视频播控、提醒、`TVTasks` 与 `TVDeviceOverview`）。
- 留待确认与后续第二批决策项：
  1. Apple TV `TVCloudSyncStore` 尚未接入 StoreKit 订阅与 Plus 权益门控（与 iOS Bundle ID 分离，且 `Release` 当前仍存在独立条件宏，待确认是否纳入 tvOS StoreKit 同步权益）。
  2. 多 NAS 槽位支持与 iCloud 偏好恢复策略（`KeychainStore` 目前单槽位 `"primary-nas"`，尚不支持多设备同时保留）。
  3. 四端真机签名与现场实测仍交由 Muse 按现行流程另行覆装验证，本轮未触碰物理设备。

## 3. 离线自动化与通用构建结果

- **iOS（`Nastart.xcworkspace` / `Nastart`，`iPhone 13` 模拟器）**：
  - `NastartTests`（`NonPlaybackPolicyTests` + `AudioPlaylistRecentsCarPlayTests`）：**212 executed, 1 skipped（既有测试跳过项）, 0 failures**（含新增 `testBatch1CommandCenterIsFreeWhileGlassDeckAndCloudSyncPauseNonDestructivelyOnExpiry`）。
  - `NastartUITests / OfflineMediaUITests`（4 项：`testFreeUserCanUseStackedThemeWhileGlassDeckAndSyncStayGated`、`testStackedMineReachesThemePreviewAndReturns`、`testStackedThemePreview`、`testStackedSeriesPathFromLibraryToSeasonAndBack`）：**4/4 passed, 0 failures**。
  - 通用 `generic/platform=iOS`（`ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`）：`Debug` 与 `Release` **均 `BUILD SUCCEEDED`**。
- **tvOS（`NastartTV.xcodeproj` / `NastartTV`，Apple TV 4K 模拟器）**：
  - `NastartTVTests`（全量 13 个 Suite，含更新后的 `TVClientTests.testTVPlusEntitlementEffectiveThemeGatingAndControlCapabilities`）：**142/142 passed, 0 failures**。
  - `NastartTVUITests / TVLaunchTests`（3 项：`testFreeTVUserCanUseStackedThemeWhileGlassDeckNeedsPlus`、`testStackedSettingsRemoteMovesBetweenColumnsAndReturns`、`testStackedDevicesTabFirstDownLandsOnFilesAndKeepsRowReturnFocus`）：**3/3 passed, 0 failures**。
  - 通用 `generic/platform=tvOS`（`ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`）：`Debug` 与 `Release` **均 `BUILD SUCCEEDED`**。

## 4. 真机签装与首批验收回执（2026-12-14）

依据 [MUSE-2026-12-14-PLUS-BATCH1-DEVICE.md](MUSE-2026-12-14-PLUS-BATCH1-DEVICE.md)（完整工作树 `9f6f095c…`，无代码门控修改）：

- **签装核对**：`iPhone 13`（16.3.1）与 `iPad A16`（27.2.1）保数据覆装 Debug（ZIP `c25b0ee3…`、主程序 `3e78f506…`）；`Apple TV 4K` 第 3 代（27.2）保数据覆装 Debug（ZIP `e7bedb7a…`、主程序 `1f19c8df…`、Debug dylib `5e4396b5…`），三端均无参数启动；`iPad` 39 键与 `TV` 22 键偏好全字节一致，`iPhone 13` 48 键仅 `diagnostics.entries.v1` 变化（不记作全 plist 字节一致）；`iPhone 18` 不可达未动。
- **统一各端门控验收文案（按既定交互，不强改）**：
  - **iPhone / iPad（「流光」）**：带 Plus 标识；点按进入 **主题预览并给出 Plus 引导**（DEBUG 下展示调试解锁入口，Release 下跳转 `Nastart Plus` 权益页并展示锁定提示，非直接弹购买，亦非模态弹窗）。
  - **Apple TV（「流光」）**：无权益点按「流光」时弹出 **「需要 Nastart Plus」** 提示。
- **已闭真机子项**：
  1. `iPhone 13` / `iPad A16` / `Apple TV 4K` 免费态「清流」与「栈列」均实际应用；
  2. `iPad A16` 免费权益页仅展示「流光高级外观」「自动 iCloud 云同步」两项，同步开关 `enabled=false, value=0`；开启「流光」后关闭 Debug Plus 渲染回退清流，退出重进外观仍保持 `glassDeck` 且 `Debug Plus=false`；
  3. `Apple TV 4K`（Device Hub 软件遥控）关闭权益后回退清流且保留 `glassDeck`，重开权益自动恢复流光。
- **待续真机与决策项**：
  1. **真机待补**：免费「栈列」下的文件浏览、影音库详情至起播首帧实机证据；独立窗口验收真实 StoreKit 订阅到期、恢复购买与跨端自动同步；实体 Siri Remote 既有窗口独立开放；
  2. **产品待确认**（第 2 批启动前拍板，不改商品与价格）：Apple TV 同步（`TVCloudSyncStore`）是否纳入 Plus，以及多 NAS 槽位方案。

