# Plus 第一批补验收口与独立 Sandbox 验收前置条件清单

- 日期：2026-12-14
- 依据回执与代码核查：[MUSE-2026-12-14-PLUS-BATCH1-DEVICE.md](MUSE-2026-12-14-PLUS-BATCH1-DEVICE.md)、[GEMINI-2026-12-14-PLUS-BATCH1-STACKED-FREE-AND-EXPIRY.md](GEMINI-2026-12-14-PLUS-BATCH1-STACKED-FREE-AND-EXPIRY.md)、[PlusStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/PlusStore.swift)、[CloudSyncStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/CloudSyncStore.swift)、[Nastart.xcscheme](../../../../ios/Nastart/Nastart.xcworkspace/xcshareddata/xcschemes/Nastart.xcscheme)
- 边界声明：不修改门控代码、商品 ID/定价、生产数据、NAS、证书、配对边界或强制交互。

## 1. Plus 第一批补验闭环结果

- **已闭环真机项（不重测、不改现有门控）**：
  - `iPhone 13`（Debug `3e78f506…`）、`iPad A16`（Debug `3e78f506…`）与 `Apple TV 4K`（Debug `1f19c8df…`，软件遥控）均已在**免费「栈列」**下完成：
    1. 真实 NAS 文件浏览；
    2. Jellyfin 影片详情打开；
    3. 视频起播出画（首帧）。
- **独立留待其他窗口项**：Apple TV 实体 Siri Remote 与 HDMI 输出、真实订阅到期／恢复购买／跨端 iCloud 同步、`tvOS` 正式权益与同步接入。

## 2. 独立 Sandbox 真实订阅与跨端同步验收前置条件核对清单

现装 Debug 构建因使用 [Nastart.Debug.entitlements](../../../../ios/Nastart/Nastart/Nastart.Debug.entitlements)（空字典）且定义 `NASTART_NO_ICLOUD`，主动跳过 `CKContainer` 初始化（[CloudSyncStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/CloudSyncStore.swift#L198-L225)）；同时 [Nastart.xcscheme](../../../../ios/Nastart/Nastart.xcworkspace/xcshareddata/xcschemes/Nastart.xcscheme#L72-L74) 挂载了本地 [Nastart.storekit](../../../../ios/Nastart/Nastart/Nastart.storekit)。因此，**任何基于 Debug Plus 开关或本地 `Nastart.storekit` 的测试均不得作为真实订阅与跨端同步结案**。

启动独立 Sandbox 验收窗口前，须逐项核实以下前置条件：

1. **付费开发者签名与 CloudKit 权限（两台 iOS 真机）**
   - [project.pbxproj](../../../../ios/Nastart/Nastart.xcodeproj/project.pbxproj) 当前配置为个人免费团队 `DEVELOPMENT_TEAM = 5436TB5498`（不支持 CloudKit）。
   - 两台待测 iOS 设备（如 `iPhone 13` 与 `iPad A16`）须安装由付费开发者账号签名的同一验证构建（如带 CloudKit 的 Release / TestFlight / 专用 Ad-Hoc 签名配置），具备 [Nastart.entitlements](../../../../ios/Nastart/Nastart/Nastart.entitlements) 中的 `iCloud.com.changliwen.nastart`、`CloudKit` 及 `ubiquity-kvstore` 权限，且编译条件**不得包含 `NASTART_NO_ICLOUD`**。
2. **CloudKit 容器环境与测试数据隔离**
   - 确认 Apple CloudKit 后台容器 `iCloud.com.changliwen.nastart` 与待测构建对应的环境（Development / Production）已部署所需 `privateCloudDatabase` 记录类型（`CloudSyncDomain`: `services` / `NastartTasks` / `NastartPreferences`）。
   - 两台 iOS 设备登录同一测试用 Apple ID 开启 iCloud Drive/iCloud 权限，且仅使用**测试专用事项、外观或非生产配置**验证跨端写读，不混用生产数据或篡改既有 NAS 凭据。
3. **App Store Connect 商品可用性与 Sandbox 测试账号**
   - 确认 App Store Connect 中订阅组 `Nastart Plus` 下现有商品 `com.changliwen.nastart.plus.monthly`（月度）与 `com.changliwen.nastart.plus.yearly`（年度）为 Sandbox 可拉取与可购状态（`Product.products(for:)` 校验 `.autoRenewable`，**不修改商品价格、周期与 ID**）。
   - 准备可用 Sandbox 测试账号（明确测试所用区域、密码策略及沙盒短续订/快速到期周期以便触发真实到期）。
4. **解除本地 `.storekit` 截获**
   - 确认验证安装包并非通过挂载 `../Nastart/Nastart.storekit` 的 Xcode 本地 StoreKit 测试会话运行（若通过 Xcode 启动则先将 Scheme 的 StoreKit Configuration 切为 `None`，或直接运行独立签装包/TestFlight），确保购买、续订状态、到期与 `AppStore.sync()` 均经过真实 Sandbox 服务器。
5. **验收动作与通过标准**
   - **购买解锁**：在 Sandbox 环境下真实购买，核实 `PlusStore.entitlement()` 转 `.active`，「流光」外观切换与「自动 iCloud 云同步」可用。
   - **跨端写读**：在设备 A 写入测试数据并同步，在设备 B 同账号下实读一致结果与同步状态。
   - **真实到期回收**：等待 Sandbox 订阅自然到期（通过 `EntitlementStore` `nextCheck + 1s` 刷新机制），核实**仅收回「流光」渲染（非破坏回退清流，保留键值）与自动同步（`pauseForEntitlementExpiration()`）**，**本机设置、书签与历史记录全部保留且可正常使用「栈列」与媒体路径**。
   - **恢复购买解锁与再同步**：执行真实「恢复购买（`AppStore.sync()`）」或在重新有效订阅后恢复真实有效权益，核实流光自动回归可用且可继续跨端写读测试数据。

## 3. 单列事项（不混入本轮 iOS Sandbox 验收）

- **Apple TV（`com.changliwen.nastart.tv`）**：当前无 StoreKit IAP 实现，Release 下 `TVPlusEntitlement` 恒为无 Plus，且 [NastartTV.Debug.entitlements](../../../../tvos/NastartTV/NastartTV.Debug.entitlements) 无 CloudKit；tvOS 正式权益接入与 `TVCloudSyncStore` 门控方案继续单列待定。
- **多 NAS 槽位**：继续单列待产品确认，暂不动 [KeychainStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/KeychainStore.swift) 单槽位结构。
