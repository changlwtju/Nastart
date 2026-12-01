# F1 跟进：新建提醒日历选定日期后自动收起

- 日期：2026-11-30
- 负责人：Codex
- 基线源码：`aa35948e` + 工作区未提交改动
- 背景记录：[MUSE-TO-CODEX-2026-11-30-F1-QUICK-NOTIFICATION-ACCEPTANCE.md](MUSE-TO-CODEX-2026-11-30-F1-QUICK-NOTIFICATION-ACCEPTANCE.md) §B1 F1（包 `63417add`）

## 问题描述

在 `iPhone 13`（iOS 16.3.1）上测试新建提醒时，点击「目标日期」打开系统 `.compact` `DatePicker` 日历弹窗后，点选目标日（如 `2026-11-30`）不会自动收起弹窗，仍遮挡下方「提前提醒」步进器，导致前多次减量点击落在日历遮罩上。

## 修改内容

- [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)
  - 在 `ReminderCreateView` 中以受控 `Button`（`.accessibilityIdentifier("reminder.targetDateButton")`，保持日期胶囊视觉）触发 `.popover(isPresented: $isDatePickerPresented, arrowEdge: .bottom)` 替代系统 `.compact` `DatePicker` 内联弹窗。
  - 新增 `ReminderDatePickerPopoverContent`、`ReminderCalendarPopoverPicker`（基于 iOS 16+ 原生 `UICalendarView` + `UICalendarSelectionSingleDate`）与 `ReminderDateSelectionHelper`：
    - 仅在点选具体日期时触发 `dateSelection(_:didSelectDate:)`（切换月份/滚轮选年不误关弹窗），立即写回 `targetDate` 并置 `isDatePickerPresented = false` 收起弹窗。
    - `canSelect` 允许再次点选已高亮日期（返回 `nil` 时保持原 `targetDate` 不变并同样收起弹窗）。
    - `minimumSelectableDay` 规范化为 `startOfDay`，确保当日（如 `2026-11-30`）始终可选；并保留原有时间与 `0` 天提前「当天 `23:59:59` + `60s` 后试触」逻辑、15 秒调试通知与通知点击跳转未作改动。
    - `#available(iOS 16.4, *)` 使用 `.presentationCompactAdaptation(.popover)`，兼容 `iOS 16.3.1`（`iPhone 13`）以 `.presentationDetents([.height(420), .medium])` 承载并在选日后立即收起。
- [TaskNotificationTests.swift](../../../../ios/Nastart/NastartTests/TaskNotificationTests.swift)
  - 新增 `testReminderDateSelectionHelperAllowsTodayAndReTapDismiss`，覆盖昨日不可选、今日可选/时间钳制、未来日期时间保留及重选同日返回 `nil`。

## 自动化验证（Xcode 26.6 / iPhone 17e 模拟器）

- `LaunchpadAgentHealthTests`（8 项）+ `TaskNotificationTests`（6 项）：**14 项全部通过（0 失败，0 跳过）**
  - 测试会话：`/Users/lagransun/Library/Logs/Nastart-iOS-20261129/Logs/Test/Test-Nastart-2026.11.30_18-40-42-+0800.xcresult`

## 最新构建与真机部署

- 构建产物：`/Users/lagransun/Library/Logs/Nastart-iOS-20261129/Build/Products/Debug-iphoneos/Nastart.app`
- 构建时间：`2026-11-30 18:42:00`
- 签名校验证：`codesign --verify --deep --strict` 通过（`Apple Development: 1432665996@qq.com (43G669CX74)`）
- 二进制 SHA-256：
  - `Nastart`: `3e01ae3f4c0e4b040e0c0aae5439c3182a360183805e985d3393642243c6b1e1`
  - `Nastart.debug.dylib`: `c512829dea30ea1c9d4683965274f99561d9164f1244b67b596a0b99320b8830`
- 设备覆盖记录（保留数据覆盖，私有偏好备份存于 `~/Library/Application Support/Nastart/DebugEvidence/2026-11-30-f1-datepicker/`）：
  - `常立文的iPad`（`iPad (A16)`，iPadOS 26.6，`00008120-000865400C920032`）：已覆盖并拉起，28/28 非诊断偏好完整保留（仅 StoreKit 检查时间戳更新）。
  - `iPhone`（`iPhone 13`，iOS 16.3.1，`00008110-001E543122E0401E`，USB）：已保留数据安装完成（`InstallComplete`），33/33 非诊断偏好完整保留；因锁屏 `--justlaunch` 未在前台拉起（用户解锁点开即可验证）。
  - `iPhone 18 Pro Max`（`00008160-001468D401A0000A`）：`unavailable`（随用户外出），待回宅接入后补装。

## 待 Muse 复验

在 `iPhone 13`（及可选 `iPad A16`）复验：
1. 进入「事项 → 新建提醒」，点击「目标日期」，选定今天（如 `2026-11-30`）；确认日历弹窗自动收起，目标日期显示所选日。
2. 确认无需再点目标日期字段即可直接点「提前提醒」步进器减到 `0 天（当天提醒）`。
3. 保存后确认 `60` 秒系统通知按期送达并可点击直达「事项 → 待处理」。
