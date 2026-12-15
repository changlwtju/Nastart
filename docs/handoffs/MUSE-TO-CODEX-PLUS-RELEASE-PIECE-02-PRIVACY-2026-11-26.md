# 交接：3 号大目标第 2 件 — 隐私清单与数据处理

- 大目标：3 号 Plus 与发布；拆分 `docs/project/PLUS-RELEASE-BREAKDOWN.md`
- 日期：2026-11-26
- 状态：待 Codex 实现

## 1. 背景（一句话）

App 上架需要隐私合规材料；这件补齐 App 内的隐私清单与隐私页链接，让 App 内外口径一致。

## 2. 改哪些文件（精确到文件）

- 新增 `ios/Nastart/Nastart/PrivacyInfo.xcprivacy`：隐私清单，按 App 实际数据实践写；加入 App target（project.pbxproj 中注册为资源）。
- `ios/Nastart/Nastart/Core/Design/AppTheme.swift`：App 内「隐私与安全」页（`NastartPrivacyDataRows`，约第 474 行起）增加指向官网隐私页的链接（自定义域名 `https://nastart.lagransun.cn/privacy.html`），用系统浏览器打开。
- `ios/Nastart/Nastart/Info.plist`：仅在能收窄时才改 `NSAllowsArbitraryLoads`；如不能收窄，写清原因（哪类连接必须允许任意加载），不硬改。
- 如需新增本地化文案，改 `ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings` 与 `en.lproj/Localizable.strings`（仅加隐私链接相关文案）。

## 3. 做到什么（数据模型、行为、边界）

- **隐私清单内容（须与事实一致）**：App 不收集用户数据、不做追踪、无第三方分析/广告 SDK、无 IDFA、无 AppTrackingTransparency。清单中 `NSPrivacyCollectedDataTypes` 为空；`NSPrivacyTracking` 为 false；`NSPrivacyAccessedAPITypes` 按实际使用的 API 填写（只写实际用到的，如 UserDefaults、文件时间戳等；不写没用到的）；`NSPrivacyTrackingDomains` 为空。
- **App 内隐私页链接**：在「隐私与安全」页内可见、可点，点开系统浏览器到 `https://nastart.lagransun.cn/privacy.html`；离线时点链接不 crash（可提示无网络）。
- **NSAllowsArbitraryLoads**：核查 App 内实际网络连接（NAS 局域网 http、Jellyfin、Agent 自签 https、TMDB），判断 `NSAllowsArbitraryLoads` 是否可收窄为按域例外（`NSExceptionDomains`）；能收窄就收窄，不能收窄就写清原因并保持原样，不为改而改。
- **口径一致**：隐私清单、App 内隐私页、官网隐私页（9-2 已验收）三处说法一致，均以「不收集、无追踪、凭据只存本机钥匙串」为准。

## 4. 不做什么（明确排除，避免漫延）

- 不做 App Store Connect 隐私问卷（须进 App Store Connect，待开通付费计划后做）。
- 不改数据收集行为（App 本身不收集，不新增收集；不加分析/广告 SDK）。
- 不改官网隐私页正文（9-2 已验收）。
- 不改 Plus、StoreKit、CloudKit、Agent、播放、DSM 等其他功能。

## 5. 测试与验收（实现方自己跑过再交回）

- 实现方须自己编过（Debug 与 Release 均能编过），并确认：隐私清单文件已进 App 包（archive 后检查包内含 `PrivacyInfo.xcprivacy`）；App 内隐私页链接可点且打开正确地址；`NSAllowsArbitraryLoads` 的处理有书面结论（收窄或保持原样及原因）。
- 交回时附：改动文件清单、隐私清单内容说明、`NSAllowsArbitraryLoads` 结论。
- Muse 真机验收标准：隐私清单与官网隐私页口径一致、App 内隐私页链接可达、Release 包无新增数据收集、App 正常启动与核心流程不受影响。

## 6. 给 Codex 的转交指令（可直接转发）

> Nastart 3 号大目标第 2 件：隐私清单与数据处理。背景：App 上架需要隐私合规材料，补齐 App 内的隐私清单与隐私页链接。
>
> 任务：新增 `ios/Nastart/Nastart/PrivacyInfo.xcprivacy`（App 不收集数据、不追踪、无第三方分析/广告、无 IDFA；按实际使用的 API 填写访问类型）；App 内「隐私与安全」页加官网隐私页链接（`https://nastart.lagransun.cn/privacy.html`，系统浏览器打开）；核查 `Info.plist` 的 `NSAllowsArbitraryLoads`，能收窄为按域例外就收窄，不能就写清原因保持原样。
>
> 约束：不做 App Store Connect 隐私问卷（待开通付费计划后做）；不改数据收集行为；不改官网隐私页正文；不碰 Plus、StoreKit、CloudKit、Agent、播放、DSM。实现方必须自己编过（Debug 与 Release）并确认隐私清单已进 App 包再交回。
