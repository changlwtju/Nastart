# 栈列资源区配色及真机回执

接续 [栈列巡检实现](CODEX-2026-12-13-STACKED-LAUNCHPAD.md) 和 [Muse 真机回执](MUSE-2026-12-13-STACKED-LAUNCHPAD-DEVICE.md)。

栈列按类别组织服务。手机用可折叠的纵向分组，宽窗将类别索引和服务清单分列。「需关注」帮助用户从同一页定位告警及离线。新版外观说明按实际布局与用途表述。

## 本轮调整

- iOS 资源区并入 NAS 卡片。标题和资源内容用分隔线衔接，资源区和服务分组沿用 Nastart 的暖灰表面。CPU、内存和硬盘复用 Homepage 等服务详情页的连续式进度条，系统浅轨、陶土填充。现有告警由状态标识表达。无读数仍显示短横线。主题预览同步实际布局、配色及说明。
- 原有读数、百分比、资源导航、分组折叠、注意筛选、状态检测及账号／同步设置沿用。清流和流光不参与换色。

## 已有真机证据

- 上一版签名 Debug `48c20534…` 在三端保数据安装并普通启动。iPhone 13 iOS 16.3.1 实屏确认三条读数、详情往返、5 警告及 1 离线，返回全部服务后恢复已折叠组。iPad 实屏确认横竖屏、筛选、详情往返和原分类恢复。
- 本机复核 iPad 自有转发端口 8197 无监听，再从 Muse 已落盘的共享目录保全脱敏 JPEG。iPad USB 当窗不可用，窄窗前台未证；原生 VoiceOver 仍待聚焦和激活。iPhone 18 现有配对及原 DSM 实际域名和显式端口沿用；留有普通浅色实屏，旧 Runner 报 code 2，深色及辅助字号待独立窗口。
- 脱敏副本在 `~/Library/Logs/nastart-stack-colors.5WYQ4B/muse-48c20534/`。这些截图对应上一版资源区。

## 当前构建

当前完整工作树基于 `9f6f095c`，包含未提交修改。无签名 iOS Release 编译通过，最低 iOS 16.0。北京时间 08:30:41 复核 `~/Library/Logs/nastart-stack-colors.5WYQ4B/continuous-Release-unsigned/Nastart.app` 主程序 SHA-256 为 `96f6b987d5b77b30457329661542ee381ca56631b778bfe933e9e861e0d87273`。

iPhone 13 模拟器 iOS 26.5 和 iPad A16 模拟器 iPadOS 27.0 共通过五次定向回归，覆盖资源详情进退、筛选往返、iPad 类别切换、深色辅助大字号读数和主题预览。最终截图及日志同目录，展示用图在 `visuals/continuous-iphone.png`、`visuals/continuous-ipad.png` 和 `visuals/continuous-preview.png`。

## Muse 验收

沿用 `48c20534…` 的功能证据。针对新版配色和连续式进度条另用当前完整工作树签 iOS Debug，逐台核对来源与签名并保数据覆盖。用普通启动实屏查看资源区浅暗衔接、连续细条、大字号布局、主题预览与首页的一致性。iPad 真实窄窗须看到 App 在前台，原生 VoiceOver 须分别聚焦并激活控件。iPhone 18 沿用原配对与 DSM 实际端点，按现场可用方式采集浅暗和辅助大字号。设备与 NAS 的现行状态沿用，告警取自然出现的服务状态。回传包哈希、视口、主题、字号和脱敏实屏。
