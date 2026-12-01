# 交接：3 号大目标第 4 件 — Release 构建与正式验证

- 大目标：3 号 Plus 与发布；拆分 `docs/project/PLUS-RELEASE-BREAKDOWN.md`
- 日期：2026-11-26
- 状态：待 Codex 实现

## 1. 背景（一句话）

此前验收用的都是 Debug 包（第 1–3 件）；上架前须建立可重复的 Release 构建流程，并对正式 Release 包做完整验证。

## 2. 现状（Muse 已核实，Codex 复核确认）

- 版本：`MARKETING_VERSION = 0.1.0`，`CURRENT_PROJECT_VERSION = 1`（`project.pbxproj`）。
- Scheme：Test/Launch=Debug、Profile/Archive=Release（共用一个 scheme）。
- Entitlements：Release 用 `Nastart/Nastart.entitlements`（仅 CloudKit：容器 `iCloud.com.changliwen.nastart`、CloudKit 服务、ubiquity-kvstore）；Debug 用 `Nastart/Nastart.Debug.entitlements`（空）。
- 无 Release 专用脚本、无 exportOptions.plist、无 fastlane、无 App Store Connect 配置。
- 仍为免费团队（未开通付费开发者计划）：Release 构建与导出用开发签名（development），不做 App Store 分发；生产 CloudKit 容器须付费计划，暂不建。

## 3. 任务一：Release archive/export 流程（脚本化、可重复）

- 新增 `exportOptions.plist`（method 为 development，配当前免费团队签名；不写 App Store 相关配置）。
- 新增一键脚本（建议 `scripts/release_build.sh`）：`xcodebuild archive`（Release）→ `xcodebuild -exportArchive` 导出 `.ipa`，输出路径与日志固定，失败即退出并留日志。
- 脚本须离线可用（沿用已有离线依赖方式，不重新拉取 SwiftPM 包）。
- 定版本号与 build 号规则并写入脚本注释与交回说明：当前 0.1.0/1；每次 Release 构建 build 号如何递增、版本号何时升，写清规则（不要只改一次数字）。

## 4. 任务二：正式 Release 包验证（实现方自己跑过再交回）

- Release 包须自己编过（archive + export 全程通过），并确认：
  - **版本号与 build 号**：包内 Info 与规则一致。
  - **Release 下 CloudKit 容器**：实测 Release 包里同步功能的行为（免费团队下生产容器未建，同步是走开发容器、报错还是关闭——只记录实测行为，不绕开、不假装可用；生产容器待付费计划开通后建）。
  - **Plus 门控按真实状态**：Release 下 `#if DEBUG` 的假 Plus 不可用，须确认用户为免费状态、五项门控关闭，且购买入口显示真实商品信息（不触发购买、不连 Sandbox，Sandbox 验收在第 1 件遗留里、待付费计划开通后做）。
  - **启动与核心流程回归**：Release 包冷启动正常；DSM 连接、Jellyfin 播放入口、Agent 健康状态、同步页，四项与 Debug 包同一标准复核一遍。
  - **Release 与 Debug 行为差异清单**：逐项列出实测到的差异（性能、日志、门控、同步、其他），没有差异就写"无差异"，不要编。

## 5. 不做什么（明确排除，避免漫延）

- 不改版本号规则以外的产品行为；不改 Plus/StoreKit/CloudKit/Agent/播放/DSM 代码。
- 不做 TestFlight/App Store 提交（第 5 件）；不建生产 CloudKit 容器；不建 App Store Connect 商品；不碰第 1 件的 Sandbox 验收（待付费计划开通后）。
- 不引入 fastlane 或其他新构建工具（只用 xcodebuild + 脚本）。

## 6. 测试与验收（实现方自己跑过再交回）

- 实现方须自己编过 Release archive + export 全程，并跑过第 4 节的验证项再交回。
- 交回时附：脚本与 exportOptions 说明、版本号规则、Release 包二进制 SHA-256、CloudKit 实测行为、Plus 门控实测结果、核心流程回归结果、Release 与 Debug 差异清单。
- Muse 真机验收标准：Release 包安装运行、核心流程回归通过、与 Debug 包差异有记录。

## 7. 给 Codex 的转交指令（可直接转发）

> Nastart 3 号大目标第 4 件：Release 构建与正式验证。背景：此前验收用的都是 Debug 包，上架前须建立可重复的 Release 构建流程并对正式 Release 包做完整验证。
>
> 任务：(1) 新增 exportOptions.plist（method 为 development，配当前免费团队签名）与一键脚本（建议 scripts/release_build.sh）：xcodebuild archive（Release）→ xcodebuild -exportArchive 导出 .ipa，输出与日志固定，失败即退出；脚本离线可用。定版本号与 build 号规则（当前 0.1.0/1），写清递增规则。(2) 自己编过 Release archive + export 全程并验证：版本号与 build 号与规则一致；Release 下 CloudKit 容器的实测行为（免费团队下生产容器未建，同步是走开发容器、报错还是关闭，只记录实测）；Plus 门控按真实状态（Release 下 DEBUG 假 Plus 不可用，确认免费状态、五项门控关闭，购买入口显示真实商品信息，不触发购买、不连 Sandbox）；冷启动与 DSM、Jellyfin、Agent、同步四项核心流程回归；逐项列出 Release 与 Debug 的行为差异清单（无差异就写无差异）。
>
> 约束：不改版本号规则以外的产品行为；不做 TestFlight/App Store 提交、不建生产 CloudKit 容器、不建 App Store Connect 商品、不碰第 1 件的 Sandbox 验收；不引入 fastlane 或其他新构建工具。实现方必须自己编过 Release 全程并跑过验证再交回。
