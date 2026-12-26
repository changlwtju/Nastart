# 「我的」分组与主要页面间距

2026-12-18 在完整未提交工作树 `840cbbfa85097fcba68008309717a32892939b79` 接续。用同一台 iPhone 13 模拟器的合成 Nastart 页面作前后对照。Claude 的 iPad 设置页仍缺可测样本，其点值与留白待校准。

## 源码

- `MineView.swift` 与中英本地化。账户收纳 Plus、原来仅调试版可见的模拟 Plus 开关与 iCloud 同步。偏好设置包含外观、播放器、具有管理控件的隐私与安全。帮助与关于收纳帮助及第三方许可。NAS 连接独立显示断开入口与恢复状态，保留确认对话框、危险样式和既有会话处理。
- `AppTheme.swift` 将原生导航下缘到内容、节头到卡片、相邻大卡和区块的布局间距分别设为 16、8、16、18 pt。功能页 List 使用紧凑节头以消除系统默认大节头与区块间距的叠加。导航栏使用原有安全区，系统子页与普通列表仍用各自的间距。保留 56/68 pt 行高守卫和已有 16 pt 子页上边界。
- `LaunchpadView.swift` 和 `LaunchpadLayoutViews.swift` 给启动台主卡与主要区块接入公共间距。`DevicesView.swift`、`TasksView.swift` 将设备/事项接入相同节奏，事项顶部筛选保留单个上边界。`MineView.swift` 和 `LaunchpadMediaLibraryViews.swift` 将外观、播放器设置、视频库落地和回退详情接入同一节头规则。
- `TVViews.swift` 与 `TVNASViews.swift` 让 Apple TV 的「我的」「设备」共用电视节头组件。电视节头到卡片 14 pt、区块间距 24 pt，维持原遥控焦点锚点和退回路径。
- `OfflineMediaUITests.swift` 增加同条件页面帧量测、四区入口及断开确认取消、默认字号和 AXL 可触达检查，历史顶距守卫改用新的账户节头标识。

## 前后量测

iPhone 13，390 × 844 pt，iOS 26.5，浅色清流，中文。导航栏 AX 上缘作为顶部安全区边界。文字报告采用 AX 帧，字形像素使用同尺寸截图采样。卡片间隔按前一卡片下沿到下一卡片上沿，跨组时包含区块留白和节头。

| 边界 | 修改前（pt） | 修改后（pt） |
| --- | ---: | ---: |
| 导航栏上缘至「我的」标题 AX 上缘 | 11.67 | 11.67 |
| 「我的」标题 AX 下缘至首节头 AX 上缘 | 37.67 | 37.67 |
| 「我的」、设备、事项导航下缘至各页首节头或筛选 | 16.0 | 16.0 |
| 我的首组标题末行像素至首卡上缘 | 11 | 13 |
| 我的默认字号跨组卡片间隔，含节头 | 80.0 | 46.0 |
| 我的 AXL 跨组卡片间隔，含节头 | 82.0 | 68.0 |
| 启动台 NAS 摘要卡到存储媒体入口卡 | 18.0 | 16.0 |
| 事项筛选下缘至首卡上缘 | 6.0 | 8.0 |

原始截图、结果包、量测及验签均保存在 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-18-settings-spacing/`。对照图只包含离线合成数据。

## 构建与验证

- iPhone 13 模拟器分别通过常规量测、默认及 AXL 设置、分组和断开确认、WCAG 对比度和首节头几何两项单测。最初关闭失败定位到 iOS 26 确认弹层覆盖了导航栏，换用弹层外空白后复跑通过，实际没有断开连接。
- iPad A16 模拟器 UI 5/5。默认与 AXL 通过分组、确认和取消，主题画廊跨区返回、页面量测和三主题行高守卫通过。服务详情、设备、我的、外观和播放器顶距均为 16.0 pt。
- Apple TV 模拟器定向 UI 4/4，覆盖设备入口返回焦点、栈列设置跨列和连接确认返回。
- iOS 与 tvOS 均使用现有签名配置、独立 DerivedData 进行 Debug 构建，发行包标识分别是 `com.changliwen.nastart` 与 `com.changliwen.nastart.tv`，深度严格验签通过。iOS 的签名是 2026-12-18 08:33:18 CST，主程序 SHA-256 `bdc4176edb15a7a154b575358c856c2b47d594b8d62f20240a0b8f6a8a6a0d1b`。tvOS 的签名是 2026-12-18 08:32:52 CST，主程序 SHA-256 `362f215f851cdbc275047d1c947197e030f9ffb4fdafe648144d3cb424da3088`。构建时两个内容清单 SHA-256 均为 `02fcdf8d7304758c2a00d8f273c048772106f7faf7cf08691a23322efdf31ce7`。签名以后仅对原测试的弹层退出坐标做了修正，产品代码输入相同。
- 包目录分别是 `signed-ios/DD/Build/Products/Debug-iphoneos/Nastart.app` 和 `signed-tvos/DD/Build/Products/Debug-appletvos/NastartTV.app`，相对于上述证据目录。未覆装真机。
- 导航契约已完成首轮容器盘点，待审阅改动草案存证据目录 `navigation-pending.py`。没有落地导航源码或改变本批二进制。按用户最新要求先转 iPhone 13 Jellyfin 首播调查。

本轮启动台、我的、设备和事项覆盖主要共用布局。三端物理实屏及 Claude 样例点值另待现场。
