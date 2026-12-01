# Codex 交付回执：第 6 号 §B1 F1「1 分钟本地通知送达与点击跳转事项」可测性闭环（2026-11-30）

## 1. 背景与目标

依据 [MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md](./MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md) §B1 F1 与 [MUSE-TO-CODEX-2026-11-30-SNOOZE-DATE-FIX-RETEST.md](./MUSE-TO-CODEX-2026-11-30-SNOOZE-DATE-FIX-RETEST.md)：
此前新建提醒表单将「提前提醒」锁定为 `1...60` 天，且 `TasksView` 默认停留在「自动监测」分段，点击通知虽发送 `.nastartOpenTasksTab` 但不会切到「待处理」，同时冷启动从通知拉起存在订阅时序竞争。本批补齐两项改动，使真实 15 秒 / 60 秒本地通知弹出与点击跳转「事项 → 待处理」可在真机直接验收。

## 2. 修改内容

1. [NastartApp.swift](../../../../ios/Nastart/Nastart/App/NastartApp.swift) 与 [AppTabRootView.swift](../../../../ios/Nastart/Nastart/App/AppTabRootView.swift)：
   - 在 `NastartAppDelegate` 新增 `pendingOpenTasksTab` 与 `pendingOpenTasksPendingSegment`（`userNotificationCenter(_:didReceive:withCompletionHandler:)` 置位并广播 `.nastartOpenTasksTab`），确保无论冷启动点击通知还是热态前台点击通知，`AppTabRootView` 都会切至 `.tasks` 并关闭可能遮挡的 `mediaLibraryRouter.presentation`。
2. [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)：
   - 新增 `#if DEBUG` 方法 `AppDataStore.scheduleQuickDebugNotification(delaySeconds:now:)`，走完整生产 `addTask` → `ReminderNotificationScheduler.schedule` → `UNTimeIntervalNotificationTrigger`（`<= 120s`）与 `reconcileReminders` 链路创建一条 `15` 秒触发的真实待办提醒（`"测试本地通知送达"`）。
3. [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift) 与中英文 [Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)：
   - `ReminderCreateView` 将「提前提醒」步进器下限从 `1` 放宽至 `0...60`（`0` 天显示 `"当天提醒（60 秒后试触）"`，选定今日保存时目标时间落于当日 `23:59:59` 并排定 `60` 秒后本地通知）；
   - `TasksView` 的「自动监测」分段在 `#if DEBUG` 下新增「测试本地通知（15 秒后送达）」（`tasks.debug.scheduleQuickNotification`），并监听 `.nastartOpenTasksTab` / 消费 `pendingOpenTasksPendingSegment` 自动切到 `.pending`（「待处理」）。
4. [TaskNotificationTests.swift](../../../../ios/Nastart/NastartTests/TaskNotificationTests.swift)：
   - 新增 `testQuickDebugNotificationSchedulesWithinIntervalTriggerAndOpensTasksTab`，验证 `daysBefore = 0`、`15s` 触发调度与 `TaskReminderPolicy.reconcile` 非过早触发。

## 3. 验证与真机覆盖（2026-11-30）

- **单元测试**：`NastartTests/LaunchpadAgentHealthTests` + `NastartTests/TaskNotificationTests`（`Xcode 26.6` / `iPhone 17e` 模拟器）：**13/13 通过（0 失败）**；`NetworkMedia` 与 `NastartTV` 本批未改动（最近结果仍为 `4/4` 与 `82/82` 通过）。
- **签名构建与在位真机覆盖**：
  - `Nastart.app`（`Debug-iphoneos`，Xcode 26.6，`codesign --verify --deep --strict` 通过，构建时间 `2026-11-30 17:18:18`，二进制 SHA-256 `63417add99d5811a5203a1286f86b865fc96f820d54dcf9b613e50fc9acca060`）。
  - `常立文的iPad`（`iPad A16`，`00008120-000865400C920032`）：已保留数据安装并拉起，**28/28 非诊断偏好一致**。
  - `iPhone 13`（`00008110-001E543122E0401E`）：已通过 `ios-deploy -W`（USB）保留数据安装，**33/33 非诊断偏好一致**。
  - `iPhone 18 Pro Max`（`00008160-001468D401A0000A`）：`unavailable`（暂未在位，待回宅后补装）。
  - 私有证据目录：`~/Library/Application Support/Nastart/DebugEvidence/2026-11-30-f1-quick-notification/`。
