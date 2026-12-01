# Muse 真机验收：T03 + T04 合并包 — iPhone 13（2026-12-01）

## 包身份

- 路径：`/Users/lagransun/Library/Logs/Nastart-T04-20261201-t04112426/DerivedData/Build/Products/Debug-iphoneos/Nastart.app`
- 源码：`/Users/lagransun/workspace/Nastart` 当前最新（含 T01～T04），Xcode 26.6 Debug，构建 2026-12-01 11:24:42–11:26:24 +08:00，`BUILD SUCCEEDED`
- Nastart SHA-256：`37381f11a6a1b3e65c002edc17803ccba4f1565ed40d71b5f8a92238799444c4`
- Nastart.debug.dylib SHA-256：`07fcedfcec28cd44819d5505f68bf9b421254753ead9a8af9d4a3d62f99c3909`
- codesign --verify --deep --strict 通过；描述文件 a2e036c3-11a9-445b-b4a1-8cf8d2baddfe，到期 2026-12-08 10:12:16 +08:00
- 旧包：续签重建包 d3629deb（同源含 T01+T02）。T03 Codex 包 1bd0872e（仅 T01～T03）未单独验收，直接验合并包。

## 设备

- iPhone 13（iPhone14,5），iOS 16.3.1，UDID 00008110-001E543122E0401E，序列号 J9PX6X92NK，USB

## 结果汇总

| 验收项 | 结论 |
|---|---|
| 安装（保留数据覆盖）+ 普通启动 | 通过（ios-deploy 100% InstallComplete，11:27:57；启动 PID 29079；启动台 DS918+ 在线、Agent 已连接、DSM 在线、硬盘 5%） |
| T03 已存连接回归 | 通过（DSM 详情 `http://192.168.1.64:5000` 在线；设备控制 DSM 7.4.1-90080、DSM + Agent、存储 5%；文件根目录列出 docker、drive、homes、music、photo、video） |
| T03 隔离 WebDAV/FTPS | 未测（无已批准锚的隔离来源，未为测而新建生产连接） |
| T03 隔离 TLS 换证（A→B） | 待测（无受控端点/证书，未动生产证书与保存条目） |
| T01 冒烟（1 场景） | 通过（关记住密码→取消→重开，密码仍 16 字符，两开关回开） |
| T02 冒烟 | 通过（TMDB 设置重开显示「✓ 已保存在本机钥匙串」；未写/替换/删除真实凭据） |
| T04 (a) 断开降级与前后台收敛 | 断开通过、前后台通过、**重连阻塞** |
| T04 (b) DSM+Agent / Agent-only 切换 | 部分通过（降级到 DSM-only 已验；切回 DSM+Agent 阻塞，缺配对码） |
| T04 (c) 发现 d（基础设施容器告警过滤） | **失败**（见下） |
| T04 (d) 同地址重配换 agentId / 旧候选 401 不阻断 | 阻塞（须先解除配对重配，缺配对码，未尝试） |
| T04 (e) SSH 安装后配对 | 未测（无 SSH 安装窗口，Agent 已装在 NAS 上） |
| B-01 睡眠定时 | 无窗口（无正在播放的音频） |

## T04 (c) 发现 d — 失败（重点）

- 事项页「待处理」1 条，AX 树含 2 处「服务不可达」、2 处 `nastart-agent`，卡片文案「服务不可达：nastart-agent-spk-agent-1」「最近健康检测未响应，请检查容器运行或网络映射」「即将到期」。证据 `shot13_t34_07_tasks_pending.png`。
- 手动重跑「立即运行自动检测」（11:35）后，同一卡片仍在，仍为 2 处「服务不可达」/ 2 处 `nastart-agent`。证据 `shot13_t34_11_tasks_pending2.png`。
- 结论：T04 的基础设施容器告警过滤在真机上未生效或未覆盖该条已存告警。点卡片中心、右箭头、左滑、长按均未打开详情或露出操作项。历史页另有「检查 NAS 证书, DS918+」「NAS Agent 连接中断」「未连接到 63b7d538e462 的 Agent 服务，请检查容器或进程状态」。
- 须代码侧修复后复验。

## T04 (a) 断开测试留下的回归 — 13 现未配对

- 断开降级通过：点「断开 Agent」后，设备 → Nastart Agent 页显示「Agent 尚未配置」3 处，按钮变为「配对 Agent」；启动台不再显示「Agent 已连接」；DSM 仍在线（DSM-only 模式），DSM 快照未被覆盖。证据 `shot13_t34_31_lp3.png`。
- 前后台收敛通过：切后台再前台重进，启动台稳定（DS918+ 在线、NAS 状态正常、CPU 13%、内存 21%、硬盘 5%、DSM 在线、Homepage 在线），无崩溃、无状态翻转。证据 `shot13_t34_32_fg.png`。
- 重连阻塞：配对页已发现 Agent `Nastart DS918 (8787)`（`https://192.168.1.64:8787`，0.5.1），但「配对 Agent」按钮在未填配对码时置灰。重配需要 6 位一次性配对码：NAS 直连 SSH 被拒，Agent API `/pair` 返回 `unauthorized`，配对码只在容器日志里（`Pairing code: XXXXXX`，容器启动时签发；无有效码时须重启 Agent 重新签发）。证据 `shot13_t34_22_pair.png`。
- **当前状态：13 的生产 Agent 配对处于未配对状态。** 须用户从 DSM（Container Manager → `nastart-agent-spk-agent-1` → 日志 → 搜 `pairing code`）取码提供后重配恢复。不要在套件中心点修复/重新安装 Agent。
- 建议代码侧评估：断开后重配强制要求 6 位配对码，生产环境下用户须去 DSM 日志里找码，体验断裂。评估断开是否应保留配对 token 以便一键重连，或在配对页给出取码指引。

## 恢复原状

- DSM 连接完好（在线），原 DSM 凭据、TMDB 凭据均未读明文、未修改、未删除；测试错密码只在草稿中、已随取消丢弃。
- App 正常在启动台，无崩溃；T01 两记住开关保持开。
- 唯一回归：Agent 配对未恢复（13 现「Agent 尚未配置」）。

## 证据

Mac：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-01-audit/`，前缀 `shot13_t34_`（本轮共 32 张，`shot13_t34_01` 至 `shot13_t34_32`）。

## 未竟

- 经 AFC/pymobiledevice3 逐字节核已装二进制 SHA 失败（先因异步 API 误用，修正后报 `ConnectionTerminatedError` / `IncompleteReadError`）。以安装回执 + 启动 PID + 启动台状态作证，AFC 逐字节核对未完成。
