# 网页跟进修复真机窗口复核

2026-12-19 CST。MacBook 当前完整工作树 HEAD 为 840cbbfa85097fcba68008309717a32892939b79，[修复与前批模拟器回执](CODEX-2026-12-18-JELLYFIN-RANGE-AND-NAVIGATION-FOLLOWUP.md)的增量已在树中，反向核验通过。与早先 iOS 签名输入的差异只有两份新增 Muse 交接。现有部署及构建无需重复。

## 安装与产物

- 本机 12 月 18 日 18:28:58 CST 独立签名产物曾于 18:30:05 覆装 iPhone 13，偏好逐字节相同。主程序 SHA-256 为 61faa48afe36398163f703ff1baafc241e59f5e75552ab2869cf1e8df2965962。此后有更新的安装，旧包仅用于定位中断时点。
- 当前 iPhone 13（iPhone14,5，iOS 16.3.1，USB）与 iPad A16（iPad15,7，iPadOS 27.2.1，USB）的版本 0.1.0 (1)、描述文件状态和安装路径均与[Muse 手机和平板回执](MUSE-2026-12-18-AX-REVERIFICATION.md)匹配。该回执归属 20:02:16 构建的签名包。本机对应 App 主程序 SHA-256 重算为 9d439ae99a7bdcc17d121b25f5243c6ff899f31d1286553fd25cf4d27f6a5c2f，严格深度验签通过，描述文件覆盖两台设备。设备身份根据安装路径和回执关联，未从设备直接读取可执行文件。App 位于本机 Xcode DerivedData 的 Nastart-gkhgwmnbjjwztqefkovauifohula/Build/Products/Debug-iphoneos/Nastart.app。

## 窗口核查

- 上次中断发生在 fixture 启动阶段。Mac 临时 HTTP 服务已退出，服务请求数为 0，未留有本轮拥有的 WDA 会话、AX 步骤或浏览器截图。已按 PID、完整命令和目标标识停止遗留的本轮 syslog，私有源日志保留。
- 续跑时 iPhone 13 和 iPad 均解锁、前台均为 Nastart，8168 与 8170 分别仍有 WDA 会话。两会话均没有本任务的身份记录。未接管现有会话、启动测试或再装包。后续从同一服务两页、页内历史、表单空白与编辑相同下拉、取消、关闭和原生边缘返回接续。iPad 真双 App 分屏和 VoiceOver 实听须现场操作。
- Apple TV 4K 第三代（tvOS 27.2）仍在局域网连接，[Muse 设备回执](MUSE-2026-12-18-IPHONE18-LATEST-INSTALL.md)记载 20:24 已覆装。本轮仅待现场实体遥控焦点，未更新或发送遥控输入。iPhone 18 Pro Max（iOS 27.3）目前通过本机局域网被发现，无法确认用户原外地蜂窝环境，未在该手机发起测试。
- 如可在外地蜂窝协助 Jellyfin 取证，从同一影片、同模式、同一起点、相同音轨和字幕分别播放两次。每次记开始、可辨首个画面和退出时间，第一次正常退出后再重播。设备诊断按两个时间窗配对；家庭 Wi-Fi 证据继续单列。

本轮私有核验留在 ~/Library/Application Support/Nastart/DebugEvidence/2026-12-18-navigation-followup-device/。没有产生新网页实机通过项。勿把前批模拟器或旧签名包的 WDA 动作计入当前包复验。
