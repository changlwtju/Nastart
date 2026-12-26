# 2026-12-17 音频队列可访问性

## 修复

- `NowPlayingListView.swift` 将音频队列时长从隐藏的覆盖层移入行布局，作为独立的 `playback.queue.duration` 文本。曲目选择、减号、时长和原生重排手柄各有边界。曲目与减号在编辑态共用最小 44 pt 的内容高度，实际行边界仍来自原生 List Cell。时长右沿以列表窗口为基准，换算为行内点数以适应弹层缩放。减号及左滑继续使用原有移除接口。
- `OfflineMediaUITests.swift` 校验完整可见队列行的可操作性、控件边界、Cell 行中心和三态时长，同时校验非当前项删除、单曲删除及暂停进度保持。

## 验证

| 环境 | 验证结果 |
| --- | --- |
| iPhone 13 模拟器，iOS 26.5 | 队列 UI 2/2，队列单测 22/22。4 个完整可见编辑行对照像素分隔线，起点最大偏差 0.56 pt，行高最大偏差 0.04 pt。截图三态时长右沿 Δ 0.0 pt。 |
| iPad A16 模拟器，iOS 27.0 | 横、竖屏队列 UI 2/2，分别校验 5、7 个完整可见编辑行。时长、减号、手柄可操作。两种方向的截图三态右沿 Δ 均为 0.0 pt。 |
| A1–A7 定向守卫 | iPad A16 模拟器 6 项 UI 通过，含默认与 AXL 画廊、许可返回和长文本、流光媒体与 Jellyfin 搜索返回、三主题行高和顶距。采样顶距 16.0 pt，56/68 pt 行高守卫通过。最终源码另通过对比度 ≥4.5、GPL 段落重组和首节布局 3 项单测。 |

初轮窗口坐标与行内坐标混用，iPhone 截图右沿偏差 2 pt。中间版命名坐标在 iPad List 行宿主中未跨接，且 iPhone AX 右沿仍偏差约 1.26 pt。最终版按窗口测量并换算到行内，三种窗口均通过。

## 签名包与真机待验

与前一批同一签名描述文件的 iOS Debug 通用设备包于 2026-12-17 23:34:32–23:41:16 CST 构建成功，严格深度验签通过。HEAD `840cbbfa85097fcba68008309717a32892939b79`，构建前后工作树清单 SHA-256 `bcb5a254ab2c9a539ec18a6fda0bd7846cccf6069ab3b24a227f7af4a995fab9`。清单随后新增本交接及进度记录。

主程序 SHA-256 `36a43d134df982aed0e77d8a45c7a6a85f0c8b83ed82ed310f49f855e76b3caa`。证据根为 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-17-queue-accessibility/`，包在 `signed/DD/Build/Products/Debug-iphoneos/Nastart.app`，验签记录在 `signed/verify.txt`。通过结果分别留在 `phone4.xcresult`、`pad-final.xcresult`、`guard-unit.xcresult`、`gpl-unit.xcresult`。A1–A7 UI 在 `pad2.xcresult`，其中两项队列失败为已由最终版复跑通过的中间结果。数值在 `phone-pixel-measurements.txt` 和 `ipad-pixel-measurements.txt`。

Muse 从当前工作树接续，用上述包在已释放窗口保数据覆装。iPad 保留局域网 DSM 地址及端口。iPad 横、竖屏核对完整可见编辑行的时长和减号 WDA `visible=true`、三态时长右沿 Δ≤1 pt 及控件分离。iPhone 13 用截图分隔线逐行核对 Cell 的 top 和 height，偏差各 ≤1 pt。复核暂停进度、删当前与删非当前；同轮可实听 VoiceOver。保留截图与同帧 XML，标注设备、系统、方向、字号、包 SHA、行坐标和差值。当前轮证据为模拟器，WDA 真机结果及 VoiceOver 实听待现场。
