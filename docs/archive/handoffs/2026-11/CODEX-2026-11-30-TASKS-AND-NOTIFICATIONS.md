# Codex 交接：第 6 号大目标「事项与通知」跨端闭环（2026-11-30）

## 1. 背景与目标

围绕 `BIG-TARGETS-ROADMAP.md` 第 6 号大目标（**实际通知送达、授权/取消/过期、自动检测和跨端规则**），打通 `NetworkMedia` 共享规则引擎、iOS / iPadOS 本地通知全生命周期管理、自动巡检触发以及 Apple TV `CloudSyncRecord.tasks` 双向同步与状态检查。

## 2. 核心实现与修改文件

### 2.1 `NetworkMedia` 共享规则、自动检测与跨端载荷
- 新增 [TaskAutomation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TaskAutomation.swift)：
  - 通知授权与生命周期策略：`TaskAuthorizationState`、`TaskReminderLifecycleStatus`（`.authorizationMissing` / `.muted` / `.completed` / `.expired` / `.scheduled`）、`TaskNotificationCandidate`、`TaskNotificationReconcilePlan` 与 `TaskReminderPolicy`（含提前提醒窗 `daysBefore` 裁剪、静音/完成/过期取消集合计算、按生命周期优先级排序）。
  - 自动检测引擎：`TaskAutoKind`、`TaskAutoInput`、`TaskAutoRuleConfig`、`TaskAutoSnapshotRecord`、`TaskAutoDetectionResult` 与 `TaskAutoDetectionEngine`，覆盖 TLS 证书即将到期/不可信、域名不可达、NAS Agent 离线、存储占用 `>= 85%` 警告与 `>= 95%` 紧急、以及服务离线检测；通过小写规范化 SHA-256 `stableID(forAutoKey:)` 生成确定性标识，尊重 30 天删除 tombstone 与用户静音/完成状态，并在恢复健康后自动归入历史记录。
  - 跨端工作区同步模型：`SyncedTaskTombstone` 与 `SyncedTaskWorkspacePayload`（统一完成状态、静音标志、删除墓碑及远端冲突合并）。
- 新增 [TaskAutomationTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/TaskAutomationTests.swift)（3 项单测）。

### 2.2 iOS / iPadOS 通知送达、自动巡检与界面控制
- 重构 [LocalTaskStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/LocalTaskStore.swift)：
  - 引入 `TaskNotificationCenterClient` 与 `SystemTaskNotificationCenterClient`，重构 `ReminderNotificationScheduler`：统一同步授权状态、在静音/完成/过期/删除时同时清理 `pending` 与 `delivered` 通知、在 `<= 120s` 临近窗内改用秒级 `UNTimeIntervalNotificationTrigger`、并在 XCTest 环境下跳过系统 `UNUserNotificationCenter.current()` 以免宿主阻塞，支持 `setTestingClient` 注入。
  - 在 `StoredTaskLists`（`tasks.localState.v1`）持久化 `notifiedCycles` 与任务映射。
- 更新 [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)：
  - `AppDataStore` 新增 `notificationAuthorization`、`lastAutoDetectionAt`、`notifiedTaskCycles`、`snoozeTask(_:days:now:)`、`runTaskAutoDetection(connectionStore:now:)`（并在 `DSMDataSnapshot` 刷新且非离线夹具时自动巡检）、`refreshNotificationAuthorization()`、`requestNotificationAuthorization()` 与 `reconcileReminders(requestsAuthorization:now:)`，并同步更新 `applyCloudSyncTasks`。
- 更新 [NastartApp.swift](../../../../ios/Nastart/Nastart/App/NastartApp.swift) 与 [AppTabRootView.swift](../../../../ios/Nastart/Nastart/App/AppTabRootView.swift)：
  - `NastartAppDelegate` 实现 `UNUserNotificationCenterDelegate`（非测试环境挂载，前台展示 `[.banner, .list, .sound]`，点击通知通过 `.nastartOpenTasksTab` 切至「事项」Tab）。
  - `NastartApplicationContent` 在恢复连接与回到前台时触发自动检测与提醒对账。
- 更新 [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift) 与 [project.pbxproj](../../../../ios/Nastart/Nastart.xcodeproj/project.pbxproj)：
  - 新增权限状态横幅（一键授权 / 前往系统设置）、`ReminderWatchRow` 实时状态（含存储巡检与「立即检测」按钮）、到期/临期/静音/未授权角标，以及 `TaskDetailView` 的「延后 1 天再次提醒」与「删除事项」操作。
- 新增 [TaskNotificationTests.swift](../../../../ios/Nastart/NastartTests/TaskNotificationTests.swift)（2 项端到端单测）。

### 2.3 Apple TV 跨端任务同步与实时巡检
- 更新 [CloudSyncRecord.swift](../../../../ios/Nastart/Nastart/Core/Stores/CloudSyncRecord.swift)：
  - 新增 `CloudSyncRecord.tasks`（`recordType: "NastartTasks"`, `recordName: "tasks-workspace"`）。
- 重写 [TVCloudSyncStore.swift](../../../../tvos/NastartTV/Sources/TVCloudSyncStore.swift)：
  - 新增 `NastartTasks` CloudKit 双向同步、旧版 `tv.tasks.local.v1` 自动迁移、`addTask` / `setTaskMuted` / `toggleTaskCompleted` / `deleteTask`（tombstone）与 `applyAutoDetection(input:)`，并拆分为 `synchronizeServices()` 与 `synchronizeTasks()`，保持既有 `ServiceVisibilityIdentityTests` 仅在激活时同步服务的契约（生产 `forCurrentInstallation()` 启用 `syncTasksOnActivation: true` 且 `TVTasksView` 进入时显式调用 `syncTasksNow()`）。
- 更新 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)：
  - 改造 `TVTasksView` 与 `TVTaskDetail` 接入 `@EnvironmentObject private var syncStore: TVCloudSyncStore`、使用 `state.nasAccount?.sid` 与 `TVDSMClient.statusSnapshot()` 巡检证书/存储容量、提供静音/完成/删除及跨端提示（系统弹窗由已同步 iPhone / iPad 派发），并为 `TVOfflineRootHost` / `TVOfflineRootScene` 注入 `syncStore`。
- 更新 [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：
  - 新增 `testTVTaskSyncMigrationMuteCompleteDeleteAndAutoDetection`。

## 3. 离线测试与构建验证

1. `swift test --package-path ios/Nastart/Packages/NetworkMedia --filter TaskAutomationTests`：**3/3 通过（0 失败）**；
   `swift test --package-path ios/Nastart/Packages/NetworkMedia --skip TransportIntegrationTests/testArtworkRealRedirectPermissionByteBoundsAndCancellation`：**388 项执行，6 项跳过，0 失败**（注：不跳过时 `testArtworkRealRedirectPermissionByteBoundsAndCancellation` 在当前环境超时挂起超过 3 分钟被终止）。
2. `NastartTVTests`（`Apple TV 4K (3rd generation)` / `tvOS 27.2` 临时模拟器，执行后 `trap` 销毁）：**80/80 通过（0 失败）**，包含 `ServiceVisibilityIdentityTests` 7/7 与 `TVClientTests.testTVTaskSyncMigrationMuteCompleteDeleteAndAutoDetection`。
3. `NastartTests`（Xcode 26.6 / `iPhone 17e` `AA9731E7-B98F-4721-914C-7BFD0337FD33`）：
   - `TaskNotificationTests`：**2/2 通过（0 失败）**。
   - `NonPlaybackPolicyTests`：**198 项执行，1 项既跳过（`testDeviceEnvironmentPublicEndpoints`），1 项既有基线失败（`testMediaRangePolicyDoesNotTurnMalformedRangesIntoAnOpenResponse`）**；未见第 6 号大目标引入的新失败。
4. 签名设备构建与校验：
   - `NastartTV.app`（Xcode 27.2 `Debug-appletvos`）：`codesign --verify --deep --strict` 通过；可执行文件 `/Users/lagransun/Library/Logs/NastartTV-20261129/Build/Products/Debug-appletvos/NastartTV.app/NastartTV` SHA-256 `61bdcc140edb8887c2ab5008b0b7915d856d772c43ae0ddbd937a496ad75d1ed`。
   - `Nastart.app`（Xcode 26.6 `Debug-iphoneos`）：`codesign --verify --deep --strict` 通过；可执行文件 `/Users/lagransun/Library/Logs/Nastart-iOS-20261129/Build/Products/Debug-iphoneos/Nastart.app/Nastart` SHA-256 `dbb6eb65cbcbcd80c69e6067506a30ba740ef5db94ba64489cfa7bb22225f027`。

## 4. 真机部署结果（保留数据覆盖，2026-11-30）

| 设备 | UDID | 结果 | 偏好核对 / 说明 |
| --- | --- | --- | --- |
| Apple TV 4K (`Appletv`) | `00008110-000235903E99801E` | **已安装并启动** (`devicectl`) | `tvos-prefs-before/after` 18 项非诊断键完全一致 |
| iPad (A16) (`常立文的iPad`) | `00008120-000865400C920032` | **已安装并启动** (`devicectl`) | `ipad-prefs-before/after` 28 项非诊断键完全一致 |
| iPhone 13 (`iOS 16.3.1`) | `00008110-001E543122E0401E` | **已安装** (`ios-deploy -W` USB) | 保留 33 项非诊断键（锁屏未强制前台拉起） |
| iPhone 18 Pro Max | `00008160-001468D401A0000A` | **未安装（设备不可用）** | `devicectl` 状态 `unavailable`（`CoreDeviceError 4016`），待解锁/唤醒后补装 `dbb6eb65…` |

证据保存于本机私有目录 `~/Library/Application Support/Nastart/DebugEvidence/2026-11-30-target6/`（未入库）。

## 5. 交接给 Muse 的真机验收项

1. **iPhone 18 Pro Max 补装**：待手机解锁唤醒并确认 `devicectl` 在线后，保留数据覆盖安装 `dbb6eb65…` 并确认原有域名+端口与 33+ 项偏好完整保留。
2. **通知权限与送达验收（iPad A16 / iPhone 13）**：进入「事项」Tab 检查通知权限横幅与系统授权弹窗；创建或自动检出 1 分钟内到期事项，确认后台/前台横幅按期到达且点击通知直达「事项」Tab。
3. **取消 / 延后 / 过期 / 删除验证**：对已调度提醒执行「静音」、「完成」、「延后 1 天再次提醒」与「删除事项」，确认不会重复弹出残留通知，且恢复健康后自动巡检事项迁入历史列表。
4. **Apple TV 巡检与同步（受限于生产 CloudKit 容器策略）**：在 Apple TV 进入「事项」Tab 观察 DSM 证书到期日与存储容量百分比自动巡检，确认编辑/静音/删除行为持久化（注：跨机 CloudKit 真实同步仍受免费签名无生产容器约束，待付费账号开启后复测）。
