# iOS Release 开发签名与验收

2026-11-26 · 工作区 `/Users/lagransun/workspace/Nastart` · `main/2f83dfb2` 加第 1–3 件的工作区源码。 [任务范围](../../../handoffs/MUSE-TO-CODEX-PLUS-RELEASE-PIECE-04-RELEASE-BUILD-2026-11-26.md)

## 签名归档阻塞

Xcode 27.2（27B52）已执行 `scripts/release_build.sh`。Xcode 选中了团队 `5436TB5498` 的本机 `com.changliwen.nastart` 开发描述文件。该文件缺少 iCloud capability、容器 `iCloud.com.changliwen.nastart` 和 Release 请求的三个 entitlement，Xcode 返回 `ARCHIVE FAILED`。脚本退出码为 1，`export.log` 与 `verification.log` 为空。 [Release 权限](../../../../ios/Nastart/Nastart/Nastart.entitlements) · [Apple iOS capability 支持表](https://developer.apple.com/help/account/reference/supported-capabilities-ios/)

```text
com.apple.developer.icloud-container-identifiers
com.apple.developer.icloud-services
com.apple.developer.ubiquity-kvstore-identifier
```

正式归档需要当前 App ID 对应且覆盖 Release 所需 iCloud entitlement 的开发描述文件。开发导出的默认 CloudKit 环境可从 `xcodebuild -help` 核对。实际环境以导出的签名 entitlement 和真机运行证据为准。

## 独立诊断归档与导出

在本批源码上，iPhoneOS Release 使用 `CODE_SIGNING_ALLOWED=NO` 归档通过。包内 bundle ID 为 `com.changliwen.nastart`，版本为 `0.1.0/1`。iPhoneOS Release 可执行文件包含两个商品 ID，排除了 Debug 模拟 Plus 启动参数。无签名归档中的可执行 SHA-256 为 `7f681fabaec42ea5a59c6d8d8c691ab2e408ece3754e48daa8cac57fb5c0a960`。

单独用同一导出配置测试 `-exportArchive`，Xcode 返回 `EXPORT SUCCEEDED`，并嵌入 Apple Development 签名与描述文件。诊断 IPA 内的 `0.1.0/1` 和代码签名结构校验通过。实际签名只有 App ID、团队 ID 和调试许可，三项 CloudKit entitlement 及容器环境均缺失。脚本的导出后核验据此要求 profile 与三个 entitlement 在签名中保留。

诊断 IPA SHA-256 为 `09223ce59e1eba94e2b862e4d70e52b80e03dcc0293e4212114f1d8a1419f81d`，包内可执行 SHA-256 为 `fa532a30ea2ed086e3573ecced9a3a63dbcb0409e419be77187d4499736259ff`。该包供签名诊断，真机验收以保留 CloudKit entitlement 的正式流程产物为准。已用诊断 IPA 回放脚本核验函数，版本及签名检查通过后因缺 CloudKit entitlement 退出。证据见 `unsigned-archive.log`、`unsigned-archive-verification.txt`、`unsigned-export-diagnostic.log`、`unsigned-export-entitlements.xml`、`unsigned-export-signature.log` 和 `diagnostic-ipa-guard-test.log`。

## 交付文件与版本

脚本从本机 CocoaPods 和固定 SwiftPM 缓存归档，使用 `method=development` 导出，核对归档和 IPA 的 bundle ID、版本、build 号及签名，并生成 IPA 和可执行文件的 SHA-256。`development` 是 Xcode 27.2 对 `debugging` 的兼容名称。当前版本规则从 `0.1.0/1` 起步。每个新 Release 候选将 build 号加 1，同一候选复用该号，升营销版本时 build 号延续。 [脚本](../../../../scripts/release_build.sh) · [导出选项](../../../../ios/Nastart/exportOptions.plist) · [运行方式和版本规则](../../../development/IOS-RELEASE-BUILD.md)

本机私有证据目录为 `~/Library/Logs/Nastart-Release-20261126-2ft6yf`。`archive.log`、`script-final.log` 与 `script-final.exit` 记录最终脚本此次签名失败。源码独立补丁为 `nastart-release-build.patch`，已校验可应用。运行使用锁文件及本机现有 SwiftPM checkout 和制品缓存，日志未出现重新下载。额外外层 macOS 沙盒实验遇到子进程加载 SwiftPM 清单时的嵌套沙盒限制，日志为 `unsigned-archive-nested-sandbox.log`。

## 模拟器对照和真机待验证项

使用独立 iPhone 17e、iOS 27.0（24A434）模拟器。Release Simulator 由本批源码编译，Debug 为同产品源码的第 3 件构建。模拟器 StoreKit、App Store 和 iTunes Store 服务停用后执行，使用当前 App UI，无实际商品数据、商店账号登录或交易。两种配置的 DSM 使用同一回环 HTTP 夹具和临时账号，关闭密码保存。已关闭并清理本批独立模拟器与回环服务。

| 项目 | Debug 模拟器 | Release 模拟器 | 差异与剩余验证 |
| --- | --- | --- | --- |
| 版本与冷启动 | `0.1.0/1`，冷启动到启动台 | `0.1.0/1`，冷启动到启动台 | 实测到达页面无差异。正式 IPA 冷启动和成对耗时待验证。 |
| DSM | 回环登录成功，设备快照显示在线 | 同夹具回环登录成功，设备快照显示在线 | 此流程无差异。真实 DSM、凭据持久化和覆盖安装后的恢复待验证。Debug 无签名包尝试钥匙串保存时出现现有凭据写入提示。 |
| Jellyfin | 待验证 | 待验证 | 正式包需用相同 Jellyfin 账号和片源验证读库、播放入口与首帧。 |
| Agent | 设备页可达，模式「未连接」 | 设备页可达，模式「未连接」 | 未连接状态无差异。已配对同一 Agent 的握手和健康状态待验证。 |
| 同步页和 CloudKit | 免费版开关关闭且禁用 | 免费版开关关闭且禁用 | 页面无差异。Debug 包编入 `NASTART_NO_ICLOUD`，Release 源码请求 iCloud 权限。带签名包的 CloudKit 环境、容器调用和结果待验证。 |
| Plus 状态 | 默认免费。加 `-NastartDebugPlusActive` 显示「调试模式 · 模拟 Plus 权益」 | 同一参数下仍显示免费版，二进制无该参数字面值 | 调试覆盖仅 Debug 生效。源码中的五个 `canUse` case 共用 `hasPlus`，免费态均为关。模拟器实际看到同步和高级主题入口受限。其余三个为权益枚举，当前业务界面未查到相应的独立调用点。 |
| 商品 | 显示暂时无法加载订阅方案 | 同样显示暂时无法加载订阅方案，Release 二进制含月度和年度生产商品 ID | 在隔离环境下无差异。真实商品名称和价格待有可查询商品的环境验证。 |
| 性能和日志 | Debug 非优化构建 | Release 整模块优化构建，stderr 实见未找到已保存 DSM 凭据的日志 | 编译方式不同。无同窗计时或完整日志级别对照，实际差异待验证。 |

Release Simulator 可执行 SHA-256 为 `1fb6f23e3eed14cf8c2df36847d940a2efeba62e0787ed7c97dddc6fd41ca46a`。Debug 启动可执行 SHA-256 为 `c13b0087f788e75389a084fee4a149f22854dca35ba3730d0be0256e0c7d1561`，实际 Debug 代码动态库 SHA-256 为 `bd50ba2602f0dc514c674f0855493a94e3a8fab5b16fe02f6962838aea49903f`。截图与运行日志见私有目录，回环请求见 `dsm-fixture.log`。 [Plus 门控](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift:2766) · [StoreKit 商品查询](../../../../ios/Nastart/Nastart/Core/Stores/PlusStore.swift:25)
