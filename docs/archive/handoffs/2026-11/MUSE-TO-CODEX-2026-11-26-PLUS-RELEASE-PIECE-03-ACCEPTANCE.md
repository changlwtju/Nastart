# 验收记录：3 号大目标第 3 件 — 第三方许可与致谢

- 日期：2026-11-26 21:16–21:40
- 结论：**验收通过**。
- 交接：`docs/handoffs/MUSE-TO-CODEX-PLUS-RELEASE-PIECE-03-LICENSES-2026-11-26.md`
- Codex 交回：`docs/archive/handoffs/2026-11/CODEX-2026-11-26-PLUS-RELEASE-PIECE-03-LICENSES.md`；审计 `docs/development/THIRD-PARTY-LICENSES.md`

## 1. 源码核对

- 补丁 `~/Library/Logs/Nastart-Licenses-mx6zve/nastart-third-party-licenses.patch`（78 文件）对工作区反向应用校验通过（`git apply --check --reverse` exit 0），工作区即补丁内容。
- `Dependencies.json` 90 条，与 Codex 报告一致；SHA-256 `7536f2b1f8d4970e8ddb8cf24829794655089654f91996c1916b7b528693bba6` 与 Codex 报告一致；包内 71 份 Notices 文本。
- 关键条目：KSPlayer GPL v3、FFmpegKit 6.1.4 GPL v3、DisplayCriteria GPL v3、MobileVLCKit 3.7.3 LGPL v2.1。
- 审计结论与交接一致：KSPlayer 与 FFmpegKit 按 GPL v3 处理（podspec 的 MIT 声明冲突、原文保留），MobileVLCKit 为 LGPL v2.1；三种分发选择（按 GPL 分发 / 买作者 LGPL 付费版 / 替换依赖）已书面列出，由用户定夺；MobileVLCKit `fstatfs` 复核为 SDK 内部行为，主 App 隐私清单不因此改填。审计注明 FFmpegKit 预编译件中 libtasn1、SPIRV-Cross、SPIRV-Tools、SPIRV-Headers 的精确版本待供方核对。

## 2. 签名包（Muse 自建）

- GUI Terminal + Xcode 26.6，`-workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -configuration Debug -destination generic/platform=iOS -allowProvisioningUpdates`，离线依赖 `-clonedSourcePackagesDirPath ~/Library/Logs/Nastart-StoreKit-fc4HDh/DerivedData/SourcePackages`；构建脚本 Mac `/tmp/nastart-licenses-acceptance-build.sh`，证据目录 `~/Library/Logs/Nastart-Licenses-Acceptance-20261126/`。
- `BUILD SUCCEEDED`；主程序 SHA-256 `1c0f4858263fca7ea02aa0e8d1d65da588d59d09c44d72ee405ea97ea6a1f506`；codesign 有效、Team `5436TB5498`；包内描述文件到期 2026-12-02T02:15:16Z；包内 `Dependencies.json` 与 `Pods-Nastart-acknowledgements.plist` 的 SHA 与 Codex 报告一致（`7536f2b1…` / `be8f1884…`）；包内 `PrivacyInfo.xcprivacy` SHA 与第 2 件一致（`179da3a1…`）；版本 0.1.0/1。

## 3. 真机（iPhone 13，iOS 16.3.1）：断网冷启动实点

- `ios-deploy` 保留数据覆盖安装 `InstallComplete`。
- 断网方式：设置里开飞行模式（WDA 经 USB iproxy 8168→8100，不受飞行模式影响；状态栏飞机图标、蜂窝网络显示"飞行模式"，即离线）。
- 冷启动：先 terminate 再 launch，启动台正常出现；离线状态下「我的 → 设置 → 第三方许可与致谢」入口可见，列表正常加载（内容全部来自包内 `Dependencies.json` + Notices + CocoaPods plist，无网络请求）。
- 中文入口：我的页设置区「第三方许可与致谢」；列表分组 SWIFT 软件包 / COCOAPODS / 内嵌组件。
- KSPlayer：列表"KSPlayer 版本 2f83dfb2 许可 GPL v3"；点开详情为 GPL v3 全文（"GNU GENERAL PUBLIC LICENSE Version 3, 29 June 2007"、FSF 版权行、前言）。
- FFmpegKit：列表"FFmpegKit 版本 6.1.4 许可 GPL v3"。
- MobileVLCKit：列表 COCOAPODS 组"MobileVLCKit 版本 3.7.3 许可 LGPL v2.1"；点开详情为 LGPL v2.1 全文（"GNU LESSER GENERAL PUBLIC LICENSE Version 2.1, February 1999"、FSF 版权行、前言）。
- 英文入口：App 内 外观 → 语言 改 English 后，Mine 页入口显示 "Third-Party Licenses"，Appearance 页各行均为英文；随后已恢复为 跟随系统（中文界面）。
- 恢复：飞行模式已关闭（状态栏蜂窝+Wi-Fi 图标恢复）；启动台「✓ Agent 已连接」，DS918+ 在线、NAS 状态正常，CPU 15%、内存 22%、硬盘 3%（NAS Agent 真实数据），DSM、Homepage、Jellyfin 均在线，数据保留证实。

## 4. 过程观察

- WDA 在本轮验收中两次掉线（/status 503、进程消失），均按既定方法重起（先杀设备上残留 Runner、再 `LOCAL_PORT=8168 zsh scripts/start_wda_iphone.sh`）后恢复，不影响结论。
- 飞行模式开关的 element click 曾一次未生效，改走坐标点按后生效；开关值以 source 里的 value=1 为准，截图为辅。
- KSPlayer 与 DisplayCriteria 的版本号显示为仓库快照 `2f83dfb2`（本地包无独立版本号，审计用仓库快照标识），属实，非缺陷。

## 5. 遗留（不挡验收）

- GPL 分发取舍仍待用户决定（接受 GPL 义务 / 买 LGPL 付费版 / 替换依赖）；第 3 件只确认许可证、记录结论、做致谢页。
- FFmpegKit 预编译件中 libtasn1、SPIRV-Cross、SPIRV-Tools、SPIRV-Headers 的精确版本待供方核对（审计已注明）。
