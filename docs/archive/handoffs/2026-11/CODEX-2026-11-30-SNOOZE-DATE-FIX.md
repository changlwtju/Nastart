# Codex 修复回执：第 6 号大目标 F2「延后 1 天再次提醒」日期重算逻辑（2026-11-30）

## 1. 问题根因

对应验收记录 [MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md](./MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md) §B2 F2：
原 `AppDataStore.snoozeTask(_:days:now:)`（[AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)）在延后时直接将 `targetDate` 覆写为 `now + days`（例如将目标日期 `2027-02-03` 改成了 `2026-12-01`），进而导致 `nextReminderAt = targetDate - daysBefore`（14 天）倒推落到过去的 `2026-11-17`，通知状态误变为「已进入提醒窗口」。

## 2. 修复内容

1. [TaskAutomation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TaskAutomation.swift)：
   - `TaskAutoSnapshotRecord` 新增可选持久化字段 `nextReminderOverrideAt: Date?`（兼容旧快照反序列化，自动巡检且 `targetDate` 变化时自动重置）。
2. [NASModels.swift](../../../../ios/Nastart/Nastart/Core/Models/NASModels.swift) 与 [LocalTaskStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/LocalTaskStore.swift)：
   - `TaskItem` 新增 `var nextReminderOverrideAt: Date? = nil` 并在 `autoSnapshotRecord` / `init(autoSnapshot:)` 之间双向透传。
   - `TaskItem.nextReminderAt` 优先返回 `nextReminderOverrideAt`（未延后时沿用 `targetDate - daysBefore` 或 `createdAt + daysBefore`）。
3. [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)：
   - 修正 `AppDataStore.snoozeTask(_:days:now:)`：
     - 当原有 `targetDate` 在未来（`targetDate > now`）时，保持 `targetDate` **原值不变**，从 `max(current.nextReminderAt, now)` 出发延后 `+clampedDays` 写入 `nextReminderOverrideAt`（并限制不超过未来 `targetDate`）；
     - 仅当原有 `targetDate` 已过期（`targetDate <= now`）时，将 `targetDate` 与 `nextReminderOverrideAt` 一并推后至 `now + clampedDays`；
     - 移除末尾重复的 `reconcileReminders` 任务触发（`scheduleReminder` 已内部触发一次对账）。
4. [TaskNotificationTests.swift](../../../../ios/Nastart/NastartTests/TaskNotificationTests.swift)：
   - 修正 `testAuthorizationScheduleMuteSnoozeCompleteDeleteAndExpiryLifecycle` 中延后 5 天的断言（保持 `targetDate` 不变、`nextReminderAt` 顺延 5 天）；
   - 新增 `testSnoozeOneDayKeepsTargetDateAndAdvancesNextReminderByOneDay`，复现并验证「`2027-02-03` 证书任务提前 14 天（下次提醒 `2027-01-20`）延后 1 天后，目标日期仍为 `2027-02-03`、下次提醒顺延至 `2027-01-21`、状态维持 `.scheduled(2027-01-21)` 且通知系统在 `2027-01-21` 重新排定」。

## 3. 验证与装机

- 单元测试：
  - `NetworkMediaTests`（`--filter TaskAutomationTests`）：3/3 通过；
  - iOS `TaskNotificationTests`（Xcode 26.6 / `iPhone 17e` 模拟器）：3/3 通过；
  - `NastartTVTests`（`Apple TV 4K (3rd generation)` / `tvOS 27.2` 临时模拟器）：82/82 通过。
- 签名真机覆盖（2026-11-30）：
  - `Nastart.app`（`7b697d4e4a411721a44a9547b0dadb59e7d1904fb212470d4f12b61564ae81c6`）：已保留数据安装并拉起 `iPad A16`（28/28 非诊断偏好一致），并经 `ios-deploy -W` USB 安装至 `iPhone 13`（33 项非诊断键保留）。
  - `NastartTV.app`（`acffcf4f6be6044b84c85c4ef27f7f21c60460cf15e95df06c578bd762534bb2`）：已保留数据安装并拉起 `Apple TV`（18/18 偏好一致）。
  - 私有证据目录：`~/Library/Application Support/Nastart/DebugEvidence/2026-11-30-snooze-fix/`。
