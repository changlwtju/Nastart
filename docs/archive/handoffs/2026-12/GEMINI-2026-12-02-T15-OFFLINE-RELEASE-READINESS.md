# Gemini T15 / C-P1-06 离线 Release 校验与配置收敛报告

- **完成时间**: 2026-12-02 17:04 CST
- **任务来源**: [全局修复任务书](../../../project/GLOBAL-AUDIT-REPAIR-PLAN-2026-12-01.md) `T15`（`B-06`、`C-P1-06` 无签名归档与离线配置核对部分）与 [Plus 与发布拆分](../../../project/PLUS-RELEASE-BREAKDOWN.md)

## 一、本批发现并修复的配置偏差（9 个文件）

1. **tvOS CloudKit 容器与 Release 开关修复（`C-P1-06`）**：
   - [TVCloudSyncStore.swift](../../../../tvos/NastartTV/Sources/TVCloudSyncStore.swift)：此前 `#if NASTART_TV_ICLOUD` 分支调用 `CKContainer.default().privateCloudDatabase`，会映射到 tvOS bundle ID 对应容器（`iCloud.com.changliwen.nastart.tv`）而非共享的 iOS 容器。现已新增 `static let containerIdentifier = "iCloud.com.changliwen.nastart"` 并改用 `CKContainer(identifier: Self.containerIdentifier).privateCloudDatabase`。
   - [NastartTV.entitlements](../../../../tvos/NastartTV/NastartTV.entitlements) 与 [NastartTV.Debug.entitlements](../../../../tvos/NastartTV/NastartTV.Debug.entitlements)：按 iOS 模式将 Debug（空字典、保留个人免费团队可读真机签名）与 Release（`iCloud.com.changliwen.nastart`、`CloudKit`、`$(TeamIdentifierPrefix)com.changliwen.nastart`）明确分离。
   - [NastartTV project.pbxproj](../../../../tvos/NastartTV/NastartTV.xcodeproj/project.pbxproj)：仅对 `NastartTV` App target 接入 `CODE_SIGN_ENTITLEMENTS`（Debug 指向 `NastartTV.Debug.entitlements`，Release 指向 `NastartTV.entitlements` 并在 `Release` `SWIFT_ACTIVE_COMPILATION_CONDITIONS` 启用 `NASTART_TV_ICLOUD`；测试与 UITest target 保持无 CloudKit 权限）。
   - [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)：`NastartPlusOverview` 中“此电视暂未提供 iCloud 同步”文案收窄为 `#if os(tvOS) && !NASTART_TV_ICLOUD`，使开启 `NASTART_TV_ICLOUD` 的 Release 构建与实际能力一致。
   - [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：补充断言 `TVCloudSyncStore.containerIdentifier == "iCloud.com.changliwen.nastart"`。
2. **tvOS Privacy Manifest 与 Info.plist 合规补齐**：
   - 新增 [tvOS PrivacyInfo.xcprivacy](../../../../tvos/NastartTV/PrivacyInfo.xcprivacy)（对齐 [iOS PrivacyInfo.xcprivacy](../../../../ios/Nastart/Nastart/PrivacyInfo.xcprivacy)：声明 `NSPrivacyTracking=false`、空收集清单及 `UserDefaults (CA92.1)` / `FileTimestamp (C617.1)` / `SystemBootTime (35F9.1)`）并打入 `NastartTV` `PBXResourcesBuildPhase`。
   - [tvOS Info.plist](../../../../tvos/NastartTV/Info.plist)：补齐双语 `NSLocalNetworkUsageDescription` 与 `NSBonjourServices`（`_https._tcp.`、`_http._tcp.`、`_smb._tcp.`、`_nastart-agent._tcp`），与 [iOS Info.plist](../../../../ios/Nastart/Nastart/Info.plist) 对齐。

## 二、离线 Release 归档、商品与配置文件核对清单

| 检查项 | iOS (`com.changliwen.nastart`) | tvOS (`com.changliwen.nastart.tv`) | 结论 |
|---|---|---|---|
| **营销/构建版本** | `0.1.0` / `1`（Debug/Release 一致） | `0.1.0` / `1`（Debug/Release 一致） | 一致通过 |
| **StoreKit 商品 ID** | [Nastart.storekit](../../../../ios/Nastart/Nastart/Nastart.storekit) 与 `PlusStore.Plan` 均为 `com.changliwen.nastart.plus.monthly` / `.yearly` | `TVPlusView` 复用共享 `NastartPlusOverview`（付费计划前暂不支持 TV 购买） | 离线对齐 |
| **iCloud 容器 ID** | `iCloud.com.changliwen.nastart` | `iCloud.com.changliwen.nastart`（`TVCloudSyncStore.containerIdentifier` + `NastartTV.entitlements`） | 已修统一 |
| **Release 调试剥离** | `strings` 检无 `debug.nastart.plusOverride` / `debugPlusOverride`（`IOS_DEBUG_STRIPPED_OK`） | `strings` 检无 `debug.nastart.plusOverride` / `debugPlusOverride`（`TV_DEBUG_STRIPPED_OK`） | 通过 |
| **Privacy Manifest** | 包内含 `PrivacyInfo.xcprivacy` | 包内含 `PrivacyInfo.xcprivacy` | 通过 |
| **Plist / Schema Lint** | `plutil -lint` 5 份全 `OK` | `plutil -lint` 5 份（含 `project.pbxproj`）全 `OK` | 通过 |
| **无签名 Release Archive** | `IOS_ARCHIVE_OK` | `TVOS_ARCHIVE_OK`（含 `NASTART_TV_ICLOUD`） | 编译通过 |

### 编译器与 SDK 警告汇总（已记录，待后续可选清理）
- **Swift 6 并发准备警告（非阻断错误）**：`KSPlayer` 包全局静态配置（`#MutableGlobalVariable`、`MEPlayerItem` `Sendable` 警告）、部分 `completion` / `avControls` / `ksControls` 闭包捕获 `Sendable` / `ImplicitStrongCapture` 提示。
- **既有声明废弃警告**：`AVAsset.mediaSelectionGroup(forMediaCharacteristic:)`（iOS/tvOS 16+ 建议 `loadMediaSelectionGroup(for:)`）、tvOS 中 `MPVolumeViewWirelessRouteActiveDidChange` / `isWirelessRouteActive`（KSPlayer/legacy 音频路径）。

## 三、全量自动化单测结果（最新提交前最终实跑）

- **iOS 全量单测**（`iPhone 17e` 模拟器，包含全部 `PlaybackNextCoreTests`）：`NastartTests` **执行 `871` 项、跳过 `2` 项既定测试、`0` 失败**（其中 `PlaybackNextCoreTests` `505` 项/跳过 `1`/`0` 失败，`NonPlaybackPolicyTests` `201` 项/跳过 `1`/`0` 失败）。
- **tvOS 全量单测**（临时 `tvOS 27.2` 模拟器）：`NastartTVTests` **执行 `83` 项、`0` 失败**，临时模拟器已销毁（`NO_TEMP_SIM`）。

## 四、剩余受外部条件阻塞项（`T15` / `B-06` 正式执行前提）

1. **Apple 付费开发者计划（`$99/年`）未开通前无法执行**：带 CloudKit entitlements 的正式签名 Release IPA（`scripts/release_build.sh`）、真机 iOS/tvOS 跨端生产 CloudKit 同步、App Store Connect 建商品与真机 Sandbox 购买/恢复/到期、以及第三方 GPL v3 / LGPL v2.1 商业分发法律决策与 TestFlight/App Store 提交。
2. **真机待补窗口**：`iPhone 13`（当前未解锁配对）待补 Wave 3B 包验收；`iPhone 18 Pro Max`（外出未动）待归位后联调 `T05` 外网域端口回退与双端一致收敛。
