# Nastart 本地 MacBook 接续

记录于 2026-12-18。工作目录为 `/Users/lagransun/workspace/Nastart`，现场 HEAD 为 `840cbbfa85097fcba68008309717a32892939b79`。交接时有 79 条已修改或未跟踪状态。源码与证据已在 MacBook 本机，换会话时直接打开完整工作树，保留已有改动。只有用户另外授权才提交、推送或装包。

## 本地执行顺序

1. 读 [项目约定](../../../../AGENTS.md)、[当前播放交接](../../../handoffs/CURRENT-PLAYBACK-HANDOFF.md)、[播放调试规范](../../../handoffs/PLAYBACK-DEBUG-RUNBOOK.md) 与 [真机远控手册](../../../development/PHYSICAL-DEVICE-REMOTE-CONTROL.md)。用 `git status --short`、`git rev-parse HEAD` 与 `git diff --check` 核对当前工作树。HEAD 或变更项数增加时先核来源，保留后续改动。
2. 优先接续 iPhone 13 的 Jellyfin 首播、同片重播与 seek 调试。达成可核验的结论或确认具体实机阻碍后，再接续导航。
3. 保留已完成的三端字号、分组和页面间距批次，沿用现有测试与构建证据。后续结果单独写入对应交接，区分真机与模拟器。

## 优先任务｜iPhone 13 Jellyfin

用户在外地蜂窝用 iPhone 18，观察到 Jellyfin 大视频初次起播慢、下载与 seek 速率低，退出后同片再播变快。原描述的“M”单位未经核对。当前任务只在家中的 **iPhone 13** 查找可复现的客户端差异。

### 已核对

- 12:55 CST 已用现有 USB 配对确认目标是 `iPhone14,5`、iOS 16.3.1。现装 `com.changliwen.nastart` 为 `0.1.0 (1)`，系统显示描述文件已验证。安装路径与上午读取结果一致。较早交接记载 `36a43d13…`，本次安装清单未能读取设备主程序 SHA-256，包身份置信度应按现场证据表述。
- 已有目标 USB 转发的 WDA 返回 ready。该响应仅用于工具预检，独占状态、锁定状态、应用前台和实际 Jellyfin 路由仍须现场确认。本会话未发起媒体请求、未开始播放或覆装。
- 原始设备身份、安装清单和 WDA 状态留在 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-18-jellyfin-cold-start/`，仅在本机使用。近期可参考 [S19 真机 seek 回执](MUSE-2026-12-11-PX02-FAILED-SEEK-CLOCK-DEVICE.md)。该回执的家庭 Wi-Fi、原画、KSPlayer 与 Range 证据属于历史。

### 接续操作

1. 实时确认目标 USB 身份、配对和解锁，核对是否有其他测试占用设备、WDA 或 Runner。能确认时复用已有通道与正常 Jellyfin 入口。身份或窗口不能确认就继续只读代码与既有日志分析，现场留待对应条件具备。
2. 先确认家庭网络与 Jellyfin 实际端点和直通/转码模式。用已有授权的合适大视频，从同一入口、同一账号、同一端点、同一模式做限时的本轮首播、退出后同片重播及固定位置的前后 seek。可另选一条已授权样本区分新会话和同片缓存。记录是否首次启动应用进程、原有恢复点、缓存是否可知、此前是否播放过该片。测试前后复用原连接配置。
3. 分别记录点击到首次可见帧、首响应/首段字节、稳定吞吐、seek 到目标出画、Range 或 HLS 分段、实际播放模式、连接复用与可见缓存证据。吞吐写明 MB/s 或 Mbps，应用内部时钟与实屏证据分开。家庭 Wi-Fi、家庭蜂窝和外地蜂窝各留独立条件，无法确认的字段填未知。采到必要信息即结束本轮播放与采集。
4. 检查 Jellyfin 请求构建、播放信息/会话建立、直通 Range 与转码分段、启动预取及吞吐诊断，比较冷路径与同片重开的共享状态。只有定位到可复现的客户端原因才做最小可逆修复，跑实际入口的前后对照、定向测试及编译。若家中条件无法覆盖外地蜂窝，明确缺失证据，例如同一片同一模式下 iPhone 18 首播及重播的脱敏日志。
5. 保留 NAS、账号、凭据存储、DSM 域名和端口、证书策略、Agent、Plus、播放状态机、队列删除语义及系统网络设置。iPad、Apple TV、iPhone 18 不参与本轮。不要清应用数据或全局缓存、改服务端、为本轮覆装、绕过锁屏或信任校验。若需要用户切换蜂窝条件，先完成可做的家庭链路对照，随后说明缺失条件。原始证据限本机私有目录，报告用脱敏版本。

## 后续任务｜进入、返回、关闭与切换

首轮盘点已覆盖 iPhone Tab、iPad 侧栏与分栏、push、sheet/fullScreenCover、搜索、主题、帮助及许可、网页内部历史、媒体与队列，以及 tvOS 的返回栈和焦点。草案 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-18-settings-spacing/navigation-pending.py` **尚未应用和编译**。先审阅当前文件和草案，不整批盲跑。

- 顶层用点击切换 Tab 或侧栏，维持内容的正常滚动。push 用原生左上 Back，保留系统支持的边缘返回和 VoiceOver escape。iPad 侧栏按钮与 Back 保持各自用途。
- 临时任务用可见可读的关闭或取消，区分保存、完成与退出。搜索弹层、网页容器、队列的语义冲突优先定位。网页历史、队列拖动、分栏和系统播放器的例外写清依据。避免丢失未保存内容，可安全拖下的系统弹层保留手势。
- tvOS 使用原生返回和焦点恢复。为现有冲突入口做小范围迁移。交付路由矩阵、改动、未覆盖项、模拟器测试和实机待验。至少覆盖主 Tab、分栏、push、sheet、搜索、主题、许可/GPL、队列以及电视模拟遥控焦点。对无法验证的手势单独登记。

## 已完成检查点｜三端界面

[分组与间距交接](CODEX-2026-12-18-SETTINGS-SPACING.md)记录定向 UI iPhone 13 3/3、iPad 5/5、Apple TV 4/4 和 iOS 单测 2/2，含 iPhone 断开 NAS 确认后取消的复测。[字号和胶囊交接](CODEX-2026-12-18-MOBILE-TYPOGRAPHY.md)记录更早一轮的独立验证。

分组批独立签名 Debug 包位于 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-18-settings-spacing/`。iOS 主程序 SHA-256 为 `bdc4176edb15a7a154b575358c856c2b47d594b8d62f20240a0b8f6a8a6a0d1b`，tvOS 为 `362f215f851cdbc275047d1c947197e030f9ffb4fdafe648144d3cb424da3088`。两个版本均深度验签通过，本批未装到真机。实际路径与构建输入清单见目录下 `signed-ios/verify.txt` 与 `signed-tvos/verify.txt`。同目录 `comparison/` 内有离线合成对照图。先前 Library 调用因 Mac 传输中断而未能读取上传文件，未取得文件 ID。

## 可直接粘贴到本地 Codex 的指令

```text
在本地 MacBook 打开 /Users/lagransun/workspace/Nastart，从当前完整工作树接续。先读 docs/archive/handoffs/2026-12/CODEX-2026-12-18-LOCAL-MACBOOK-RESUME.md 及其项目规范。保留所有未提交和未跟踪文件。
先只操作 iPhone 13，现场核对独占、包身份、连接和实际 Jellyfin 路由。沿原入口在同端点、同片、同模式下限时对照首播、重播和固定 seek，家庭 Wi-Fi、家庭蜂窝、外地蜂窝分别记证。只修复已确认的客户端原因，做定向测试和编译。保留原配置和数据，不为这次调试覆装。把结果单独回传。
然后从当前已编译的分组和间距检查点接续导航统一，审阅并迁移有冲突的入口，交付路由矩阵和测试。历史结果、未落地草案与本轮验证分开记录。
```
