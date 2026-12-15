# 2026-11-28 File Station 文件夹加号编码修复

- iPhone 13 原现象为「无法读取此文件夹，请检查 DSM 会话与 File Station 权限后重试。」路径中的字面 `+` 会被 DSM 的表单解码当作空格。
- [DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift) 复用同一个编码函数生成 `call()` 的查询串和 `postFormCall()` 的请求体。在 Foundation 已生成的 `percentEncodedQuery` 上将字面 `+` 转成 `%2B`，因此所有参数走同一路径。
- [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift) 新增含 `+` 的 File Station 路径、普通含空格路径及表单 POST 三个回归。既有 URLProtocol 夹具读取请求的编码值。POST 同时核对字面 `%2B` 只进行一次百分号转义。

本机 macOS XCTest 用完整 DSMClient 源码和原 URLProtocol 测试夹具，替换不参与请求的诊断、证书和发现外围依赖。修前 5 项中 2 项失败，修后 5 项通过，包括两项已有的版本回退及 File Station 登录身份测试。以下是修前断言原文。

```text
XCTAssertTrue failed - Expected %2B in the File Station GET query
XCTAssertFalse failed - File Station treats a literal + as a space
XCTAssertTrue failed - Expected %2B in the account field
```

标准 `xcodebuild build-for-testing` 退出 66，提示 `xcodebuild: error: '/Users/lagransun/workspace/Nastart/ios/Nastart/Nastart.xcworkspace' is not a workspace file.`，同次记录 `CoreSimulatorService connection became invalid`。用 Xcode 27.2 Simulator SDK 直接编译链接当前 App 的 arm64 Debug 动态库，并对完整 `NonPlaybackPolicyTests.swift` 做 iOS 类型检查，均通过。本机原始证据目录为 `/tmp/nastart-dsm-plus-20261128`。本轮由 Muse 负责 iPhone 13 真机验收。

Muse 用 `/Users/lagransun/workspace/Nastart` 当前源码构建并保留数据覆盖 iPhone 13，按项目要求核对包哈希和安装启动。设备 → 文件打开用户原来失败的含 `+` 目录和一个普通目录，核对子项列表。若失败，回传设备系统、包哈希、报错原文、脱敏的请求编码与 File Station HTTP 状态或 DSM 错误码。原始目录、会话和凭据留本机。
