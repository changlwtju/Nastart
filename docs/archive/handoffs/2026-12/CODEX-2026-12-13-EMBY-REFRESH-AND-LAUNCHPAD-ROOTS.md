# Emby 下拉刷新与启动台两批布局

## Emby 续播列表

沿用 [Muse 部署和夹具回执](MUSE-2026-12-12-EMBY-DEBUG-AND-SIMULATOR.md)。iPhone 13／iPad A16 的 `bb44d90d…` 仅登记保数据部署和普通启动。用户 NAS 没有 Emby，本轮使用独立 iPad 模拟器的 Mac 回环夹具。模拟器用内存会话，凭据持久化和 Keychain 冷恢复未验。

- 修复前，同一夹具先写入 31 秒，菜单从 `System/Info/Public` 经 `Views`、`Items?Filters=IsResumable` 读回续播。清零再写入 43 秒后，测试下拉任务于 01:50:39.461 开始，01:50:39.465 收到取消，01:50:39.467 退出，共见身份探测 200，未见后续请求或续播卡片。
- 修复后，菜单和下拉等待相同的会话刷新任务。重复请求共用在途任务，退出会话会取消，代次守卫阻止旧结果应用到新会话。服务器身份验证、请求与证书策略沿用原实现。
- 01:52:31.817 下拉开始，01:52:31.830 SwiftUI 等待方仍收到取消。会话任务完成身份探测、Views 和 IsResumable，三条均 200。夹具已写入 43 秒，续播卡片恢复，打开详情见「继续观看」。菜单 31 秒对照也通过。
- 已执行的界面夹具只有密码登录的单一账号和一部电影。API Key 路由、按用户写入和分页沿用接口测试。两账号完整 UI、真实第二页 UI、剧集／单集和重启凭据恢复未通过本轮界面测试覆盖。真实 Emby 服务和真机播放继续待验。

## 启动台两批

- 第一批统一启动台／设备／事项／我的的根页容器边距和最大宽度，列表使用原生 insetGrouped，iOS 16 沿用原生分组内边距。正常状态合为名称和「在线」，运行时间为二级文本，CPU／内存／磁盘为同一区指标。恢复、警告、缓存时间和重试入口沿用当前状态数据。配对 Agent 正常时收起状态行，异常仍可达。
- 第二批栈列在 iPad 宽窗用左类别、右服务列表，窄窗与辅助字号改用按类别纵向折叠。服务入口、类别和服务顺序、隐藏服务及证书入口沿用。清流和流光保留分组结构。选中类别与展开状态在同一根页内跨宽度保留。
- iPhone 390 pt 和 iPad 横屏 1180 pt 用同一份样本采改前及两批改后实屏。按卡片填色边缘扫描，iPad 四根页从约 19／71–73 pt 两套边距收为 50–52 pt，iPhone 收为约 20–22 pt。阈值扫描包含卡片描边，设计边距为 iPhone 20 pt，iPad 1180 pt 视口为 50 pt。
- 最终 iPad 测试选中下载、进入 qBittorrent 再返回，核仍为下载。旋转至夹具约 550 pt 视口后为单列，折叠下载，再切回宽窗和单列，选中和折叠状态各自保留。iPhone 与 iPad 均覆盖浅色、深色、辅助大字号、在线、空间警告、恢复、缓存上次更新和失败重试。原生 VoiceOver 焦点迁移已接入，测试验证了 AX 分类标签和选中态，原生读屏留现场。
- 接口与离线场景回归 21 项、iOS 定向 XCTest 18 项通过。最终界面复验为 iPhone 1 项、iPad 2 项，Emby 下拉独立界面复验 1 项。
- 最终完整工作树基底 `9f6f095ceeb5`，Xcode 27.2 通用 iOS 无签名 Release 编译通过。产物 `Release-unsigned/Nastart.app`，北京时间 2026-12-13 02:04:36，主程序 SHA-256 `b314f67e7f9e02c1869d2dac27515d85f8e71ac839970a09a8860877a92832bd`。Info.plist 与 Mach-O 均确认最低 iOS 16.0。签装候选由 Muse 使用当前源码构建。

## 取证与接续

本机私有证据目录为 `~/Library/Logs/nastart-emby-ui.DkNGtx/`。`visuals/final-phone-stack-before-after.png` 和 `visuals/final-pad-stack-before-after.png` 左边为改前、右边为最终版，均为同一 Nastart Lab 离线样本。`visuals/final-pad-responsive/` 与 `visuals/final-phone-responsive/` 有窄窗、深色、大字号及各状态截图。iOS 16 实际运行和系统分屏待现场。发布包仍采用 `UIRequiresFullScreen` 兼容配置，系统分屏须记录系统模式与实际视口宽度。 [Apple 窗口兼容说明](https://developer.apple.com/documentation/bundleresources/information-property-list/uirequiresfullscreen)

模拟器专用源码注入已还原，回环夹具和本批创建的两台模拟器已退出。

Muse 使用当前完整工作树签名新 Debug 后，按既有逐台核对方式保数据覆装、普通启动。iPhone 13（iOS 16）看四 Tab 外沿、字号及原生导航；iPad A16 看横竖屏、系统实际分屏、类别和展开状态、从服务详情返回以及原生 VoiceOver。分别检查浅暗、在线、警告、恢复、缓存上次更新和重试。Emby 仍用隔离模拟器夹具，不在真实 NAS 安装。异常回传设备系统、窗口宽度、构建身份、主题、操作顺序、前后实屏和对应脱敏日志。
