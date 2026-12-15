# 3 号大目标：Plus 与发布 — 拆分

- 大目标：3 号（总纲顺序：1 Cloud 同步 → 2 Agent → 3 Plus 与发布）
- 拆分日期：2026-11-26
- 状态：拆分已定，第 1 件待商品定价确认后写交接
- 摸底：2026-11-26 调查完成，未改代码。摸底结论见下文「现状」一节。

## 目标

上架那条线：StoreKit 购买/恢复与订阅验证、正式 Release 验证、隐私/依赖许可、TestFlight/App Store。前面几块（Cloud 同步、Agent）已稳，现在收这条线。

## 前置条件（两件，缺一不可上架）

1. **苹果付费开发者计划（$99/年）**：当前为免费团队（Team 5436TB5498，7 天描述文件）。TestFlight 与 App Store 提交必须有付费计划；生产 CloudKit 容器同样需要（此前已暂缓）。第 5 件依赖此项，第 1–4 件不依赖，可先做。
2. **Plus 商品形态与价格（已暂定，2026-11-26 用户确认）**：月度 ¥8/月、年度 ¥58/年（相较月付节省约 40%）；后续觉得不合理可以再改。商品 ID：月度 `com.changliwen.nastart.plus.monthly`、年度 `com.changliwen.nastart.plus.yearly`，订阅组 `Nastart Plus`。第 1 件交接已按此写好。
- **TMDB 免费条款与 Plus 的关系（2026-11-26 用户提出，Muse 已核实）**：App 的 TMDB 资料补全是用户自带凭据（BYOK）模式——用户在设置里粘贴自己的 TMDB API 读访问令牌，存本机钥匙串（不进 iCloud 同步），功能默认关闭、须手动开启；App 内不内置开发者自己的 TMDB key；TMDB 不是 Plus 权益（Plus 5 项为卡片/设备/同步/主题/提醒），免费版可用；设置页已按 TMDB 要求展示声明 "This product uses the TMDB API but is not endorsed or certified by TMDB."。TMDB 官方条款：免费 key 仅限非商业用途，商业用途（向含 TMDB 集成的 App 收取费用）须另签商业协议（销售团队报价，约 $149/月）。因本 App 采用 BYOK 且 TMDB 不在付费权益内、开发者不提供也不从 TMDB 获利，风险已大幅降低；处理意见：保持 BYOK、免费版、手动开启不变，不内置 key、不把 TMDB 放进 Plus；此结论记入第 3 件（第三方许可与致谢）。

## 现状（2026-11-26 摸底）

- **Plus 架子已有，StoreKit 实现完全没有**：只读预览页 `NastartPlusOverview`、门控模型（`PlusStatus`/`PlusFeature`/`EntitlementStore`，5 项权益）、定价文案均已存在；`plusStatus` 默认 free，只有 DEBUG 下置为 active，全仓库无任何代码能把它变成真实付费状态。无 `.storekit` 配置、无 `import StoreKit`、无商品 ID、无购买/恢复/订阅验证代码。
- **发布配置半成品**：版本 0.1.0，build 1；一个共享 scheme（Test/Launch=Debug，Profile/Archive=Release）；Release entitlements 只有 CloudKit；无 Release 专用脚本、无 fastlane、无 exportOptions.plist、无 App Store Connect 配置。
- **隐私**：无 `PrivacyInfo.xcprivacy`；App 本身不收集数据、无分析/广告/追踪（干净）；App 内有「隐私与安全」页（Keychain 凭据状态），但无指向官网隐私页的链接。
- **第三方依赖与许可**：MobileVLCKit 3.7.3（CocoaPods，LGPL）；KSPlayer（本地 SPM 包，依赖远程 FFmpegKit）。**KSPlayer 许可证不一致：LICENSE 文件是 GPL v3，podspec 声明 MIT**，上架前须弄清。CocoaPods 自动生成的致谢文件存在，但 App 内无致谢入口、无调用点。
- **现有文档**：`docs/project/APP-DEVELOPMENT-OVERVIEW-2026-11-02.md` 有相关盘点（Plus 商业化缺口、TestFlight 未形成交付、发布前核清单）；`docs/project/COST_BREAKDOWN.md:38` 记 Apple Developer Program $99/年为 App Store/TestFlight 必需。无专门的 Plus 拆分文档、无 StoreKit 设计文档、无发布检查清单文档。

## 拆件（共 5 件）

### 第 1 件：StoreKit 购买/恢复与订阅验证（代码完成、本地测试通过，Sandbox 验收延后）

- **目标**：把 Plus 从只读预览变成真实可购买的订阅，购买/恢复/订阅验证闭环，门控按真实收据状态生效。
- **范围**：StoreKit 2 接入；商品 ID 与订阅组（按确认后的价格与商品形态）；购买、恢复购买、订阅状态查询（`Transaction.currentEntitlements`）；收据/订阅验证；`EntitlementStore` 接真实状态（去掉 DEBUG 假 active，Release 下按收据门控 5 项权益）；购买暂未开放文案改为真实购买入口；`plus.pricing.note` 等预览文案按正式商品更新。
- **不做**：改 Plus 权益内容（5 项权益不变）；改定价（价格由用户定，不由实现方定）；App Store Connect 后台配置（用户或 Muse 在控制台做，不属代码交接）；TestFlight/App Store 提交（第 5 件）。
- **验收**：实现方自己编过、跑过 StoreKit 相关测试；Muse 真机验收：沙盒购买/恢复走通、订阅到期后权益回收、断网与取消购买不 crash、Release 包下门控按真实状态生效（非 DEBUG 假 active）。
- **状态**：代码完成、本地测试通过，Sandbox 真机验收延后至开通付费计划后。Codex 已交回（9 个文件，补丁与证据在 Mac `~/Library/Logs/Nastart-StoreKit-fc4HDh/`，本地 StoreKit 5 项自动化 + 1 项取消实测通过，真机安装 0 台）。交接 `docs/handoffs/MUSE-TO-CODEX-PLUS-RELEASE-PIECE-01-STOREKIT-2026-11-26.md`。待开通付费计划后补做：App Store Connect 建商品、Sandbox 账号、真机购买/恢复/取消/到期回收/断网验收。

### 第 2 件：隐私清单与数据处理（已验收，2026-11-26）

- **目标**：补齐 App 隐私合规材料，App 内外口径一致。
- **范围（分两段）**：
  - 现在做（不需要付费计划）：新增 `PrivacyInfo.xcprivacy`（按实际数据实践：不收集、无追踪）；App 内「隐私与安全」页链到官网隐私页 `website/privacy.html`（自定义域名 `https://nastart.lagransun.cn/privacy.html`）；`Info.plist` 的 `NSAllowsArbitraryLoads` 说明（为何允许任意加载，是否可收窄）。
  - 开通付费计划后做：App Store Connect 隐私问卷答案（与隐私清单一致）。
- **不做**：改数据收集行为（App 本身不收集，不新增收集）；改官网隐私页正文（9-2 已验收）。
- **验收**：实现方自己编过；Muse 验收：隐私清单与官网隐私页口径一致、App 内隐私页链接可达、Release 包无新增数据收集；问卷部分待开通后补。
- **状态**：已验收，2026-11-26。交接 `docs/handoffs/MUSE-TO-CODEX-PLUS-RELEASE-PIECE-02-PRIVACY-2026-11-26.md`；验收记录 `docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-26-PLUS-RELEASE-PIECE-02-ACCEPTANCE.md`。签名包主程序 SHA `94d71c6b…2d3a` 已装 iPhone 13 并验隐私政策跳转；App Store Connect 隐私问卷待开通付费计划后补。

### 第 3 件：第三方许可与致谢（已验收，2026-11-26）

- **目标**：第三方依赖的许可证合规，App 内可查。
- **范围**：核查全部第三方依赖的许可证（MobileVLCKit LGPL、KSPlayer、FFmpegKit 及其传递依赖）；**先解决 KSPlayer 许可证不一致（LICENSE 文件 GPL v3 vs podspec 声明 MIT）**，确认实际许可证并记录结论；App 内新增致谢页（Settings 或「我的」页入口），展示各依赖名称、版本与许可证；CocoaPods 生成的致谢内容纳入 App 内展示。
- **不做**：换依赖（不替换 MobileVLCKit/KSPlayer/FFmpegKit）；改依赖版本。
- **验收**：实现方自己编过；Muse 验收：致谢页可达、内容与实际依赖一致、KSPlayer 许可证结论有书面记录。
- **状态**：已验收，2026-11-26。验收记录 `docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-26-PLUS-RELEASE-PIECE-03-ACCEPTANCE.md`。

### 第 4 件：Release 构建与正式验证（阻塞，2026-11-26：免费团队不支持 iCloud，签名 IPA 延后至开通付费计划后）

- **目标**：建立可重复的 Release 构建流程，正式 Release 包经过完整验证。
- **范围**：Release archive/export 流程（exportOptions 配置、脚本化）；正式 Release 包验证：版本号与 build 号规则（当前 0.1.0 / 1）、Release 下 CloudKit 容器、Plus 门控按真实状态、启动与核心流程回归（DSM、Jellyfin、Agent、同步）；Release 包与 Debug 包行为差异清单。
- **不做**：改版本号规则以外的产品行为；TestFlight/App Store 提交（第 5 件）。
- **验收**：实现方自己编过、跑过 Release 构建；Muse 真机验收：Release 包安装运行、核心流程回归通过、与 Debug 包差异有记录。
- **状态**：阻塞，2026-11-26。脚本与无签名归档已验证；签名 Release IPA 因免费团队不支持 iCloud 无法产出，真机验收延后至开通付费计划后（与第 1 件 Sandbox、第 5 件并入第二阶段）。验收记录 `docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-26-PLUS-RELEASE-PIECE-04-ACCEPTANCE.md`。

### 第 5 件：TestFlight/App Store 提交

- **目标**：把 Nastart 提交到 TestFlight 与 App Store。
- **范围**：App Store Connect 应用创建与元数据（名称、描述、截图、分类、关键词）；TestFlight 内部测试；App Store 审核提交；审核反馈处理。
- 当前 iOS 27.2 SDK 构建应纳入 iPhone Duo 商店截图。Apple 规定从 2027 年 4 月起，使用 iOS 27.1 或更新 SDK 的应用需提供该设备的截图。 [App Store Connect 截图规格](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)
- **前置**：苹果付费开发者计划（$99/年）须已开通；第 1–4 件须已验收。
- **不做**：改 App 代码（除非审核反馈要求）；定价与商品形态以外的商业决策。
- **验收**：TestFlight 可安装；App Store 审核通过（或反馈已处理）。
- **状态**：待开始（等付费计划）。

## 不做（整个 3 号都不做）

- 改 Plus 权益内容（5 项权益不变）。
- 改 App 核心功能（DSM、Jellyfin、Agent、同步、播放）。
- 自建支付（只走 StoreKit）。
- 自定义云后端、云中继、账号/计费系统（不在 V1 范围）。
