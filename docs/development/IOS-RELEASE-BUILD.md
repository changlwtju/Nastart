# iOS Release 开发签名构建

在仓库根目录运行此命令。

```bash
scripts/release_build.sh
```

本机需要选中的完整 Xcode、已安装的 CocoaPods 依赖、与 `Package.resolved` 一致的 SwiftPM checkout 及二进制缓存，以及当前团队的本地 Apple Development 签名和匹配 App entitlement 的 provisioning profile。缓存齐备时，可复用 Xcode 当前工作区的本地依赖。独立缓存用 `NASTART_SOURCE_PACKAGES_DIR` 指定。若同时指定 `NASTART_RELEASE_DERIVED_DATA_DIR`，请一并指定已准备好的 `SourcePackages`，或先准备该 DerivedData 位置的缓存。

脚本使用 Xcode 的固定版本和跳过更新参数归档 `Nastart` scheme 的 iPhoneOS Release。随后读取开发导出设置来生成完整 IPA。`method` 使用 `development`，Xcode 27.2 将它视为 `debugging` 的旧名称。App 编译配置仍为 Release。签名使用团队 `5436TB5498`，从本机已有签名资源选取描述文件。 [构建脚本](../../scripts/release_build.sh) · [导出设置](../../ios/Nastart/exportOptions.plist)

默认输出到 `~/Library/Logs/Nastart-Release`。每次实际构建刷新当前目录的固定路径。需要留存独立候选时，通过 `NASTART_RELEASE_OUTPUT_DIR` 指定单独目录。

| 路径 | 用途 |
| --- | --- |
| `Nastart.xcarchive` | 签名归档 |
| `export/Nastart.ipa` | 本地开发签名 IPA |
| `archive.log` | Xcode 版本和归档日志 |
| `export.log` | 导出日志 |
| `verification.log` | 归档与 IPA 的 bundle ID、版本及 build 号核对，开发描述文件、签名、CloudKit entitlement 和两个 SHA-256 |

任一步失败即返回非零状态。使用脚本成功退出及 `verification.log` 完整结果确认本轮 IPA。归档签名所需的 iCloud capability 必须由本地描述文件授权。核验会检查导出的签名保留归档中要求的三个 CloudKit entitlement。 [Apple iOS capability 支持表](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) · [Release 包测试说明](https://developer.apple.com/documentation/xcode/testing-a-release-build)

## 版本规则

当前候选为 `0.1.0` / `1`。iOS App target 的 `MARKETING_VERSION` 和 `CURRENT_PROJECT_VERSION` 是源码中的版本来源，Debug 与 Release 同步维护。

- 每个新 Release 候选把 `CURRENT_PROJECT_VERSION` 加 1。按项目全局递增，升营销版本时延续。对同一源码和配置复跑保留原 build 号，以产物 SHA-256 识别具体包。
- `MARKETING_VERSION` 使用 `主版本.次版本.补丁`。计划对外发布不兼容变更、新功能、修复时分别递增对应位并清零低位。同一个拟发布版本的内部候选仅递增 build 号。
- 确定新候选时将两个配置的版本修改随对应源码提交。归档与导出从该源码读取，导出关闭自动管理版本号和 build 号。
