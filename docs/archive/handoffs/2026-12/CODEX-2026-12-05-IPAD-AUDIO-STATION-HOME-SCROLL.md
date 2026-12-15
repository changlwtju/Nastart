# iPad Audio Station 首页纵向滚动

新版真机回执和扩展到 40 张专辑的回归见[后续接续](CODEX-2026-12-05-AUDIO-SCROLL-AND-ARTWORK-DIAGNOSTICS.md)。

## 现象和定位

用户在 iPad A16、iPadOS 26.6、Nastart 0.1.0 (1) 上观察到，首页从正文空白或推荐封面向上拖，推荐专辑和我的歌单保持原位，视窗下方的我的专辑仍未露出。收起侧栏后结果相同。统计卡打开的完整 20 张专辑列表可到《JAY》再回顶部。DSM SPK Agent 已扫码配对。

在隔离 iPad A16（iPadOS 27.0）上通过生产 Audio Station 首页、适配侧栏的生产 Tab 根视图和 20 张合成专辑复现。纵向两种起手位置测量「我的歌单」的屏幕坐标，两次都只移动 0.5 pt。宽屏的 `nastartReadableWidth()` 通过 `GeometryReader` 测量宽度。它原先位于纵向 ScrollView 的内容栈内，父视图的纵向提案未指定高度，导致卷动容器拿到的是几何视图的理想高度，正文可以画出但无法贡献完整内容高度。

候选将这一修饰器移到 ScrollView 本身，阅读边距由视窗计算，内容栈用实际高度参与滚动。单改该位置后，正文空白起手位移 303 pt、推荐封面起手位移 151 pt，并可到「我的专辑」和返回顶部。保留推荐卡横向手势、两条横向书架、完整列表、队列和续播入口。Agent 复制命令与配对设置沿用当前工作树。

## 文件和验证

- `AudioStationLibraryView.swift` 调整修饰器位置并提供隔离数据注入。
- `AudioArtworkAppearance.swift` 为推荐封面提供可重复定位标识。
- `AppTheme.swift`、`OfflineUIScenario.swift`、`OfflineMediaScene.swift` 提供隔离启动和本机内存响应。
- `NastartUITests/OfflineMediaUITests.swift` 和工程、共享 scheme 注册原生滑动回归。施加真实模拟器触控并读取屏幕位置。
- 对照原始报告为 `ipad-baseline.xcresult`，仅调整宽度修饰器的报告为 `ipad-width-only.xcresult`。控制组不使用已配对账号。
- 使用滚动容器实际偏移量复测时，iPad 横屏正文／封面分别移动 221／99 pt；展开和收起侧栏的两个运行窗均为 251／99 pt。iPhone 17e 竖屏同样两种起手移动 286／99 pt。两个机型的横向专辑架和完整列表均验证到 `JAY` 再回首项。原始记录位于 `/tmp/nastart-webdav-followup.1olLoO/`，包括 `ipad-audio-native-offset.xcresult`、`ipad-audio-verified.xcresult` 和 `iphone-audio-current.xcresult`。
- iPad 竖屏常规高度能够容纳夹具的首页内容，初次测试无滚动位移。竖屏溢出检查将隔离夹具视窗限定为 700 pt，正文和推荐封面位移 265／95 pt，均能到「我的专辑」再回顶。独立报告 `ipad-portrait-current.xcresult` 通过。
- 模拟器的 17 项播放队列、21 项音频歌词和 5 项音频／相册回归通过。Apple TV 的旧续播位置、从头、队列顺序及两层返回也通过。实际 Agent 配对由用户之前已验证。

## Muse 真机复验

> 从 `/Users/lagransun/workspace/Nastart` 的完整工作树构建并按设备逐台核实签名包。由 Muse 在 iPad A16 保数据覆装，保留已配对 Agent。启动台 → 存储与媒体 → Audio Station。横屏分别在侧栏展开和收起时，从正文空白和推荐封面各做一次纵向拖动，记录「推荐专辑／我的歌单／我的专辑」的坐标和录像，滚到我的专辑后回顶；竖屏重复。横拖推荐封面与我的专辑架，确认只翻动横向内容。进入「20 专辑」，滚到《JAY》再回列表首项。任选已有续播音轨核继续、从头、队列与返回。用 iPhone 做主页面滚动对照。如失败，回传系统、ZIP 和主程序哈希、姿态、侧栏状态、起止坐标和可见位移。
