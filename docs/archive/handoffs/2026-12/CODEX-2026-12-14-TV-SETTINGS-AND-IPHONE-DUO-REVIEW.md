# Apple TV 功能区复核与 iPhone Duo 兼容评估

工作基线是 `9f6f095c` 加完整工作树。Apple TV 已安装的签名 Debug ZIP `0e4aa960…` 有清流深色首屏取证，实体遥控及真实续播仍待现场。 [装机回执](MUSE-2026-12-14-TV-LAUNCHPAD-FOCUS-FALLBACK-DEVICE.md)

## Apple TV 四个功能区

| 功能区 | 复核结果 | 本轮处理与后续验证 |
| --- | --- | --- |
| 启动台 | 真实首屏已有继续观看与影视／音乐入口，原卡移除后的相邻回焦已有离线回归 | 继续用当前回执核实体遥控、真实续播和来源返回。 |
| 设备 | 文件、网络、资源概览是不同任务，已有顶栏首下与返回证据。服务资源总览与容器、套件快捷入口存在范围重叠 | 保留三项快捷路线及当前已验顺序。后续若要收拢维护入口，先比较总览到容器与套件的实际步数。 |
| 事项 | 关注页已有只读检测，待办和历史使用同步数据。实机无可用待办样本时无法验证详情回焦 | 继续验证有现存真实待办时的返回和无数据时的可操作焦点。 |
| 我的 | Debug 会员开关占首屏高位，显示与媒体偏好混在通用设置，根页断开和连接管理重复。播放器设置仅为绘制服务状态再次扫描 NAS | 首组收拢影音与显示，后续依次为连接与同步、账户与支持。调试开关由 Plus 内页提供，断开由连接管理统一确认。播放器设置提供连接管理的跳转，独立媒体授权状态与入口放在连接页。 |

焦点验收按顶栏进入常用控件、进子页、原路 Back 顺序进行。应给每个根页明确的焦点去向，保留独立可用的连接和阅读路线。 [Apple tvOS 设计](https://developer.apple.com/design/human-interface-guidelines/designing-for-tvos) · [Apple TV 焦点交互](https://developer.apple.com/documentation/uikit/about-focus-interactions-for-apple-tv)

## 源码与编译

- 设置分组、连接页和播放器设置使用 `tvos/NastartTV/Sources/TVNASViews.swift`。原生遥控回归更新于 `tvos/NastartTV/UITests/TVLaunchTests.swift`。连接页读取现有保存授权索引，计数只表示本机保存的授权。
- 通用 arm64 tvOS 27.2 Debug 与 Release 无签名编译通过。Debug 编译完成于 2026-12-14 13:20:35 +0800，主程序 SHA-256 `0d6df56c29caa63f5edcde9b243bf160bc2e68681fbf340fa6a0b566c634cd3a`，Debug 动态库 `94b7584dbcedb5c84c548967a2fde251b7dae7eb37e38dac232278429a715a6d`。Release 编译完成于 13:22:00 +0800，主程序 `f2090d17c0f1adbe301ce532855d166de0495f45f8400ba87b6615779ea9cb9d`。
- Apple TV 4K（第三代）tvOS 27.2 模拟器 142 项单测和 11 项定向 UI 全部通过。UI 覆盖网格和栈列进入播放器、启动台设置往返、播放器到连接管理两级 Back、NAS／Jellyfin 原生取消返回，以及启动台、设备和事项回归。已查看两种布局截图。ISO 音轨切换单测内记录了 SwiftUI 发布时机警告，详见原始日志。本批模拟器已清理。
- 原始构建日志、Debug 产物和模拟器记录保存在本机私有目录 `~/Library/Logs/nastart-tv-settings-review.naqW3k`。本批未生成真机安装包，上一签名包 `0e4aa960…` 早于本轮源码。

## 交 Muse

工作区 `/Users/lagransun/workspace/Nastart`。用完整工作树重建并验证 Apple TV Debug 签名，记录源码、构建时间、ZIP 与二进制 SHA-256。现场核对 Apple TV 型号、系统、设备标识与在用包，保数据覆盖安装，正常无参数启动，保存关键偏好核验与启动证据。

用实体 Siri Remote，在清流深色和栈列看「我的」首个 Down 是否到播放器。依次检查外观及启动台设置进入与 Back、播放器 → 连接管理 → 两级 Back、连接管理的 NAS 断开确认取消，以及当前已保存影音授权显示是否一致。现场有真实待办时核待办详情返回，有可用真实续播时核起播并返回原卡。列表自然发生变化时才核相邻卡回焦。遇到失败回传包哈希、设备系统、主题、遥控按键序列、失焦前后截图或录屏及相应时刻。连接确认取消后核对登录仍在。

## iPhone Duo 评估

建议纳入通用 iOS 端的兼容范围。在展开后浏览海报与详情、边看边调整进度、搜索时使用系统多任务，都是本应用已有的典型路径。继续使用当前 iOS 目标和自适应布局，既有 iOS 16 最低版本继续独立验证。Apple 说明，iOS 27.1 SDK 或更新版本编译的应用在两屏可使用全屏空间，同时需要适应标准工具栏与标签栏的垂直布局。 [Apple 适配指南](https://developer.apple.com/iphone-duo/prepare/) · [Apple iPhone Duo 设计](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)

Apple 的 App Store Connect 规格列出，自 2027 年 4 月起，使用 iOS 27.1 SDK 或更新版本的 App 需要提供 iPhone Duo 截图。当前 SDK 已在该范围内，发布准备应纳入实际窗口尺寸验证及商店素材。 [App Store Connect 截图规格](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)

| 仓库证据 | 优先验证 |
| --- | --- |
| `AppTabRootView` 为 iPhone 保持稳定的 `TabView` 与各页导航栈，iPad 的系统侧边栏由设备类别选择 | 同一场次检查折叠、展开及系统多任务切换，确认标签选择、文件或媒体详情及返回位置留存。 |
| `SearchKeyboardObserver` 用 `UIScreen.main.bounds.height` 估算搜索页的键盘重叠 | 折叠切换及并排窗口下核实搜索焦点、结果列表和安全区。适配时以实际视图或窗口坐标计算覆盖范围。 |
| `NastartStackedPage`、启动台栈列及共享剧集详情部分双栏受 `.pad` 限制，播放器方向逻辑也区分 iPhone／iPad | 先验紧凑外屏与宽内屏，再按实际可用空间评估双栏。保持导航和播放会话连续，检查首帧、字幕、队列、MiniPlayer 与安全区。 |

本机 Xcode 和 iOS SDK 均为 27.2，项目 `TARGETED_DEVICE_FAMILY=1,2`，最低 iOS 16.0。CoreSimulator 有 iPhone Duo 设备类型，其元数据要求最低 27.1，已安装 iOS 运行时只有 26.5 和 27.0。用 27.0 创建 Duo 返回 `Incompatible device`。当前结果为源码评估，Duo 内外屏与折叠交互待 iOS 27.1 或更新的模拟器或真机。 [Apple Device Hub 折叠操作](https://developer.apple.com/documentation/xcode/interacting-with-your-app-in-device-hub) · [Xcode 27.2 发行说明](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes)
