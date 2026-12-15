# P0 DEBUG 离线连接表单预填隔离

工作区 `/Users/lagransun/workspace/Nastart`，`main/9f6f095c` 加已有未提交和未跟踪输入。现装同包及此前的真机覆盖归属见 [Muse 12-15 回执](MUSE-2026-12-15-P0-CONNECT-AND-FILES-DEVICE.md)，主程序 SHA-256 前缀为 `121fa2d5`。

## 连接夹具

`OfflineRootStoresHost` 注入隔离的 [NASConnectionStore](../../../../ios/Nastart/Nastart/Core/Stores/NASConnectionStore.swift) 和临时偏好域。[连接表单](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift) 的 `onAppear` 仍调用 `loadRememberedLoginIfNeeded()`，其中直接读取共享 Keychain，绕过了隔离 store。表单在 DEBUG 且 store 的只读 fixture 标志为真时跳过 `loadNASCredential()`。连接和修复入口共用此表单。

## 离线验证

iPhone 13／iOS 26.5 专用模拟器使用 Xcode 本地签名 Debug。临时宿主测试先保存并读回一条合成 DSM 记录。同一模拟器随后通过 [定向 UI 用例](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift) `testOfflineDSMFormsStartWithoutSavedCredentials`，在连接及修复入口均核主机、账号、密码为空且提交禁用。宿主临时测试已移除，本轮新建模拟器已清理。首轮无签名包无法写模拟器 Keychain（`-34018`），手工签名尝试无法启动，最终以 Xcode 的模拟器签名完成。通用 iOS arm64 Release 无签名构建通过，文档链接检查通过。原始结果留在本机 `/tmp/nastart-p0-prefill.ZIkvQS`。

## 文件回程

[返回解析及列表／网格实现](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 以路径定位原条目，再用 `scrollTo(..., anchor: .center)` 把它滚到视口中间。Muse 在 iPad 同一授权目录的栈列观察到 y=526→344 pt，清流 y=483→344 pt，两个主题均能直接看到原条目，清流搜索词也保留。按原条目验收通过。精确恢复原滚动偏移需要独立口径。本次证据没有显示需要重新滚找或丢失任务位置，保留当前实现。

## Muse 接续

原 iPad 同包留给系统双 App 分屏和原生 VoiceOver，按各自现场条件记录实际窗口或朗读顺序。继承外观、许可和已验路径回执。如果之后为本次 DEBUG 修复更新，取完整工作树最新源码，按设备核对及保数据覆盖流程单独记新包身份。只在 iPad 的 `--offline-ui launchpad-root` 夹具验证「连接 NAS」和「修复连接」初进时主机、账号、密码为空，分别加 `--offline-ui-unconnected`／`--offline-ui-recovery-failed`，两条路径均加 `--offline-ui-connection-fail`。结束后用无参数启动恢复正常环境。若失败，回传包哈希、启动参数、入口、哪些字段非空及脱敏证据，凭据值留在设备上。
