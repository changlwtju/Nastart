# Nastart 界面一致性第一批：外观、许可和连接欢迎

## 设计依据

[Claude 双端真机报告](MUSE-2026-12-14-CLAUDE-UI-DESIGN-REVIEW.md) 体现的不是统一圆角，而是有意保持标题／正文／说明层级，一次只有一个主要任务，分组靠留白与可预测的边缘，选择器与较长表单各走合适容器。同台 iPad 横竖设置页组宽约 548 pt，预览尺寸不随画布等比拉伸。两台 Claude 版本不同；没有把布局与版本差异混为一谈。此次不重测 Claude 登录和认证，也不扫描私人聊天。

## 实现及边界

- [MineView](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)：外观将显示/语言、启动台设置、海报预览控制分开；辅助字号里主题当前值另起一行，动作箭头仍在原侧。主题预览先说明正在看什么，再展示同样的可操作示例；「正在使用」改成有勾的状态文字，不再像主要按钮。栈列宽屏内嵌路由保留仍在栈内的父视图，隐藏父视图不参与触控与可访问操作，不改变原生窄屏 push 或 Plus 门控。
- [ThirdPartyAcknowledgementsView](../../../../ios/Nastart/Nastart/Features/Mine/ThirdPartyAcknowledgementsView.swift)：本地说明从固定底栏移入可滚动列表，允许完整换行，辅助字号下把版本与许可元数据改为上下排。文字内容、许可材料及本地只读路径不变。
- [LaunchpadConnectionViews](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)：未连接欢迎页内容最大宽度由 760 收至 460 pt，标准页标题更克制，启动按钮保留唯一主入口，安全说明允许完整换行。未改发现、表单验证、会话、密码、连接端点或证书策略。没有把 Claude 的第三方登录搬过来。
- [OfflineMediaUITests](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)：增加免费流光预览返回原卡和位置、不直接应用的检验，以及辅助字号下许可证本地说明、详情、返回原列表验证。
- 新增长期 [UI 一致性验收表](../../../testing/UI-CONSISTENCY-MATRIX.md)。表中待测不是通过。未改公共色板、NAS/DSM、StoreKit 商品、偏好、证书、CarPlay、tvOS 或播放路径；没有签装、更新真机或修改真实数据。

## 现场最小接续

使用该完整工作树生成 iOS Debug 候选，逐台核实身份并保留数据覆装（若获装机授权）。在授权窗口中，iPhone 窄屏和 iPad 横/竖/实际窄窗各验证「我的 → 外观 → 启动台主题 → 流光预览 → 返回原卡 → 外观」，确认实际主题未被误改；用大字号检查主题当前值、许可列表长版本/许可与本地说明，打开许可详情后回原列表。无设备窗口可继续离线验证；不要退出当前真实 NAS 来重造欢迎页，使用隔离入口或尚未绑定的测试状态。另开原生 VoiceOver 窗口；不得将 XCTest 的可命中结果当读屏通过。

## 验证结果

- Xcode iOS Debug build-for-testing 成功。iPhone 13 模拟器两条外观路径通过（栈列回程、免费流光不得直接应用且回原卡位置）；最终可滚动许可说明/详情往返另跑通过，并检查了大字号实屏。较早固定底栏的检查发现说明可在 AX 查到但视觉被截，已改用最终可滚动说明。
- iPad A16 27.0 模拟器两条外观路径通过，日志确认实际走单栏 push；不要把设备类型等同已验证宽屏嵌套路径。最终可滚动许可说明/详情往返另跑通过。现装真机、iPad 宽窗分栏、入口实际焦点、原生读屏及未连接欢迎页实屏仍待验证。
- 文档链接与差异空白检查通过；未签装，未推送。
