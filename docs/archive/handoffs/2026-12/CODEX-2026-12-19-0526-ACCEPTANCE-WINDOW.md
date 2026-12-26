# 05:26 授权后的实机窗口核对

2026-12-19 05:27–05:30 CST。沿用当前完整 Nastart 工作树，HEAD 840cbbfa85097fcba68008309717a32892939b79。读取[两页夹具与 Range 交接](CODEX-2026-12-19-ACCEPTANCE-PREPARATION.md)，确认既有工具和三个 Range 存档均在。未改变软件源码或设备配置。

| 设备 | 核对结果 |
| --- | --- |
| iPhone 13（iPhone14,5，iOS 16.3.1，USB） | 已配对、已解锁。现装 0.1.0 (1)，安装路径与 Muse 回执一致，描述文件有效。当前 WDA 会话与 04:47 时一致，归属为本轮之外。 |
| iPad A16（iPad15,7，iPadOS 27.2.1，USB） | 已配对、已解锁。现装 0.1.0 (1)，安装路径与 Muse 回执一致，描述文件有效。当前 WDA 会话与 04:47 时一致，归属为本轮之外。 |
| Apple TV 4K 三代（AppleTV14,1，tvOS 27.2） | 局域网已连接，现装 com.changliwen.nastart.tv 0.1.0 (1) 的安装路径与 Muse 回执一致。实体遥控及回焦现场不可观察。 |
| iPhone 18 Pro Max（iPhone19,7，iOS 27.3） | 此次 CoreDevice 报局域网已连接。未核到原外地蜂窝场景，该支线未发起播放或设备操作。 |

iOS 对应本机签名包主程序 SHA-256 为 9d439ae99a7bdcc17d121b25f5243c6ff899f31d1286553fd25cf4d27f6a5c2f，tvOS 为 d0e724ef7bf59a13df9150547af1868aab2f07902de199a2ab151b68e1d21f8a。两包本地严格深度验签通过，描述文件覆盖对应设备。安装身份通过安装路径与 [Muse 装机回执](MUSE-2026-12-18-IPHONE18-LATEST-INSTALL.md)关联。

两台移动设备待原操作者释放会话后再继续两页夹具。已确认上次本轮所有的临时 HTTP 夹具、日志采集 PID 均不在运行，夹具请求数为 0。本次未创建临时服务、未新建或终止 WDA 会话、未重装，未产生新的实机测试截图或通过项。iPad 双 App 分屏与 VoiceOver 实听需要现场操作者。iPhone 18 外地蜂窝补证按同片、同起点、同实际模式与轨道首播及正常退出后的重播分别记开始、可辨出画及退出时间，再从同窗诊断对齐。仅在 LAN 无响应再次出现时补已有授权的同窗服务端日志。

私有核对目录为 ~/Library/Application Support/Nastart/DebugEvidence/2026-12-19-navigation-0526/。原设备标识与会话记录仅留在该目录。
