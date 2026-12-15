# Muse 真机验收：T03 + T04 合并包 — iPad A16（2026-12-01）

## 包身份

- 路径：`/Users/lagransun/Library/Logs/Nastart-T04-20261201-t04112426/DerivedData/Build/Products/Debug-iphoneos/Nastart.app`
- 源码：`/Users/lagransun/workspace/Nastart` 当前最新（含 T01～T04），Xcode 26.6 Debug，构建 2026-12-01 11:24:42–11:26:24 +08:00
- Nastart SHA-256：`37381f11a6a1b3e65c002edc17803ccba4f1565ed40d71b5f8a92238799444c4`
- Nastart.debug.dylib SHA-256：`07fcedfcec28cd44819d5505f68bf9b421254753ead9a8af9d4a3d62f99c3909`
- codesign 已通过；描述文件 a2e036c3-11a9-445b-b4a1-8cf8d2baddfe，到期 2026-12-08 10:12:16 +08:00
- 旧包：续签重建包 d3629deb（同源含 T01+T02）。与 13 同包。

## 设备

- iPad A16（iPad15,7），iPadOS 26.6，UDID 设备尾号 920032，USB

## 结果汇总

| 验收项 | 结论 |
|---|---|
| 安装（保留数据覆盖）+ 普通启动 | 通过（devicectl 安装回执，11:57:57；启动 PID 6378，后重启动 6379；启动台 DS918+ 在线、DSM 在线、硬盘 5%；Agent 无「已连接」显示，未配对，预期） |
| T03 已存连接回归 | 通过（DSM 详情 `https://nas.example.invalid:5001` 域名+端口，iPad 原有配置保持原样，在线，响应 106 ms；设备控制 DSM 7.4.1-90080 Update 1、运行 19 天 5 小时、连接方式 `DSM`、证书剩余 64 天、SSH 开启、内存 3.4 GB / 16 GB、硬盘 375 GB / 7.0 TB；文件根目录列出 Backup、docker、douyinlive、drive、home、homes、hyperbackup、music、photo、rescue、video） |
| T03 隔离 WebDAV/FTPS | 未测（「我的 WebDAV」「我的 FTP」（2,292 个视频文件）均为生产媒体库，无已批准锚的隔离来源，未为测而新建连接或在其上起播） |
| T03 隔离 TLS 换证（A→B） | 待测（无受控端点/证书，未动生产证书与保存条目） |
| T01 冒烟（1 场景） | 通过（关记住密码→取消→重开，密码仍 16 圆点，两开关回开） |
| T02 冒烟 | 通过（TMDB 资料补全页重开显示「✓ 已保存在本机钥匙串」；「补全缺失的海报和资料」开关为关，iPad 本机原状态，未动；未写/替换/删除真实凭据） |
| T04 (c) 发现 d | **iPad 上无误报警**（见下，与 13 结论互补） |
| T04 Agent 状态页 | 通过（模式 未配对，SSH 开启，「配对 Agent」入口，「Agent 尚未配置」；DSM 快照完好，无 Agent 合成服务残留） |
| T04 前后台/重启动收敛 | 通过（重启动收敛：新 PID 6379，同一新包路径，启动台稳定，无崩溃；说明：WDA `homescreen` 404 致严格后台→前台循环未完成，改用 devicectl 重启动） |
| T04 首次配对（手动/LAN/QR）、同地址重配换 agentId | 阻塞（未做任何配对尝试，无配对码） |
| T04 (e) SSH 安装后配对 | 未测（无 SSH 安装窗口） |

## T04 (c) 发现 d — iPad 上无误报警，与 13 结论互补

- 事项页监测项：证书剩余 64 天 状态正常；域名 nas.example.invalid 已配置；服务「每台设备需单独配对，点击前往配对 Agent」未配对；服务「DS918+ 存储空间占用 5%」状态正常；无「服务不可达」/「nastart-agent」。证据 `shot_ipad_t34_21_tasks.png`。
- 待处理页：仅 2 条既有逾期项（检查 NAS 证书、测试本地通知送达，均为 11-30 遗留测试项，非本轮产生），无「服务不可达：nastart-agent-spk-agent-1」。证据 `shot_ipad_t34_22_tasks_pending.png`。
- 手动重跑「立即运行自动检测」（12:12）后，监测项与待处理两页仍无「服务不可达」/「nastart-agent」。证据 `shot_ipad_t34_23_detect.png`、`shot_ipad_t34_24_tasks_pending2.png`。
- 结论：iPad 上 T04 过滤对新跑检测有效（不产生新误报）。但这不推翻 13 的失败——13 的是修复前已生成的既存告警，重跑检测后仍不清。**修复须覆盖既存告警的清理或过期**，否则 13 的待处理页会一直挂着这条。

## 新发现（测试基建，非产品）

- iPad 本轮 WDA 会话多次 404 失效（新建会话 2 次）；开关须 200 ms 按住点按才翻转，普通点按无效；「添加」按钮实际在 (787,54)，按截图目测的 (792,125) 会打偏。

## 恢复原状

- DSM 连接完好（在线），原 DSM 凭据、TMDB 凭据均未读明文、未修改、未删除；T01 开关操作只在草稿表单内、已随取消丢弃，两记住开关保持开。
- App 正常在启动台，无崩溃；iPad 仍为未配对状态（与本轮开始时一致，无新增回归）。
- 未点「配对 Agent」、未填任何配对码、未动套件中心、未改 NAS/VPN。

## 证据

Mac：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-01-audit/`，前缀 `shot_ipad_t34_`（本轮共 27 张，`shot_ipad_t34_01` 至 `shot_ipad_t34_27`）。

## 需代码侧修复（与 13 汇合）

1. **发现 d 既存告警不清**：13 上修复前已生成的「服务不可达：nastart-agent-spk-agent-1」告警在重跑检测后仍在；iPad 上无既存告警、新跑检测不产生误报。修复须覆盖既存告警的清理或过期。
2. **重连路径**：13 与 iPad 的首次/重配均须 6 位一次性配对码（容器日志），生产环境下用户须去 DSM 日志里找码；建议评估断开是否保留配对 token 以便一键重连，或在配对页给出取码指引。
