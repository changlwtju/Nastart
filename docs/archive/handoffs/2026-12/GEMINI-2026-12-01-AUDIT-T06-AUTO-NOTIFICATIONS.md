# T06（自动检测与通知调度）交付与离线验证（2026-12-01）

- **执行方**：Gemini（接替本周额度耗尽的 Codex）
- **范围依据**：`docs/project/GLOBAL-AUDIT-REPAIR-PLAN-2026-12-01.md`（T06）与 `docs/project/GLOBAL-AUDIT-AND-OPEN-ITEMS-CHECKLIST-2026-12-01.md`（`A-P1-03`、`A-P1-05` 事项部分及 T05 真机遗留 `accessLocation` 标题小修）
- **基线状态**：在主工作区 `/Users/lagransun/workspace/Nastart` 最新源码（含 T01～T05 合入与 T05 真机通过包 `e5b520b5` 之后现状）上实施。未触碰真机与 NAS。

## 改动文件清单

1. `ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TaskAutomation.swift`
   - `TaskAutoInput.ServiceHealthIssue` 增加 `sharesDomainOutage: Bool = true`。
   - `TaskAutoDetectionEngine.reconcile`：
     - 外网域名不可达（`domainReachable == false`）或证书不可信（`certificateUntrusted == true`）时，同因服务失败不再按每项服务生成「服务不可达」，并将已被该同因覆盖的既存同类待处理服务告警一并合并收口，保留独立本地故障（`sharesDomainOutage == false`）。
     - 同一周期（含持续滚动告警如域名/Agent/存储/服务，以及证书有效截止日漂移 `< 3600s` 的同周期刷新）更新告警文案或紧急度时，保留用户已设置的 `nextReminderOverrideAt`（Snooze）；仅当证书过期周期实质切换（`>= 3600s`）时清零覆盖时间。
     - 剩余时间 `< 48h` 的自动证书提醒使用 `daysBefore = 0`，不计算过期提醒窗口。
2. `ios/Nastart/Nastart/Core/Stores/DSMClient.swift`
   - 新增 `DSMReachabilityProbeResult`（`.reachable` / `.certificateUntrusted` / `.unreachable`）、`DSMClient.isCertificateTrustError(_:targetURL:)` 及 `probeDSMEndpoint()`（`isDSMEndpoint()` 复用之），将系统证书不受信任、日期无效、未知根与 `CertificatePinStore` 指纹拒绝区分上浮并记录到 `CertificatePinStore.shared` 未信任状态集。
3. `ios/Nastart/Nastart/Core/Stores/AppStateStores.swift`
   - `CertificatePinStore` 增加 `noteUntrustedCertificate` / `clearUntrustedCertificate` / `hasUntrustedCertificate`，在 `acceptPresentedCertificate` 拒绝变更指纹与 `clearAll()` 时维护状态。
   - `AppDataStore.reload(from:persistSnapshot:)` 移除把服务重设为 `.unknown` 后立即以 `connectionStore: nil` 调用 `runTaskAutoDetection()` 的错误路径，确保未知状态数据不改现有事项。
   - `AppDataStore.runLiveAutoDetection(using:operations:now:)`：无已连接会话/Agent 或设备无网（`.offline`）时早退不跑；有 DSM 会话时先通过 `refreshDSM(session:useAgent:force:operations:)` 刷新并探活服务健康，仅在联网恢复、发生证书校验异常、主域名探测不可达或 Agent-only 连通时执行 `runTaskAutoDetection`，LAN 断连直接跳过不改动现有事项。
   - LAN 下补上 `primaryDomain` 探测（消除 `domainReachable == nil` 盲区）：经由 `DSMConnectionOperations.probeEndpoint` 实测 `primaryDomain`，正确汇报外网域名离线或外网证书不可信。
   - 移除 `runTaskAutoDetection` 中 `certificateUntrusted: false` 硬编码，汇总活动 DSM 会话与主域名的真实证书信任状态，并按服务实际生效端点计算 `sharesDomainOutage`。
   - `monitorConnectivity` 调整为先等待 `refreshServiceHealth()` 再按需触发 `runTaskAutoDetection`。
4. `ios/Nastart/Nastart/Core/Stores/LocalTaskStore.swift`
   - 修复 `ReminderNotificationScheduler`：真正持有并跟踪 `reconcileTask`（公开测试只读状态 `hasActiveReconcileTask`），引入单调递增的 `reconcileGeneration` 与按通知 ID 管理的 `taskGenerations`。
   - 新增 `makeOrReuseAuthorizationTask(using:requestsAuthorization:)` 统一协调 `schedule(..., requestsAuthorization:)` 与 `reconcile(..., requestsAuthorization:)` 的系统授权状态查询与弹窗请求，并在 `schedule` 内同步创建或复用授权任务，消除并发调用时的授权状态竞态。
   - 在每一次异步 `await`（包括 `authorizationTask`、`pendingIdentifiers` 与 `client.schedule`）前后核对取消标记与代次；若在调度途中被 `cancel` 或新任务覆盖，立即 `removePending` + `removeDelivered`，阻断取消后的迟到通知。
   - `setTestingClient(_:)` 时清理残留异步任务与状态以保持单测完全隔离。
5. `ios/Nastart/Nastart/Features/Tasks/TasksView.swift`
   - `#if DEBUG` 快速本地通知按钮文案显式标记为 `Debug · 测试本地通知（15 秒后送达）`，F1（0 天 60 秒试触与点击通知路由至「待处理」）与 F2（延后 1 天保持目标日）行为无回归。
   - `TaskDetailView` 移除与数据源脱节的 `@State private var isMuted`，改为直接通过 `currentTask` / `muteBinding` 读写 `AppDataStore`，保证列表、通知状态标签与开关实时一致；「下次提醒」行使用 `ReminderDateSelectionHelper.formattedReminderTimestamp(_:)` 展示精确到日内小时分钟（含秒级调试触发的秒数）的时间。
   - 在 `ReminderDateSelectionHelper` 抽入 `defaultCertificateSchedule` 与 `hasFutureReminder`：证书剩余 `< 48h` 时默认置 `daysBefore = 0` 并保障未来提醒有效（当天触发走 60 秒试触；24h~48h 走目标时间；`>= 48h` 时逆向校验至提前日仍严格晚于 `now`），不产出过期或禁用保存的提醒日。
6. `ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift`
   - 为「添加 NAS」表单的「内网 / 外网」分段 `Picker("connect.location", ...)` 补充可见文本标题 `"connect.location"` 及 `.accessibilityLabel(Text("connect.location"))` / `.accessibilityIdentifier("connect.accessLocation")`，补齐 T05 真机反馈的「访问位置」UI/AX 文案缺失。
7. 新增与更新测试：
   - `ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/TaskAutomationTests.swift`（新增 4 项，共 8 项）
   - `ios/Nastart/NastartTests/TaskNotificationTests.swift`（新增 4 项，覆盖未知状态/断连不动、LAN 域名盲区/证书不可信、`<48h` 证书、日内时间格式化、权限竞态合并、取消迟到通知阻断及 `.denied` 清理，共 10 项）

## 离线与模拟器测试结果

1. `cd /Users/lagransun/workspace/Nastart/ios/Nastart/Packages/NetworkMedia && swift test --filter TaskAutomationTests`
   - **8/8 通过，0 失败，0 跳过**：
     - `testReminderPolicyReconcilesSchedulingCancellationAndExpiry`
     - `testAutoDetectionRespectsTombstonesMuteAndResolution`
     - `testCrossDeviceTaskPayloadMergeEnforcesTombstonesAndCompletion`
     - `testPrimaryVolumeStorageSelectorMatchesAcrossMultiVolumeAndCacheEntries`
     - `testUnknownInputsLeaveExistingTasksUnchanged`
     - `testRemoteDomainOutageCoalescesSharedServiceFailuresIntoSingleAlert`
     - `testAutoDetectionPreservesSnoozeWithinCycleAndClearsOnNewCycle`
     - `testShortLivedCertificateUnder48HoursTriggersAndCoalescesUntrustedCert`
2. `xcodebuild -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -configuration Debug -destination 'platform=iOS Simulator,id=AA9731E7-B98F-4721-914C-7BFD0337FD33' CODE_SIGNING_ALLOWED=NO -parallel-testing-enabled NO -only-testing:NastartTests/TaskNotificationTests -only-testing:NastartTests/T05EndpointAndBrowserTests -only-testing:NastartTests/AgentContractAndLifecycleTests -only-testing:NastartTests/LaunchpadAgentHealthTests -only-testing:NastartTests/NonPlaybackPolicyTests test`
   - `TEST SUCCEEDED`：**227 项执行，1 项既跳过，0 失败**：
     - `TaskNotificationTests`：**10/10 通过**（含 F1 `testQuickDebugNotificationSchedulesWithinIntervalTriggerAndOpensTasksTab`、F2 `testSnoozeOneDayKeepsTargetDateAndAdvancesNextReminderByOneDay` 与新增 4 项 T06 测试）
     - `AgentContractAndLifecycleTests`：**5/5 通过**
     - `LaunchpadAgentHealthTests`：**8/8 通过**
     - `T05EndpointAndBrowserTests`：**5/5 通过**
     - `NonPlaybackPolicyTests`：**199 项执行，1 项既跳过（`testDeviceEnvironmentPublicEndpoints`，条件需显式配置真实设备端点），0 失败**

## 未测项与后续（交 Muse 真机）

- 真机签名打包、保留数据覆装（iPhone 13 / iPad A16 / 授权窗口 iPhone 18）。
- B-03 / B-05 实机手测：日历自动收起、0 天 60 秒真实通知弹出、冷/热态点击通知路由跳转、15 秒 Debug 入口实弹、详情页静音实时同步与具体时间展示、延后 1 天、以及「添加 NAS → 访问位置」标题与 AX 标签复核。
