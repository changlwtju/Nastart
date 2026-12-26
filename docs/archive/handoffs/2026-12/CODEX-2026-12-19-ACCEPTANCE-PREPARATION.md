# 网页真机夹具与 Jellyfin Range 复盘工具

2026-12-19 CST。接续 iPhone 13 与 iPad 已装的 Muse 签名包 `9d439ae9…`，Apple TV 现场包为 `d0e724ef…`。本轮处理本机工具与现有证据，真机操作仍归 Muse 的独占窗口。 [窗口回执](CODEX-2026-12-19-FOLLOWUP-PHYSICAL-WINDOW.md) · [Muse 装机回执](MUSE-2026-12-18-IPHONE18-LATEST-INSTALL.md)

## 网页历史与表单

从项目根运行两页网页夹具。默认监听回环。供真机访问时，传本机同网的私有 IPv4 地址，命令在终端保持前台，打印分配的 URL。 [夹具源码](../../../../scripts/web_navigation_fixture.py)

```bash
python3 scripts/web_navigation_fixture.py --bind "$NASTART_TEST_MAC_LAN_IPV4" --seconds 420
```

通过原入口临时加入名为「导航验收夹具」的服务，将打印的 URL 填为地址。打开第一页，点 `Next fixture page` 至第二页，验证 WebKit 页内后退、前进和独立关闭。另开串流表单，用同一个下拉动作比较空表单与输入测试地址后的行为，最后显式取消。完成后只删除本轮创建的临时服务，并结束该终端命令。夹具到时会主动停止监听，只提供两页固定 HTML 与页面计数，便于判断请求有没有实际到达。

本机烟测验证两页 200、未知路径 404、两页计数、到时端口关闭及非指定地址拒绝。回环验证未覆盖真机至 Mac 的局域网连通性。前一轮中断遗留的原始日志保存在本机。

## Range 报告

现有 `playback_phase_report.py` 生成 `startupRangeAttempts`。以路由选定至首个内部播放时钟间发出的请求为范围，先遇 seek 或换路由则截断发起窗口。无内部首帧时注明观察截止。按 trace、transfer ID、上游任务序号关联迟到的指标与完成事件。记录字节范围、首正文、响应头、实际收到字节、连接复用和观察到的取消。缺失时间继续留空，内部时钟和实屏独立。syslog 覆盖检查逐行读取，保留首末时间。 [报告源码](../../../../scripts/playback_phase_report.py)

```bash
python3 scripts/playback_phase_report.py "$NASTART_PRIVATE_PLAYBACK_WINDOW" --output "$NASTART_PHASE_REPORT"
```

46 项报告单测通过。真实存档回放复算同片首播与重播的头段 **195／15 ms**、尾段 **34／535 ms**、回读 **53／1,883 ms**。LAN 无响应样本仍明确记录零正文、未观察到响应头、主动取消及首字节时间未知。用约 1.94 GB 的中断日志验证流式读取，单次报告最大常驻内存约 26 MB。没有访问 Jellyfin 服务端或启动新一轮媒体请求。 [原时序交接](CODEX-2026-12-18-JELLYFIN-RANGE-AND-NAVIGATION-FOLLOWUP.md)

## iPhone 13 已存间距证据

复核 Muse 当晚恢复默认字号后留存的 `font13_after_nastart_*.xml`。390×844 pt、流光。启动台的 NAS 摘要、我的页「账户」节头均从 y=107 pt 开始，原生栏下缘 y=91 pt，两处净距 **16 pt**。启动台摘要下缘 y=175 pt，「存储与媒体」上缘 y=191 pt，卡间净距 **16 pt**。我的页四区标题在同一棵 AX 树中，外观、播放器、隐私、帮助及许可行均记录为 57 pt。这是两页存档的 AX 几何核查。像素字形、全主题全字号、iPad 系统分屏、VoiceOver 实听及 Apple TV 实体遥控仍待现场。

两页原始证据位于本机 `DebugEvidence/2026-12-18-iphone13-font/`。本轮私有报告相对路径为 `DebugEvidence/2026-12-19-acceptance-preparation/` 下的 `public-first-result.json`、`public-replay-result.json`、`lan-replay-result.json`。
