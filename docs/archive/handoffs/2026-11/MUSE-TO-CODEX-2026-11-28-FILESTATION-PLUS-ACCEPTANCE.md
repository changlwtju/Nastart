# File Station 文件夹名含 `+` 无法读取 — 修复验收记录（2026-11-28 13:1x）

## 结论：验收通过

两台真机（iPhone 13 与 iPhone 18）上，原来报错的两个含 `+` 目录现在都能打开并列出子项；
普通目录对照也正常。Codex 的修复有效。

## Codex 交回（`CODEX-2026-11-28-DSM-FOLDER-PLUS-ENCODING.md`）

- `DSMClient.swift` 新增统一编码函数 `formEncodedQuery()`：在 Foundation 生成的
  `percentEncodedQuery` 上把字面 `+` 替换为 `%2B`；`call()`（GET）与 `postFormCall()`（POST）
  均改走该函数，所有参数走同一路径。
- `NonPlaybackPolicyTests.swift` 新增 3 项回归（含 `+` 的 File Station 路径、普通含空格路径、
  表单 POST）。修前 5 项中 2 项失败，修后 5/5 通过。
- Codex 本机用 Xcode 27.2 Simulator SDK 直接编译链接通过；iOS 编译链接与 5 项定向测试完成。

## Muse 构建与安装

- 从当前源码构建（GUI Terminal + Xcode 26.6 + 离线 SourcePackages，证据目录
  `~/Library/Logs/Nastart-FileStation-Plus-20261128/`），**BUILD SUCCEEDED**。
- 主程序 SHA-256：`091f81cc4f92fde05a9df410178a949d07b45b8661529916e15cf2a7a96f476f`，
  Team 5436TB5498，描述文件到期 2026-12-02T02:15:16Z，版本 0.1.0/1。
- iPhone 13（USB）与 iPhone 18（USB）均 `ideviceinstaller` 保留数据覆盖安装 InstallComplete。

## 真机验证（设备 → 文件）

路径：video → downloads → interesting → <长中文名合集> → 两子目录。

iPhone 13（WDA 8102）：
- 第一弹：打开，列出 预览 / 3 / 2 / 1，无「无法读取」。
- 第二弹：打开，列出 预览 / 3 / 2 / 1，无「无法读取」。
- 普通目录对照 movie：打开，列出内容，无「无法读取」。

iPhone 18（WDA xcodebuild + iproxy 8171）：
- 第一弹：打开，列出 预览 / 3 / 2 / 1，无「无法读取」。
- 第二弹：打开，列出 预览 / 3 / 2 / 1，无「无法读取」。
- 普通目录对照 movie：打开，列出内容，无「无法读取」。
- 另深入到「3」子目录实看，列出多个 .mp4 文件（含大小），读取正常。

## 备注

- 18 上 WDA 坐标点按须用 points（440×956），返回按钮在 (37,80) 附近；
  误点 (110,240) 会打到列表行上，曾误进「3」子目录，已纠正。
- 交接文档里写了完整路径供定位；聊天与本记录只用结构与后缀指代，不复述全名。
