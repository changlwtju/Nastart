# iOS 第三方许可与致谢

2026-11-26 · `/Users/lagransun/workspace/Nastart` · `main/2f83dfb2` 加工作区已有变化。本批源码及依赖许可书面结论已交，签名真机验收由 Muse 接续。 [任务交接](../../../handoffs/MUSE-TO-CODEX-PLUS-RELEASE-PIECE-03-LICENSES-2026-11-26.md) · [许可审计](../../../development/THIRD-PARTY-LICENSES.md)

## 许可结论与边界

- 当前 SwiftPM 链接的 KSPlayer 与 DisplayCriteria 按 GPL v3 处理。两个 podspec 的 MIT 声明与包的 LICENSE 和作者说明冲突，原文件保留。锁定的 FFmpegKit 6.1.4 同样按 GPL v3 处理。书面审计列出分发时对应源码、安装信息及额外限制核对，以及接受 GPL、取得付费 LGPL 构建、替换依赖三项选择，由用户决定。
- MobileVLCKit 3.7.3 的随附许可为 LGPL v2.1。Release 的 Frameworks 名称集合和 MobileVLCKit 可执行文件与第 2 件已反汇编的包相同，`_FileOpen` 和 `_FileControl` 调用 `_fstatfs`，固定 LibVLC 源码以 `MNT_LOCAL` 判断读缓冲策略。该行为记录在 SDK 侧，主 App 的隐私清单无本次变更。
- 审计覆盖锁定 SPM、Pods、本地包和从发布包确认的原生依赖。App 内共 90 条，其中 73 条为内嵌组件。FFmpegKit 预编译件里 `libtasn1`、`SPIRV-Cross`、`SPIRV-Tools`、`SPIRV-Headers` 的精确版本仍待供方核对。细分文件许可和二进制全量 SBOM 的证据限制已列在审计。 [App 清单](../../../../ios/Nastart/Nastart/ThirdPartyAcknowledgements/Dependencies.json)

## 源码

- 「我的 → 设置 → 第三方许可与致谢」导航和中英文标签。 [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) · [中文](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) · [英文](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)
- 许可列表与详情，读取 App 包内的 JSON、许可文本以及 CocoaPods 生成的 `Pods-Nastart-acknowledgements.plist`。 [ThirdPartyAcknowledgementsView.swift](../../../../ios/Nastart/Nastart/Features/Mine/ThirdPartyAcknowledgementsView.swift) · [project.pbxproj](../../../../ios/Nastart/Nastart.xcodeproj/project.pbxproj) · [包内资源目录](../../../../ios/Nastart/Nastart/ThirdPartyAcknowledgements/)
- 依赖版本、锁文件、许可证上游文件以及第 1–2 件已有代码保留。本批产品和审计源码的独立补丁见私有证据目录 `nastart-third-party-licenses.patch`，适用于已有前两件产品源码的工作区。

## 验证与证据

| 项目 | 结果 |
| --- | --- |
| Xcode 27.2（27B52）iOS Simulator arm64 Debug | 21:10 构建通过。App 可执行 SHA-256 `c13b0087f788e75389a084fee4a149f22854dca35ba3730d0be0256e0c7d1561`。 |
| Xcode 27.2（27B52）iPhoneOS Release | 21:11 无签名构建通过。App 可执行 SHA-256 `26febafd17e6e77b321e5b62d9360a424a46ad8c44618648da8fa1ba2774f75b`。 |
| 两份 App 包 | macOS 沙盒实测拒绝出站 socket 后，核对 90 条清单、71 份文本、CocoaPods plist 中的 LGPL 正文及两种本地化。资源与源码匹配。两包 JSON SHA-256 `7536f2b1f8d4970e8ddb8cf24829794655089654f91996c1916b7b528693bba6`，生成 plist SHA-256 `be8f18841982157f4edacd05ce0ccdfefed2577e55eb5290bfa4efa1c8904f12`。 |
| 独立 iPhone 17e iOS 27.0 模拟器 | 实点中英文入口，检查 KSPlayer GPL v3 和 FFmpegKit 6.1.4 GPL v3 列表，打开 KSPlayer GPL 正文及 MobileVLCKit 3.7.3 CocoaPods LGPL v2.1 正文。模拟器 UI 实点使用宿主正常网络，离线测试覆盖包内资源读取。独立模拟器已清理。 |

本机私有证据在 `~/Library/Logs/Nastart-Licenses-mx6zve`。包括 `debug-final.log`、`release-final.log`、`bundled-licenses-verification.txt`、`zh-MobileVLCKit-LGPL.png` 和 `en-Third-Party-Licenses.png`。Release 与 Debug 包在各自 `DerivedData/Build/Products` 的对应平台目录，完整路径在资源核对报告。此前的 VLC 反汇编记录在 `~/Library/Logs/Nastart-Privacy-EtFMaa/vlc-fstatfs-callers.txt`，两次核对使用同一 VLC 二进制 SHA-256 `33e28ef5594ee4c7b5f4b098c77fd2ee0007a63488718619ae6d665fb4c6f087`。
