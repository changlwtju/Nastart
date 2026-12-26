# 12 月 18 日队列行高与 Apple TV 无线前台复核

iPhone 13（iOS 16.3.1，USB，现装 36a43d13…）合成队列复现双行标题行。WDA XML 与元素直接 rect 均为 y=674、h=80 pt，截图分隔线中心 674.50–753.17 pt，边界顶部差 0.50 pt，行高差 1.33 pt。差值与 UIKit 内容的分数点高度经 WDA 向外取整吻合。音频队列只在编辑态向上对齐自然行内容高度到整点，选曲、时长和减号各保留原布局职责。同步将 UI 断言改为允许自然多行标题超出减号高度。

模拟器 iPhone 13 队列单测 22/22、定向 UI 2/2。iPad A16 横竖屏 UI 2/2。三端窗体截图复算三态时长右沿 Δ 0.0 pt。签名 Debug 于 2026-12-18 07:43:35–07:47:25 CST 构建，严格验签通过。主程序 SHA-256 `b17434bf36e8cb93f37a05949dd51f31d1a9ffec77b25bbb2190205d98196feb`，构建工作树清单 `3967a06918a8e7f2321aed170a27e7fc7f5bd1a1df3ce289c4eb3bf7096dcbbd`，构建清单后补交接文档。尚待 iPhone 13 新包真机复验。首轮普通启动带来事项与诊断运行时更新，终局恢复主屏，未执行事项编辑。

iPad A16 现场停在「存储与媒体」，本轮只读确认既有 DSM 局域网会话端点及偏好未变，暂候独占窗口做大字号队列。Apple TV 4K 第三代（tvOS 27.2，无线）用 CoreDevice，从隔空播放待机页激活现有 Nastart。4K 截图确认「我的」页及当前焦点，激活前后 22 项偏好一致。Apple TV 模拟器音频播放选项、重试回焦、两项暂停字幕共 4/4。Apple TV 实片起播、返回焦点、实体遥控和声音本轮待验证。

原始证据位于 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-18-device-queue-tv/`。签名包位于该目录 `signed/DD/Build/Products/Debug-iphoneos/Nastart.app`。Muse 下一次在 iPhone 13 使用该签名包保数据覆装，暂停合成队列并进入编辑，复核同一双行标题的截图行高和 WDA Cell 差值 ≤1 pt，同时复验时长三态、控件分离和暂停进度。
