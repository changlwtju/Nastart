# tvOS 栈列剧集焦点框行尺寸

接 [Muse 真机回执](MUSE-2026-12-14-FINGERPRINT-TV-SERIES-PLUS-DEVICE.md)。从 `/Users/lagransun/workspace/Nastart` 的 `9f6f095ceeb5` 加完整未提交工作树接续。本批只处理电视栈列剧集右栏的单集按钮。

后续真机验收已登记。签名 Debug `09bad7d9…` 在 Apple TV 4K、tvOS 27.2 的真实 36 集季验证第 2／3 集完整焦点框以及软件遥控两级回焦。实体 Siri Remote 单独待验。 [本轮设备回执](MUSE-2026-12-14-TV-STACKED-EPISODE-FOCUS-ROW-DEVICE.md)

## 真机基线与修正

- Apple TV 4K、tvOS 27.2、深色栈列、签装 Debug `8ca4c9f0…`。真实 36 集长季，脱敏同窗日志显示右栏面板高 4052 pt，单集按钮高 96.33 pt、内标签 150 pt、封面 126 pt。标题和封面的顶边分别伸到按钮上缘之外约 10.8／14.9 pt。未聚焦文字完整，聚焦线穿字。此前软件遥控按 Back 回原集和再回原海报已通过。
- 垂直滚动内的单集 `VStack` 在高度受限时给各行较小的可用高度。通用电视按钮样式的最小高度允许外层尺寸随提议收缩，内部封面和文本仍按自己的尺寸排版。焦点描边原来使用压缩后的样式边界。现在右栏单集按钮整行按内容的理想高度布局，保留横向可压缩与换行。完整内边距后的标签是焦点与命中区域，沿用原选集、标识和 Back 路径。
- Debug 的 `--stacked-episode-layout-trace` 记录 `panelOffer`、`buttonOffer`、`button`、`focusFrame`、`label`、`title` 和 `artwork`，只含行序号、提议与实际尺寸、坐标及焦点。普通启动沿用原路径。仅离线夹具用 `--offline-stacked-series-bounded-proposal` 给完整 36 行面板提议 4052 pt，普通启动与真机诊断不注入高度。

## 离线复现与构建

本机证据在 `/Users/lagransun/Library/Logs/nastart-tv-episode-focus.Rimxfw`。tvOS 27.2 4K 模拟器自然布局下原来的 36 集仍能给按钮 198 pt，不能复现真实压缩。加入 4052 pt 提议后，修正前右栏 `VStack` 向第 2／3／36 行各提议 96.33 pt，按钮接受了这个高度，标签仍是 150 pt。第 2／3 集标题、封面顶边相对按钮分别是约 −10.83／−14.83 pt，与旧真机尺寸吻合。`bounded-before` 用例在第 2 集尺寸断言失败。

`bounded-after` 同一 4052 pt 提议下，面板按 7712 pt 排版。36 行各高 198 pt，焦点框与按钮边界误差 ≤0.5 pt，内标签、标题、封面都在框内，相邻行保留 14 pt，第 36 行仍在面板内。定向用例验证第 2→3→2 集焦点与可操作、确认打开第 2 集、Back 回第 2 集、再 Back 回原海报。证据见 `geometry-summary.txt`、`bounded-after.xcresult`、`screens/episode-3-focused.png` 和 `screens/episode-2-after-return.png`。真机上游约束的具体来源留给下一次带提议日志的现场核对，这次定位与修复针对可重现的按钮接受过小尺寸。

Xcode 27.2 通用 tvOS arm64 Debug 07:17:13 北京时间构建通过，内嵌依赖核对通过。无签名候选 `TV-unsigned/NastartTV.app`。主程序 SHA-256 `7ea1be3bea2dec0323fa679cd60f84712f82b540cea5eb328a757941fe52b5ce`，Debug dylib `016173441d0dd67bb283af36a604061339f661ccfc31a2c9ceff905778c13b5f`。

## Muse 复验

从当前工作树核签装身份与现装包，沿原配对、签名及保数据覆装流程。Apple TV 4K 深色栈列，先普通启动，打开授权 SMB 的同一剧集第 2 季，实体 Siri Remote 在第 2、3 集之间上下聚焦，分别取实屏。检查焦点框包住标题与封面，按确认进第 2 集详情，Back 先回第 2 集、再回原海报。只针对新候选确认这条路径。若边框或命中仍异常，加 `--stacked-episode-layout-trace` 对齐同帧面板提议、行及焦点框，再恢复普通启动。回传系统、签名主程序和 Debug dylib、电视输出、菜单状态和脱敏实屏。已过的指纹、iPad、DSM、播放与设备边界按原回执沿用。
