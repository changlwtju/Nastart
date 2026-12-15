# 删除连接时的关联媒体库复验

2026-12-04，工作区 `/Users/lagransun/workspace/Nastart`。上轮 Apple TV 签名包 `ade0b609…` 已实测删除零关联库的「我的 WebDAV」。重开应用后该条目消失，Synology DSM、流光主题和遥控返回均正常。本轮用独立合成数据检查同一操作带两座关联媒体库时的范围。[上一轮真机回执](DOT-2026-12-04-TV-WEBDAV-DELETE-AND-RETURN.md)

## 源码

- `LibraryViews.swift` 在连接删除进行中停用编辑与返回。若确认后连接或关联库变化导致存储拒绝，重新读取保存的连接。原连接仍在时，提示用户核对更新后的范围。
- `SourceContext.swift` 让 Apple TV 共享标题行在关闭按钮停用时也拦住对应的遥控器返回。文件夹的逐级返回仍由其本身的回调处理。
- `OfflineMediaScene.swift`、`OfflineUIScenario.swift` 和 `TVLaunchTests.swift` 接入同地址两条合成连接及三座媒体库。分别检查删除对话框的关联库数量、取消后的范围、确认删除及另一条连接仍可用。
- `SavedConnectionTests.swift` 覆盖过期确认、删除后迟到的扫描结果以及用旧索引缓存重新加载。宿主 `en.lproj/Localizable.strings` 和 `zh-Hans.lproj/Localizable.strings` 增加对应提示。

## 离线验证

Xcode 27.2（`27B52`），tvOS 27.2 和 iOS 27.0 模拟器。

| 项目 | 结果 | 复现方法 |
| --- | --- | --- |
| NetworkMediaTests | 421 通过 | 运行 SwiftPM 单测，主集合 385 项，另分进程运行 `WebDAVMediaHTTPTests` 和 `TransportIntegrationTests`，各 18 项 |
| NastartTVTests | 85 通过 | `NastartTV` scheme 运行 `NastartTVTests` |
| NastartTVUITests | 3 通过 | 运行 `TVLaunchTests.testOfflineDeletingLinkedConnectionConfirmsScopeAndKeepsOtherLibrary`、`testOfflineDeletedConnectionDisappearsFromAddFolder` 和 `testOfflineWebDAV401OpensOnlyTheAffectedLibraryConnection` |
| NastartTests | 878 通过，2 跳过 | `Nastart` scheme 运行 `NastartTests`。跳过需要真机端点配置和模拟器不支持的画中画控制器用例 |

日志与两个 `.xcresult` 结果包位于 `/tmp/nastart-linked-removal-20261204/`。本轮未运行真机测试。

本轮源码直接位于上述工作树，HEAD 为 `9f6f095c`，含此前未提交改动。单独提供本轮 8 个源码和测试文件增量 `/tmp/nastart-linked-removal-20261204/codex-source-only.patch`，SHA-256 `014ee0b6b3e6a5910a16510afbb2c760c758d269c20e5fa2c06128feb9a02217`，已检查可应用于本轮开始前的工作树快照。真机可由当前工作树直接构建。

## 交接

以当前工作树构建，确认签名包及设备身份后保数据覆盖安装。正常启动时确认「我的 WebDAV」未再出现。带关联库的实屏验证可用单独的 Debug 启动参数 `--offline-ui connection-removal-linked`，它在临时目录建立独立连接和索引。核对两座关联库的数量，先用遥控器返回取消一次，再确认删除。检查「连接管理」及「添加媒体文件夹」中只移除所选连接及其关联库。验证完以默认参数恢复普通启动。回传签名包哈希、模式、确认文案、取消前后焦点、列表截图或失败日志。沿用上一轮真实「我的 WebDAV」删除回执。
