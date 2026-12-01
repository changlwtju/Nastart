# 3 号大目标第 2 件验收记录：隐私清单与数据处理

- 日期：2026-11-26 20:25–20:40
- 工作区：`/Users/lagransun/workspace/Nastart`（main/2f83dfb2 加第 1 件与本件改动，未提交）
- 交接：`docs/handoffs/MUSE-TO-CODEX-PLUS-RELEASE-PIECE-02-PRIVACY-2026-11-26.md`
- Codex 交回：`docs/archive/handoffs/2026-11/CODEX-2026-11-26-PLUS-RELEASE-PIECE-02-PRIVACY.md`
- 结论：**验收通过**

## 核对

- 工作区 6 文件逐一与 `privacy-source.sha256` 比对**全部一致**：`project.pbxproj`、`AppTheme.swift`、`MineView.swift`、`en.lproj/Localizable.strings`、`zh-Hans.lproj/Localizable.strings`、`PrivacyInfo.xcprivacy`。
- 补丁 `~/Library/Logs/Nastart-Privacy-EtFMaa/nastart-privacy.patch`（7218 字节）只含本件 6 个产品文件，适用于已有第 1 件改动的源码。
- `PrivacyInfo.xcprivacy`（源码）：`NSPrivacyTracking` false、`NSPrivacyTrackingDomains` 空、`NSPrivacyCollectedDataTypes` 空；API 三类：UserDefaults `CA92.1`、FileTimestamp `C617.1`、SystemBootTime `35F9.1`。`plutil -lint` OK。
- `NSAllowsArbitraryLoads` 保持 `true`，Codex 已书面说明原因（DSM/Jellyfin/WebDAV 用用户填写或设备发现的地址，含局域网 IP、主机名、自定义完整域名，构建时无法枚举；`NSExceptionDomains` 无法覆盖，`NSAllowsLocalNetworking` 也覆盖不了用户填写的完整 HTTP 域名）。与交接「能收窄就收窄，不能就写清原因」一致，接受保持原样。

## 签名包（Muse 自建，GUI Terminal + Xcode 26.6）

- 构建：`-workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -configuration Debug -destination generic/platform=iOS`，`-allowProvisioningUpdates`，离线依赖用 StoreKit 证据目录 `SourcePackages`。`BUILD SUCCEEDED`。
- 主程序 SHA-256：`94d71c6bc567dce8f1e9dc8ae3f26f1eff982f3b7644b0c1d1e1a802eb2a2d3a`
- codesign 有效，Team `5436TB5498`，Identifier `com.changliwen.nastart`；描述文件 `iOS Team Provisioning Profile: com.changliwen.nastart`，到期 2026-12-02T02:15:16Z（北京时间 2026-12-02 10:15，与 11-25 续签一致）。
- 包内清单：`Debug-iphoneos/Nastart.app/PrivacyInfo.xcprivacy`，SHA-256 `179da3a1bcd19580aacbfa5e847f08ae35074f024b28d189e394d451feb7455b`，与源码逐字节一致；`plutil -lint` OK，`plutil -p` 输出与源码一致。
- 证据目录：`~/Library/Logs/Nastart-Privacy-Acceptance-20261126/`（构建日志 `signed-build.log`、DerivedData）。

## 真机验收（iPhone 13，iOS 16.3.1，UDID 00008110-001E543122E0401E）

- 保留数据覆盖安装：`ios-deploy`，`InstallComplete`，未清数据。
- 正常启动：App 前台启动，启动台正常显示。
- 既有连接完整：DS918+ 在线、NAS 状态正常；下拉刷新后「Agent 已连接」，CPU 7%、内存 22%、硬盘 3%（NAS Agent 真实数据）；DSM、Homepage、Jellyfin 均在线。数据保留得到证实。
- 隐私政策跳转：我的 → 隐私与安全 → 隐私政策，实点后 Safari 打开，地址栏显示锁图标 `nastart.lagransun.cn`（HTTPS 安全），页面标题「隐私政策 · Nastart」，正文「适用于 iPhone、iPad 和 Apple TV 上的 Nastart App。」，生效日期 2026-11-26，与官网隐私页一致。点左上角返回，回到 App 的隐私与安全页，链接仍可见。
- Codex 模拟器实点结论（iPhone 17e、iOS 27.0）与真机一致，不再重复。

## 过程观察（已解决 / 如实记录）

- **首次启动「Agent 数据已过期」横幅**：覆盖安装后首次冷启动，启动台顶部显示「Agent 数据已过期，最近一次确认的 Agent 快照已超过 15 分钟」。原因是保留的数据里上次快照时间戳已超过 15 分钟（重装前后的时间差），不是新包的问题。下拉刷新一次后横幅消失，改为「✓ Agent 已连接」，且 NAS Agent `/healthz` 直测 200（版本 0.4.0）。第 4 件验收时已有同类观察（冷启动才翻状态），属已知产品行为，不作 bug 断言。
- **scp 传大图截断**：1170×2532 的原图经 scp 传到 VM 时被截断（664664 字节只传到 522240，文件损坏无法解码）。改用 `sips -Z 585` 缩小后再传，完整可用。以后传 WDA 截图先缩小，或直接以小图为准。

## 遗留（Codex 交回时标出，不挡本件验收）

- 诊断导出可能含 `uptimeMs` 与 `authenticationObservedMonoMs` 原值，是否满足 Apple 对系统启动时间原值外发的显著展示与主动提交条件，仍需单独核对（上架前）。
- 内嵌 MobileVLCKit 3.7.3 在 `FileOpen`/`FileControl` 调 `fstatfs`，主 App 未据此填磁盘容量用途；属 SDK 侧独立复核项。
- 可选 TMDB 刮削会向 TMDB HTTPS 发片名查询，官网隐私页正文未单列该查询，接收方留存范围尚未核实；App Store Connect 隐私问卷在付费计划开通后另行处理。
- 以上三项记入第 3 件（第三方许可）或开通付费计划后的问卷环节，不影响本件通过。
