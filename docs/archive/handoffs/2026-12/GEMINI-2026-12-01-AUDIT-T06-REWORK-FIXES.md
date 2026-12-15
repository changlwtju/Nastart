# T06 返工与真机问题定位交接（2026-12-01）

- **执行方**：Gemini
- **输入来源**：
  - [iPhone 13 验收报告](MUSE-2026-12-01-AUDIT-T06-IPHONE13.md)（包 `d92ac07a` / `Nastart.debug.dylib` `529fffb2`，iOS 16.3.1）
  - [iPad A16 验收报告](MUSE-2026-12-01-AUDIT-T06-IPAD.md)（同包 `d92ac07a` / `529fffb2`，iPadOS 26.6）

## 一、iPhone 13 独有三项失败的统一定位与修复

核查磁盘构建产物 `/Users/lagransun/Library/Logs/Nastart-T06-20261201-t164700/DerivedData/Build/Products/Debug-iphoneos/Nastart.app` 与 13 实拍证据：

1. **包结构核实**：T06 包隐式开启 Xcode 26 `ENABLE_DEBUG_DYLIB = YES`，主程序 `Nastart`（91 KB，`d92ac07a`）为空壳执行器（`NONE IN STUB`），全部 Swift 代码位于 `Nastart.debug.dylib`（125 MB，`529fffb2`）。对 `529fffb2` 做 UTF-8/ASCII 检出确认 `Debug · 测试本地通知` 与 `connect.accessLocation` 均已编译在内，且 iPad 经 `devicectl` 安装后全部三项正常呈现。
2. **13 实跑旧码实证**：iPhone 13 三项失败（`shot13_t06_30_after_detect.png` 无 `Debug ·` 前缀、`shot13_t06_22_snoozed.png`「下次提醒」为旧 `style: .date` 格式、`shot13_t06_43_accessloc.png`「添加 NAS」无 `访问位置` 标题及 `connect.accessLocation`）与 T05 旧版 `e5b520b5`（`39521cb7`）完全一致；`ios-deploy` 在保留数据覆盖安装（同版本号 `0.1.0/1`）时未把新 `Nastart.debug.dylib` 替换生效，导致 13 进程虽重启（PID `29412`）但仍加载旧 dylib（也顺带解释 13 上首次 Debug 15 秒通知约 77 秒延迟而 iPad 准时的问题）。
3. **代码侧根治**：
   - `ios/Nastart/Nastart.xcodeproj/project.pbxproj`：显式设置 `ENABLE_DEBUG_DYLIB = NO;`（Debug 与 Release 均单主二进制链接），彻底消除主程序空壳与 `.debug.dylib` 拆分，`ios-deploy` 覆盖安装后主程序 `Nastart` SHA-256 即代表全部代码。
   - `ios/Nastart/Nastart/Features/Tasks/TasksView.swift`：Debug 15 秒按钮改用 `Label { Text(verbatim: "Debug · 测试本地通知（15 秒后送达）") } icon: { Image(systemName: "bell.badge") }`，杜绝 `LocalizedStringKey` 解析歧义。
   - 建议 Muse 经 `ios-deploy` 覆盖 13 时不要开启旧 delta 目录，并可在装完后通过首屏直观确认「Debug · 测试本地通知（15 秒后送达）」及「访问位置」文字生效来双保险核对已运行新代码。

## 二、日历周日及 iPad 弹窗宽度修复

- 在 `shot_ipad_t06_04_calendar.png` 中确认：`ReminderDatePickerPopoverContent` 原 `.frame(minWidth: 300, idealWidth: 336, maxWidth: 360)` 将 `UICalendarView` 在 iPad `.popover` 下压窄裁切了左侧「周日」列（7/14/21/28 与「周日」表头被截断）。
- 已在 `TasksView.swift` 的 `ReminderCalendarPopoverPicker` 关闭 `wantsDateDecorations = false`、实现 `sizeThatFits(_:uiView:context:)`（确保宽度 `>= 356pt`）并将外框放宽为 `minWidth: 356, idealWidth: 376, maxWidth: 420, minHeight: 336, idealHeight: 380`，同时在 `TaskNotificationTests` 显式补充 2026 年 12 月 6/27 日与 2027 年 2 月 7 日周日 `canSelect`/`applySelection` 单测。注：iOS 16.3.1 原生 `UICalendarView` 对周日单元的视觉渲染在 `shot13_t06_05_cal_dec.png` 中已为黑色可选态，若 WDA 在 iOS 16 上仍未给首列标 `Button` 角色，请按星期格视觉坐标点按实测并记录可否点选及自动收起。

## 三、同日目标「延后 1 天」语义与静音重置确认

- **静音重置（`isMuted: false`）**：**预期行为**。用户主动点「延后 1 天再次提醒」意在明天重新收到通知，若保持静音则延后无效；现有 `TaskNotificationTests` 亦显式断言延后后 `isMuted == false`。
- **同日目标延后语义**：按「延后 1 天再次提醒 = **明天同时间**」修正 [AppStateStores.swift](file:///Users/lagransun/workspace/Nastart/ios/Nastart/Nastart/Core/Stores/AppStateStores.swift) 的 `snoozeTask(_:days:now:)`：
  - 若任务 `existingTarget <= now`（已过期）或 `calendar.isDate(existingTarget, inSameDayAs: now)`（当天目标如 `2026-12-01 23:59:59`），延后 `+1` 天将 `nextReminderOverrideAt` 推至 **明天同一时刻**，并将 `targetDate` 同步顺延至明天 `23:59:59`，避免被当日 `23:59:59` 截断并确保 `TaskReminderPolicy` 仍维持 `.scheduled` 状态。
  - 若任务为未来日期（如 F2 `2027-02-03`），仍保持原 `targetDate` 不变、仅推进下次提醒日期 `+1` 天。

## 四、调度串行化强化（首次 15 秒时延评估）

- 已核实同包 iPad（`529fffb2`）的 Debug 15 秒通知（17:20:37→17:20:52）与两次 60 秒证书通知（13/Pad）均准时触发；13 的首次 77 秒延迟发生在运行旧 dylib 的状态下。此外进一步在 [LocalTaskStore.swift](file:///Users/lagransun/workspace/Nastart/ios/Nastart/Nastart/Core/Stores/LocalTaskStore.swift) `ReminderNotificationScheduler.reconcile` 开始时先 `await` 当前活跃的 `schedulingTasks`，避免 `scheduleReminder` 先后调用 `schedule` 与 `reconcile` 时对 `UNUserNotificationCenter` 重复投递同一标识符。

## 五、离线与模拟器验证结果（本次终版源码）

1. `cd /Users/lagransun/workspace/Nastart/ios/Nastart/Packages/NetworkMedia && swift test --filter TaskAutomationTests`
   - **8/8 通过，0 失败，0 跳过**。
2. `xcodebuild -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -configuration Debug -destination 'platform=iOS Simulator,id=AA9731E7-B98F-4721-914C-7BFD0337FD33' CODE_SIGNING_ALLOWED=NO -parallel-testing-enabled NO -only-testing:NastartTests/TaskNotificationTests -only-testing:NastartTests/T05EndpointAndBrowserTests -only-testing:NastartTests/AgentContractAndLifecycleTests -only-testing:NastartTests/LaunchpadAgentHealthTests -only-testing:NastartTests/NonPlaybackPolicyTests test`
   - `TEST SUCCEEDED`：**228 项执行，1 项既跳过，0 失败**：
     - `TaskNotificationTests`：**11/11 通过**（新增同日目标延后至明天同时间 + 周日可选性单测）
     - `AgentContractAndLifecycleTests`：**5/5 通过**
     - `LaunchpadAgentHealthTests`：**8/8 通过**
     - `T05EndpointAndBrowserTests`：**5/5 通过**
     - `NonPlaybackPolicyTests`：**199 项执行，1 项既跳过（`testDeviceEnvironmentPublicEndpoints`），0 失败**
