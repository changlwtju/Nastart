# 交接：3 号大目标第 1 件 — StoreKit 购买/恢复与订阅验证

- 大目标：3 号 Plus 与发布；拆分 `docs/project/PLUS-RELEASE-BREAKDOWN.md`
- 日期：2026-11-26
- 状态：待 Codex 实现

## 1. 背景（一句话）

Plus 现在只有只读预览页和 DEBUG 假状态，没有真实购买；这件把 Plus 变成真实可购买的订阅：StoreKit 2 接入、购买/恢复、订阅验证、门控按真实收据状态生效。

## 2. 商品定义（已定，暂定价，后续可改）

- 订阅组：`Nastart Plus`（一个订阅组，含以下两个商品）。
- 月度会员：商品 ID `com.changliwen.nastart.plus.monthly`，¥8/月，按月续订，随时可取消。
- 年度会员：商品 ID `com.changliwen.nastart.plus.yearly`，¥58/年，相较月付节省约 40%，推荐。
- 价格为暂定价：后续觉得不合理可以再改；改价只改 App Store Connect 与本地化文案，不改本件代码结构。
- App Store Connect 里的商品与订阅组由用户在控制台创建，不属本件代码任务；本件只做 App 内 StoreKit 实现，商品 ID 按上面两个写死。

## 3. 改哪些文件（精确到文件与函数）

- 新增 StoreKit 服务文件（建议 `ios/Nastart/Nastart/Core/Stores/PlusStore.swift`，文件名可由实现方定）：封装 StoreKit 2 的商品加载（`Product.products(for:)`）、购买（`purchase()`）、订阅状态查询（`Transaction.currentEntitlements`）、恢复（`AppStore.sync()` 后重查 entitlements）、交易监听（`Transaction.updates`）。
- `ios/Nastart/Nastart/Core/Stores/AppStateStores.swift`：`EntitlementStore`（约第 2576 行）接真实状态——`plusStatus` 由 PlusStore 的订阅验证结果驱动，不再只靠 `#if DEBUG` 置为 active；保留 DEBUG 下默认 active 仅用于本地调试（须明确标注为调试行为，不得带到 Release 逻辑里）；`canUse(_:)` 的 5 项门控（unlimitedCards、multipleDevices、iCloudSync、advancedThemes、moreReminders）保持不变。
- `ios/Nastart/Nastart/Core/Design/AppTheme.swift`：`NastartPlusOverview`（约第 345 行起）把「购买暂未开放」文案改为真实购买入口（月度/年度两个选项 + 恢复购买按钮）；`NastartPlusMembership`（约第 323–342 行）按真实订阅状态展示（free/active/expired/unavailable）。
- `ios/Nastart/Nastart/Features/Mine/MineView.swift`：`PlusView`（约第 141–155 行）挂载更新后的购买页；`plus.subscription.footer` 与 `plus.action.manage`（订阅管理入口）按 StoreKit 接入后启用。
- `ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings` 与 `en.lproj/Localizable.strings`（约第 516–554 行）：`plus.pricing.note` 的「仅作为产品预览」文案改为正式购买文案；`plus.purchase.unavailable` 仅保留为 StoreKit 不可用时的兜底。
- 新增 StoreKit 测试配置文件（建议 `ios/Nastart/Nastart/Nastart.storekit`）：含上述两个商品（月 ¥8、年 ¥58），供本地 StoreKit 测试用；Xcode scheme 的 StoreKit Configuration 指向它（只改本地测试配置，不改 Release 行为）。

## 4. 做到什么（数据模型、行为、边界）

- App 启动与进入 Plus 页时加载商品（两个商品均可查到价格与本地化信息）；加载失败时显示可读错误，不 crash。
- 购买：点月度或年度发起 StoreKit 购买，成功后 `plusStatus` 变 active，5 项权益立即生效；购买取消不报错、不改状态；购买失败显示可读原因。
- 恢复：恢复购买按钮走 `AppStore.sync()` 后重查 `Transaction.currentEntitlements`，有有效订阅即恢复 active，无订阅则明确提示无可恢复的订阅。
- 订阅验证：以 `Transaction.currentEntitlements` 为准；订阅过期后 `plusStatus` 变 expired，权益回收（按现有 `canUse(_:)` 门控）；不做服务端收据校验（无自有后端，纯 StoreKit 2 本地验证）。
- 交易监听：`Transaction.updates` 常驻监听，处理续订、退款、撤销、家庭共享等状态变化，及时更新 `plusStatus`。
- 边界：不联网也能看 Plus 页（显示缓存状态）；StoreKit 不可用（低版本、家长控制、沙盒异常）时明确提示，不 crash。

## 5. 不做什么（明确排除，避免漫延）

- 不改 Plus 权益内容（5 项权益不变）。
- 不改定价（价格由用户定；本件按暂定价 ¥8/月、¥58/年实现）。
- 不建 App Store Connect 商品（用户在控制台做）。
- 不做服务端收据校验（无自有后端）。
- 不碰 TMDB、CloudKit 同步、Agent、播放、DSM 等其他功能。
- 不改第 2–5 件的范围（隐私清单、第三方许可、Release 构建、TestFlight 提交）。

## 6. 测试与验收（实现方自己跑过再交回）

- 实现方须自己编过（Debug 与 Release 均能编过），并跑过：StoreKit 配置文件本地测试（沙盒购买、恢复、过期、取消）；`Transaction.currentEntitlements` 状态变化；`EntitlementStore` 在真实状态下的门控（5 项权益按状态开关）。
- 交回时附：改动文件清单、StoreKit 测试配置说明、沙盒测试结果（购买/恢复/过期/取消各一笔）、已知限制。
- Muse 真机验收标准：沙盒购买走通、恢复走通、订阅到期后权益回收、断网与取消购买不 crash、Release 包下门控按真实状态生效（非 DEBUG 假 active）。

## 7. 给 Codex 的转交指令（可直接转发）

> Nastart 3 号大目标第 1 件：StoreKit 购买/恢复与订阅验证。背景：Plus 现在只有只读预览和 DEBUG 假状态，没有真实购买。
>
> 商品（暂定价）：订阅组 Nastart Plus；月度 `com.changliwen.nastart.plus.monthly` ¥8/月；年度 `com.changliwen.nastart.plus.yearly` ¥58/年。App Store Connect 商品由用户在控制台建，你只做 App 内实现，商品 ID 按上面写。
>
> 任务：新增 StoreKit 2 服务（商品加载、购买、订阅查询、恢复、交易监听）；`EntitlementStore` 接真实订阅状态（保留 DEBUG 假 active 仅作本地调试标注）；`NastartPlusOverview` 把「购买暂未开放」改为真实购买入口（月/年 + 恢复购买）；更新本地化文案；新增 `.storekit` 测试配置文件。
>
> 约束：只改上面列的文件；不改 Plus 权益（5 项不变）；不改定价；不建 App Store Connect 商品；不做服务端收据校验；不碰 TMDB、CloudKit、Agent、播放、DSM。实现方必须自己编过（Debug 与 Release）、跑过 StoreKit 沙盒测试（购买/恢复/过期/取消）再交回。
