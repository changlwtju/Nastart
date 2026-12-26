# 12 月 17 日 Navidrome 已保存端点与队列编辑删除

工作区 `/Users/lagransun/workspace/Nastart`，HEAD `840cbbfa` 加当前完整未提交工作树。Muse 的 `cc1cefd9…` 包在 iPad 横竖屏和 iPhone 13 上验证了队列时长列三态 0.0 pt 变化，也登记了本批两项观察。 [Muse 队列复验](MUSE-2026-12-17-QUEUE-EDIT-REVERIFICATION.md)

## Navidrome 服务详情

媒体概览按同时含 DSM 主端点、备用端点的服务记录匹配已有登录。服务详情原来只将 DSM 当前路由首选端点传给 `NavidromeStore`。该 store 会在精确端点下查找登录，所以已有备用端点登录时仍可能进入表单。

`LaunchpadMediaLibraryViews.swift` 提供 Subsonic 库端点选择，`LaunchpadLayoutViews.swift` 复用它列举媒体概览中的已知路由。`LaunchpadServiceDetailViews.swift` 在服务详情入口记录实际库端点，并为 Subsonic 启用只读配置查询。当前服务的主路由和 DSM 绑定的备用路由可以跨协议、端口和已绑定主机。独立实例及显式指定的独立端点各用自己的登录。连接使用拥有登录的原 URL，原协议、显式端口、证书策略、偏好和钥匙串记录保持。`NavidromeLibraryView.swift` 在既有登录检查结束后显示未登录表单。

`TaskNotificationTests.swift` 覆盖同主机跨协议端口、同一服务记录的域名代理、独立服务记录、未登录及显式独立端点。另检查查询旧格式端点配置时不迁移偏好。

## 队列编辑

原有编辑模式提供重排手柄，删除通过行尾左滑调用模型。`NowPlayingListView.swift` 在每行前方加 44×44 pt 的减号按钮，AX 标识 `playback.queue.remove`，可访问名称带曲名。两个入口均调用 `FolderPlaybackSession.remove(id:)`。单曲队列也可编辑并删除最后一项。时长仍以列表窗坐标固定右沿。英语和简体中文 `Localizable.strings` 提供带曲名的删除标签。

`MediaPlaybackQueueTests.swift` 通过现有会话删除 API 检查非当前项保持、当前项推进、清空停止。`OfflineMediaUITests.swift` 检查三态时长列、按钮与时长列分离、编辑 10 秒时进度、退出编辑的顺序、删除非当前项及唯一项。

## 离线验证

Xcode 27.2 构建 iOS arm64 模拟器测试与通用无签名 Release 均通过。iPad A16 与 iPhone 13 模拟器均为 iOS 26.5。队列和端点定向结果为 32 项单测与 5 项界面测试全过，A1–A7 守卫另有 13 项界面与 1 项对比度单测全过。长许可首段查询为 iPad 1.40 秒、iPhone 13 1.37 秒。回退条目标识在合成条目上可定位。本轮真机仍以原回执为基线。

| 窗口 | 三态时长字形右沿 | 最大变化 |
| --- | --- | --- |
| iPad 横屏 1180×820 pt | 965.5／965.5／965.5 pt | 0.00 pt |
| iPad 竖屏 820×1180 pt | 632.0／632.0／632.0 pt | 0.00 pt |
| iPhone 13 竖屏 390×844 pt | 302.33／302.33／302.33 pt | 0.00 pt |

按原截图缩放到窗口坐标，三个窗口的减号、时长、重排手柄分离。iPhone 13 同运行时旧版截图的时长同为 302.33 pt。首轮 iPad 竖屏夹具断言了中等高度面板外的行，新会话单测也缺少已就绪的渲染器连接。修正这两处测试前提后重新编译并重跑完整定向集合，首轮原始日志保留。

本机证据目录为 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-17-codex-navidrome-queue-delete/`。入口为 `verification-summary.md`，保留两端原始输出、结果包、三态图、像素量测、源码清单及无签名 Release 二进制指纹。

## 真机复验

在获准窗口由 Muse 用当前完整工作树打包并核查设备、源码和签名包身份，保数据覆装。iPad DSM 保持现有局域网地址和显式端口，并复核实际会话。iPad 在两处入口打开 Navidrome，核对同一已登录账号、原库可见且无需输入凭据。iPhone 13 保持已有未登录状态，两处入口分别确认。编辑队列时按 iPad 横屏、竖屏、iPhone 13 采集三态截图和 AX，核对时长右沿差 ≤1 pt、减号与时长／手柄分离。

使用验收专用多曲目队列，进入编辑后暂停等 10 秒，核曲目、进度及顺序。先删非当前行核保持，再用等价队列比较减号和左滑删除当前行的后继或停止行为，最后检查最后一行删除后的停止。异常回传设备与窗口、包 SHA-256、脱敏端点及登录界面、三态像素和 AX、删除前后顺序和进度。A1–A7 通过记录沿用，未能实际采集的 A6 条目继续登记。
