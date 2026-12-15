# iPhone 和 iPad 文件夹页顶角控件

2026-12-04，工作区 `/Users/lagransun/workspace/Nastart`。Apple TV 已在签名包 `1f4b6fc2…` 上完成关联库删除实屏验收。本轮接续检查手机和平板的标题栏。[Apple TV 真机回执](DOT-2026-12-04-TV-LINKED-WEBDAV-REMOVAL.md)

## 实现

- `LibraryViews.swift` 的新增连接选目录页与逐级打开的子目录显式标记系统返回。首层弹窗沿用对应的关闭位置，带自绘返回的首层仍分开放置两个动作。
- `SourceContext.swift` 把使用系统返回页面的关闭 × 放在右侧。iOS 共享按钮使用 16pt 图标和 44 × 44pt 的内容布局，保留「取消」「保存」等辅助功能名称。iOS 27.0 的原生工具栏实测向辅助功能暴露 48 × 36pt 的关闭按钮，横向边缘点按有效。

## 复现

iOS Debug 使用 `--offline-ui folder-picker --offline-folder-navigation --offline-ui-theme glassDeck --offline-ui-appearance dark` 启动，进入「已有连接 → 电影」。iPhone 17e 的 390pt 模拟屏在修正前把系统返回和 × 并列放在左侧，XCTest 报告 × 的辅助功能尺寸为 32 × 36pt。该场景只访问内存中的合成目录。

## 本机验证

- iPhone 17e 和 iPad (A16) 均使用 iOS 27.0 模拟器，各执行两项 XCTest UI。实际点击箭头和从弹层边缘向右滑均返回上一级，右侧 × 关闭整个流程。另验证「添加媒体文件夹」的 × 可从图标横向边缘触发，以及「修改文件夹」的 ✓ 和 × 都有正确的辅助功能名称和动作。修正前后 390pt 截图分别为 `phone-before-child-view.png` 和 `phone-after-child-view.png`。
- `NastartTests` 878 通过，2 项按环境跳过，分别是设备端点配置和画中画。`NetworkMediaTests` 428 项通过，其中六项 SMB 用例使用既有本机夹具补跑。传输集成试跑在 HTTP 夹具退出等待中停滞，改为分组复跑后 18 项均通过。
- `NastartTVTests` 85 项通过。首轮通用架构构建在 x86_64 的模块解析中停止，复用现有 arm64 模拟器配置后编译及单测通过。
- 私有证据位于 `/tmp/nastart-mobile-toolbar-20261204.N6XQg3`，含测试结果、截图、临时 XCTest 源码及本轮两文件补丁。补丁 `codex-source-only.patch` 的 SHA-256 为 `e6e87ec457c20b436e43210c37a51ab75d49db37aec2cc086b8e0dbbb2f0c03c`，已检查可应用于含开工前未提交修改的基线。

## Muse 实屏复验

从当前工作树构建签名包，核对身份后保数据覆盖安装。iPhone 13 使用可浏览的连接或上述独立场景检查 iOS 16 的原地换目录、上一级返回和取消。iPad 用同场景验证子页箭头和侧滑均只退一级，右侧 × 关闭弹层。两端同时查看编辑 WebDAV、保存路径的标题栏，回传包哈希、页面截图和动作结果，若失败则记录系统版本、起始页和按键或手势顺序。离线场景验收后恢复默认启动。
