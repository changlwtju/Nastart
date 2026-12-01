# Gemini 交接：T02 TMDB API Key 原子替换与写入失败保护（A-P0-04 子项）

- **日期**：2026-12-01 07:56（Asia/Shanghai）
- **负责人**：Gemini
- **关联任务**：[全局审计修复任务书](../../../project/GLOBAL-AUDIT-REPAIR-PLAN-2026-12-01.md) `T02`（`A-P0-04` 的 TMDB 子项）
- **状态**：代码修改与隔离离线/模拟器编译测试通过，待 Codex 审查集成并由 Muse 按 `T02` 真机验收。未改动主工作区代码、共享进度/总账/交接文件、真机或 NAS。

## 基线与交付物

- **主工作区（未修改业务源码）**：`/Users/lagransun/workspace/Nastart`（基线 `HEAD` `aa35948e1dce39aa81308d89c8bcbe0e86ec5b46`，继承 `225` 条未提交及未跟踪路径）。
- **独立同源工作目录**：`/Users/lagransun/workspace/Nastart-Gemini-T02-20261201`（通过 APFS CoW 复制主工作区含全部未提交与未跟踪源码，并删除副本内 `NetworkMedia/.build` 使其独立解析本地 `../LibSMB2`）。
- **补丁路径（仓库外）**：`/Users/lagransun/Library/Application Support/Nastart/PrivateHandoff/2026-12-01-gemini-t02/t02-tmdb-credential-vault.patch`
  - 补丁 `SHA-256`：`933fde88888062b69b23108d626061b2a6389c933e8ada2c1144343c97fedf20`
  - 已在主工作区只读校验 `git apply --check` 通过（`0` 冲突，`git diff --check` 通过，**未直接应用到主工作区**）。

## 实际改动文件与哈希

1. [TMDBSettingsView.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TMDBSettingsView.swift)
   - 修改前 `SHA-256`：`eb85f2798535cfd9eb7f58823594e02a7a499b81dab28fe74b1de578428aa6d4`
   - 修改后 `SHA-256`：`5d04f4d393983e917aa34f0df889b4fc91757b9b587a869ffd3bddc717b44f74`
   - 改动内容：
     - 将 `TMDBCredentialVault` 移至 `#if os(iOS) || os(tvOS)` UI 条件编译之上（保留 `NetworkTMDBSettingsView`、`TMDBService.shared` 与 `TMDBPreference` 在 `#if os(iOS) || os(tvOS)` 内不变），抽出可注入的 `KeychainBackend`（默认 `.live` 对接 `SecItemCopyMatching` / `SecItemUpdate` / `SecItemAdd` / `SecItemDelete`）及带 `NSLock` 互斥的 `TMDBCredentialVault.Store`（对外保持 `TMDBCredentialVault.load()` / `save(_:)` / `remove()` 静态接口与行为兼容）。
     - 重写 `save(_:)` 保存路径，移除原有「先 `remove()` 删旧键再 `SecItemAdd`」逻辑：
       1. 先直接执行 `backend.update(query, updateAttributes)` 原地替换 `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` 与 `kSecValueData`；成功则立即返回，全过程不触发 `delete`。
       2. 仅当返回 `errSecItemNotFound`（首次保存尚无记录）时，才执行 `backend.add(attributes)` 新增。
       3. 若并发插入导致 `add` 返回 `errSecDuplicateItem`，回退重试一次 `backend.update`；任一非预期失败均抛出 `NetworkMediaError.localStore`，确保既有密钥保留不被删毁。
2. [TMDBMetadataTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/TMDBMetadataTests.swift)
   - 修改前 `SHA-256`：`776ce8f7d0bb29fb88f6c32f71690f0a51f926307aefcc2ccac5a5df1846a56b`
   - 修改后 `SHA-256`：`731b56b70baf0ea9df7c7e784c83b3f7842f0774b0d2e5f30512ea56ee495303`
   - 改动内容：新增 `InMemoryKeychainBox` 与 `TMDBCredentialVaultTests` 隔离测试套件，覆盖：
     - 首次保存虚拟 key（`errSecItemNotFound` -> `add` 成功、`deleteCalls == 0`、`load()` 返回新值）；
     - 成功替换虚拟 key（`update` 原地更新、`deleteCalls == 0`、`addCalls` 不增加、`load()` 更新为新 key）；
     - 替换写入失败（注入 `errSecInteractionNotAllowed` 及并发 `errSecDuplicateItem` + 重试失败）抛出 `NetworkMediaError.localStore` 且 `deleteCalls == 0`，旧 key 仍可通过 `load()` 读取；
     - 初始空白写入失败（抛出 `localStore` 且保持空库）及显式 `remove()` 删除后返回 `nil`；
     - `#if os(iOS) || os(tvOS)` 下提供 `.live` Keychain 端到端测试（当运行于无宿主 App entitlement 的纯 SPM `xctest` 运行器并检测到 `errSecMissingEntitlement` 时自动 `XCTSkipIf`）。

## 测试命令与结果

> 执行前检查：`pgrep -fl "xcodebuild|swift|clang"` 仅见外部已存在的 iPad WDA 进程（PID `54402`），无其他 Nastart 构建/测试任务运行；本次均在独立目录与独立 `-derivedDataPath` 执行，未触碰真机或共享构建槽。

1. **macOS SwiftPM 定向验证（最终改动后执行）**：
   - 命令：`swift test --package-path /Users/lagransun/workspace/Nastart-Gemini-T02-20261201/ios/Nastart/Packages/NetworkMedia --filter TMDB`
   - 结果：**通过（18 执行，0 跳过，0 失败）**：`TMDBCredentialVaultTests` **2/2 通过**、`TMDBMetadataTests` **16/16 通过**。
2. **iOS 模拟器 Xcode 定向构建与测试（最终改动后执行）**：
   - 命令：`cd /Users/lagransun/workspace/Nastart-Gemini-T02-20261201/ios/Nastart/Packages/NetworkMedia && xcodebuild test -scheme NetworkMedia -destination 'platform=iOS Simulator,name=iPhone 17e' -derivedDataPath /Users/lagransun/workspace/Nastart-Gemini-T02-20261201/.deriveddata-ios -parallel-testing-enabled NO -only-testing:NetworkMediaTests/TMDBCredentialVaultTests -only-testing:NetworkMediaTests/TMDBMetadataTests`
   - 结果：**`** TEST SUCCEEDED **`（19 执行，1 跳过，0 失败）**：验证 `#if os(iOS) || os(tvOS)` 下全文件 iOS 编译通过；`TMDBCredentialVaultTests` 2/2 隔离内存测试通过、`testLiveKeychainFirstSaveReplaceAndExplicitRemove` 因无宿主 App 的 SwiftPM 模拟器测试壳返回 `errSecMissingEntitlement` 按预期跳过（1 跳过）；`TMDBMetadataTests` 16/16 通过。
3. **macOS SwiftPM 全量离线回归（`XCTSkipIf` 一行测试微调前执行；微调后再跑全量时阻塞，见下）**：
   - 第一次全量回归：`swift test --package-path /Users/lagransun/workspace/Nastart-Gemini-T02-20261201/ios/Nastart/Packages/NetworkMedia --skip TransportIntegrationTests/testArtworkRealRedirectPermissionByteBoundsAndCancellation` -> **394 执行，6 跳过，0 失败**。
   - 补加 `XCTSkipIf` 后重跑全量时在 `TransportIntegrationTests/testCancellationStopsOwnedRequest` 挂起超过 22 秒被主动取消（未完成该次全量复跑；该用例与 `TMDBSettingsView.swift` 无代码改动关联）。

## 失败与未测项

1. **无宿主 iOS Keychain 实库写入未在纯 SwiftPM 测试壳运行**：纯 `NetworkMediaTests` 跑在无 `application-identifier` entitlement 的 `xctest` 进程中会返回 `errSecMissingEntitlement`（`-34018`），故 `testLiveKeychainFirstSaveReplaceAndExplicitRemove` 在独立 package 跑时跳过；真实 `SecItemUpdate` / `SecItemAdd` / `SecItemDelete` 需在主 App 宿主（`NastartTests` 或真机 `Nastart.app`）中实测。
2. **完整 iOS / tvOS App 工程全编、真机覆盖安装及 Muse 真机验收未执行**（按 T02 分工留由 Codex 集成后打包交 Muse 验收）。
3. **二次全量 `NetworkMediaTests` 回归因 `TransportIntegrationTests/testCancellationStopsOwnedRequest` 挂起未跑完**（`TMDBSettingsView.swift` 本身在两次回归间无任何代码改动）。
