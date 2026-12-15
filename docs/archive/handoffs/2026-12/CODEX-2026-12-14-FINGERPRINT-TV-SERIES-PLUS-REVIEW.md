# 容器指纹白名单、电视剧集绘制与 Plus 体验评审

2026-12-14 · `/Users/lagransun/workspace/Nastart` · 从 `9f6f095ceeb5` 加完整未提交工作树接续。设备身份和回执沿用前轮。 [收藏与容器真机](MUSE-2026-12-13-STACKED-CONTAINERS-AND-TV-CATEGORY-DEVICE.md) · [剧集首轮真机](MUSE-2026-12-14-FINGERPRINT-STACKED-UI-AND-SERIES-BATCH3-DEVICE.md) · [字号与标题真机复验](MUSE-2026-12-14-SERIES-DYNAMIC-TYPE-AND-TV-CLIPPING-DEVICE.md)

## 记录收口

- 电视真机「收藏 1 ✓」单行、iPhone 窄屏容器返回、Mac 软件遥控容器横切与两级焦点返回通过，沿用。iPhone 授权 SMB 非首屏海报进入多季剧集、选季及返回原海报通过。iPad 真实横屏选季、同页字号 3→10→3、真实前台 375 pt 窄窗及左平铺 585 pt 通过。返回证的是锚定原海报，像素偏移由实测单列。双 App Split View 和原生 VoiceOver 仍待现场。
- 电视授权 SMB 剧集两级回焦已有软件遥控实屏。已有间距与行高补丁在实际 tvOS 27.2 上仍出现第 2／3 集标题上缘裁切。实体 Siri Remote 仍待 Muse，实际裁切是否消失待新候选回执。
- 已迁移范围是共用网络文件媒体库的海报入口、剧集详情和选季。Jellyfin、Emby、Plex 各自的剧集详情、演员与其他页面仍按评审分批。

## 本批代码

- `ServiceWebUIProber.redactedFingerprint` 为电视展示和移动复制提供同一白名单。保留受控来源、分类和可见性原因、产品族提示、合法端口及 HTTP(S) 地址结构。URL 只保留有无子路径，网页标题只保留是否存在。Docker 标签只允许输出规范化类别或布尔值。Compose 路径、摘要、镜像引用、任意名称、网页标题原文及自定义标签值均不进入报告。内部服务识别继续使用首批独立的 Docker 标签解析规则，现有识别输入和请求路径沿用。现装前次回执仅覆盖实际样本中的 Compose 路径和摘要。
- 仅栈列电视剧集列表将圆角限制在面板背景和焦点背景，去掉列表面板与按钮标签两层内容裁切，封面仍在其自身矩形内裁剪。现有系列选择、集行动作、横切与返回使用原标识。Debug 可用 `--stacked-episode-layout-trace` 记录 `StackedEpisodeLayout` 的 `panel/button/label/title/artwork` 全局矩形、行序号和焦点，无路径、片名或帐号。正常启动不采集。单集列表上下缘与内容裁切需要实屏复核，模拟器像素与坐标单独记录。
- 主题沿用现有名称、权益和偏好。新增[Plus 体验评审](../../../design/PLUS-EXPERIENCE-REVIEW.md)，建议优先比较「编排」作为显示名，以及同数据主题预览、启动台卡片管理和两台设备同步的验收任务。清流、流光、海报网格与播放器主控继续使用原入口。

## 离线证据

Xcode 27.2，通用 arm64 Debug，未签名。构建、单测、模拟器和图片保存在本机 `/Users/lagransun/Library/Logs/nastart-plus-layout.bmNtRR`。

| 构建（北京时间） | 产物 | 二进制 SHA-256 |
| --- | --- | --- |
| iOS 05:57:20，最低 iOS 16.0 | `iOS-unsigned/Nastart.app` | `d868c8f2e9d6ebe07c692dd446a9855e7ce01775cc392094df67b0ffbfc48035` |
| tvOS 05:56:19，内嵌依赖核对通过 | `TV-unsigned/NastartTV.app` | `33f6ac112807df782b23f364619860fef50794b0133fd20465d52e4df5f646c6`；Debug dylib `3b9184a05cf13adc947753593cb2accde95a0ade7858e503f208b37073a02377` |

- `ServiceWebUIProberTests` 7/7，断言整份报告文本。覆盖合成 Compose 路径、摘要、仓库名称、URL 认证及子路径、不受信任标签，以及原始和缓存标签输出一致。
- tvOS 27.2 Apple TV 4K 模拟器 `testOfflineStackedSeriesPathSwitchesSeasonAndRestoresOriginalPosterFocus` 通过。选非首海报、切第 2 季、聚焦第 2 集、进详情再两级返回。`screens/tv-before-open.png`、`screens/tv-after-return.png` 记录同一布局，合成样本的第 2／3 集标题上缘可读；第 2 集聚焦、第 3 集未聚焦。`tv-series-frames.log` 来自测试产物的应用输出，返回稳定帧第 2／3 集按钮均高 198 pt，标题框均高 70 pt，标题顶边距按钮 40 pt，封面顶边距按钮 36 pt。实机长页和 HDMI 实屏待复验。
- iPad A16 模拟器 iPadOS 27.0 横屏，`testWideSeriesThemeComparisonUsesTheSameLibraryAndPoster` 通过。同以深色显示同一合成剧集和海报，卡片横向起点及宽度一致到 1 pt；三种主题均直接从同一海报进入剧集，只有栈列同屏显示选季与剧集。`screens/series-theme-grayscale.png` 是三张同机截图去色拼接。清流和流光在这个详情共用全幅封面和下方选季，栈列的结构差异清楚。启动台及手机窄窗的三主题价值对照仍由后续预览验证。

## Muse 接续

先核当前工作树与签装身份，按原签名、配对、账户、端点与证书策略保数据安装。电视用原授权 SMB 多季剧集的第 2 季，从未聚焦与聚焦两态实屏看第 2／3 集，进单集详情后返回，再回原海报。若仍裁切，在同一前台、字号、输出模式与相邻帧用 Debug 参数取每行边界，与实屏对齐，完成后恢复普通启动。实体 Siri Remote 单列。移动端可用同类授权服务核一次新版复制字段，电视顺手核新版展示，无需复跑容器导航。沿用已过 iPad 即时字号、真窄窗、旧分类和播放回执，双 App Split View 与原生 VoiceOver 仍独立。NAS、CarPlay、电视 Release CloudKit 和 iPhone 18 原端点边界沿用。
