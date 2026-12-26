# Nastart 四终端 20:08 更新回执

2026-12-19（UTC+8），保留 MacBook 当前完整工作树 `840cbbfa85097fcba68008309717a32892939b79`。与 18:12 的已安装次相比，iOS 和 tvOS 共 12 个已登记构建输入有变化。重新核实 712 个输入的内容指纹 `376fb2b582f99c4b235b37c55c771763519a89a16bccba7a5a479ec3d107f81a`，构建前后相符。

| 设备 | 系统及路径 | 完成时间 | 现装 Debug `0.1.0 (1)` 主程序 SHA-256 | 成功回执与偏好 |
| --- | --- | --- | --- | --- |
| iPhone 13 | iOS 16.3.1，USB | 20:14:01 | `a260550671b01f84cfc3a2300b06fcecb3f11132e4524b4a7309eca0a38445cf` | `InstallComplete`，重查新应用路径。48 项键完整，仅诊断记录更新。 |
| iPhone 18 Pro Max | iOS 27.3，Wi‑Fi | 20:11:36 | `187095f658c5b9fa45e7760c1f2c01214c5219c57d981c8be9e093139f89a62d` | CoreDevice `3036`，现装路径与安装成功回执一致。42 项键完整，仅诊断和 StoreKit 检查时间更新。 |
| iPad A16 | iPadOS 27.2.1，USB | 20:11:42 | `187095f658c5b9fa45e7760c1f2c01214c5219c57d981c8be9e093139f89a62d` | CoreDevice `1956`，现装路径与安装成功回执一致。41 项键逐字节一致。 |
| Apple TV 4K 第三代 | tvOS 27.2，Wi‑Fi | 20:12:44 | `d2987e6106ec797a039742894e410e8b8f78d0ff5d085fc6081dc3ab19f4b582` | CoreDevice `2952`，现装路径与安装成功回执一致。22 项键逐字节一致。 |

iPhone 13 使用本轮 20:07:57 至 20:10:01 的独立 iOS 构建。Apple TV 使用 20:07:57 至 20:09:32 的独立 tvOS 构建。严格验签、有效描述文件对目标覆盖及现装身份兼容均通过。签名设置、账号、证书与 NAS 未调整，本轮对上述两台完成后未启动 Nastart。

iPhone 18 和 iPad 在核对间隔由另一安装流程完成。系统安装日志把两台的实际安装路径与 `/private/tmp/nastart-ios-device-dd/Build/Products/Debug-iphoneos/Nastart.app`、对应成功回执关联。留存的 Xcode 构建记录证实这份 Debug 包在 20:10:03 至 20:11:27 从同一个 Mac 工作树构建，10 个发生变化的 iOS 产品输入均可追溯到本轮冻结的路径。单独验证该包完整 SHA-256、严格代码签名和两台设备的描述文件覆盖。设备已是同一批源码的另一份签名构建，未重复覆装。

私有证据在 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-19-four-device-update-2008/`，包括 `source-inputs.json`、`package-receipt.json`、`independent-package-receipt.json` 及各设备安装回执、现装查询及偏好对比。验收范围为签名、保数据更新与现装身份。 [18:12 批回执](GEMINI-2026-12-19-FOUR-DEVICE-INSTALL.md)
