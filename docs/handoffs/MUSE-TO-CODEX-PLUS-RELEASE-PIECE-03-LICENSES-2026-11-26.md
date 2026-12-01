# 交接：3 号大目标第 3 件 — 第三方许可与致谢

- 大目标：3 号 Plus 与发布；拆分 `docs/project/PLUS-RELEASE-BREAKDOWN.md`
- 日期：2026-11-26
- 状态：待 Codex 实现

## 1. 背景（一句话）

上架前须确认全部第三方依赖的许可证合规，并在 App 内可查；其中 KSPlayer 的许可证说法不一致，须先定结论。

## 2. 先解决 KSPlayer 许可证不一致（首要任务，书面结论）

- 现状（Muse 已核实，Codex 复核确认）：
  - `ios/Nastart/Packages/KSPlayer/LICENSE` 全文为 **GPL v3**。
  - `ios/Nastart/Packages/KSPlayer/README.md` 的 License 一节写明：**KSPlayer 默认为 GPL 许可证（要求开源自己的项目代码）**，另有付费的 LGPL 版本（联系作者）。
  - `ios/Nastart/Packages/KSPlayer/KSPlayer.podspec` 与 `DisplayCriteria.podspec` 均声明 `s.license = 'MIT'`。
- 任务：确认实际许可证（以 LICENSE 文件与 README 为准，podspec 的 MIT 声明与前两者冲突），并写出书面结论，说明：
  - KSPlayer 的实际许可证是 GPL v3（还是另有依据）；
  - GPL 对本 App 的含义：按 KSPlayer README，默认 GPL 要求开源自己的项目代码；记录这一义务对上架的影响（App Store 分发与源码提供义务），不替用户做决定，只摆事实与选项（如：接受 GPL 义务、购买作者的 LGPL 付费版本、替换依赖——替换不在本件范围，只列为选项）。
  - podspec 的 MIT 声明是否应修正（只记录结论，不擅自改上游文件；本地包的 podspec 是否改，由结论决定并在交回时说明）。
- 同法核查 FFmpegKit：`README.md` 写明因默认含 libsmbclient 且编译 FFmpeg/mpv 时开启 GPL，**FFmpegKit 用 GPL 许可证**，另有付费 LGPL 版本；`LICENSE` 文件全文 GPL v3。确认并记录结论。
- MobileVLCKit：`ios/Nastart/Pods/MobileVLCKit/COPYING.txt` 为 **LGPL v2.1**。确认并记录。

## 3. 全量依赖审计（名称、版本、许可证）

- 覆盖：SPM 全部 pins（`ios/Nastart/Nastart.xcworkspace/xcshareddata/swiftpm/Package.resolved`：ffmpegkit 6.1.4、get 2.2.1、jellyfin-sdk-swift 2.1.0、swift-asn1、swift-atomics、swift-collections、swift-crypto、swift-nio、swift-nio-ssh、swift-nio-transport-services、swift-system，及本地包 LibSMB2、UDFRead、KSPlayer、DisplayCriteria）、CocoaPods（`ios/Nastart/Podfile.lock`：MobileVLCKit 3.7.3，唯一 pod）、本地 SPM 包。
- 每个依赖逐项记录：名称、版本、许可证（以依赖自带的 LICENSE 文件为准）、来源路径。
- 传递依赖一并列出（如 FFmpegKit 依赖的 FFmpeg 各库，按其 LICENSE 计）。
- 另附一项（第 2 件遗留）：内嵌 MobileVLCKit 3.7.3 在 `FileOpen`/`FileControl` 调 `fstatfs`；主 App 没有据此填写磁盘容量用途。复核确认：这是 SDK 内部行为，主 App 的隐私清单不因此改填磁盘容量用途；如需在致谢或隐私说明里提及，写清结论。

## 4. App 内新增致谢页

- 入口：Settings 或「我的」页（与现有「隐私与安全」页并列，入口文案中英文均有）。
- 内容：逐项展示各依赖的名称、版本、许可证（与第 3 节审计结论一致）；CocoaPods 生成的致谢内容纳入展示（源文件 `ios/Nastart/Pods/Target Support Files/Pods-Nastart/Pods-Nastart-acknowledgements.plist` 与 `.markdown`，只含 MobileVLCKit，以实际文件为准）。
- 致谢页离线可用（内容内置，不依赖网络）。
- 如需新增本地化文案，改 `ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings` 与 `en.lproj/Localizable.strings`（仅加致谢相关文案）。

## 5. 不做什么（明确排除，避免漫延）

- 不换依赖（不替换 MobileVLCKit/KSPlayer/FFmpegKit）；不改依赖版本。
- 不替用户决定 GPL 义务的取舍（接受 GPL、买 LGPL 付费版、替换依赖由用户定）；本件只确认许可证、记录结论、做致谢页。
- 不改隐私清单（第 2 件已验收）、不改官网隐私页正文、不改 Plus/StoreKit/CloudKit/Agent/播放/DSM。

## 6. 测试与验收（实现方自己跑过再交回）

- 实现方须自己编过（Debug 与 Release 均能编过），并确认：致谢页可达、内容与审计结论一致、离线可看。
- 交回时附：依赖审计清单（名称/版本/许可证/来源路径）、KSPlayer 与 FFmpegKit 的许可证书面结论（含 GPL 含义与选项）、改动文件清单。
- Muse 真机验收标准：致谢页可达、内容与实际依赖一致、KSPlayer 许可证结论有书面记录。

## 7. 给 Codex 的转交指令（可直接转发）

> Nastart 3 号大目标第 3 件：第三方许可与致谢。背景：上架前须确认全部第三方依赖的许可证合规，并在 App 内可查。
>
> 任务：(1) 先解决 KSPlayer 许可证不一致：LICENSE 文件是 GPL v3、README 写明默认 GPL（要求开源自己的项目代码）、两个 podspec 却声明 MIT——确认实际许可证并写书面结论，说明 GPL 对本 App 的含义与选项（接受 GPL 义务、买作者的 LGPL 付费版、替换依赖，只摆事实不替用户决定）。同法确认 FFmpegKit（README 与 LICENSE 均为 GPL，另有付费 LGPL 版）与 MobileVLCKit（COPYING.txt 为 LGPL v2.1）。(2) 全量审计 SPM、CocoaPods、本地包的每个依赖（名称/版本/许可证/来源路径），含传递依赖；另复核 MobileVLCKit 调 fstatfs 一事（SDK 内部行为，主 App 不因此改填磁盘容量用途）。(3) App 内新增致谢页（Settings 或「我的」页入口，中英文），逐项展示名称、版本、许可证，纳入 CocoaPods 生成的致谢内容，离线可用。
>
> 约束：不换依赖、不改依赖版本；不替用户决定 GPL 取舍；不改隐私清单、官网隐私页、Plus/StoreKit/CloudKit/Agent/播放/DSM。实现方必须自己编过（Debug 与 Release）并确认致谢页可达再交回。
