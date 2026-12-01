# Muse 真机验收：T04 返工（发现 d 既存告警清理）复验 — iPhone 13（2026-12-01）

## 包身份

- 路径：`/Users/lagransun/Library/Logs/Nastart-T04-Rework-20261201-t130207/DerivedData/Build/Products/Debug-iphoneos/Nastart.app`
- 源码：`/Users/lagransun/workspace/Nastart` 当前最新（含 T04 返工：AppStateStores.swift SHA-256 54ed917678d81886e2bf09193e7c87f07261f9f94766e4aa15ff79a677ff1796、TaskNotificationTests.swift SHA-256 38c2248267c24da8ec3bdc5b3a4f3492da940277189d53d702b928fd9b487488），Xcode 26.6 Debug，构建 2026-12-01 13:02:15–13:03:09 +08:00，`BUILD SUCCEEDED`
- Nastart SHA-256：`2550c2e2d7c48e427bc09a6cf9165717a7b64294d48e0a8317b03e37892dea73`（盘上已核）
- Nastart.debug.dylib SHA-256：`751271747c1700192faf8da8ea1c397e499649cadd524dce2a214f182270f33b`（盘上已核）
- codesign --verify --deep --strict 通过；描述文件 a2e036c3-11a9-445b-b4a1-8cf8d2baddfe，到期 2026-12-08 10:12:16 +08:00
- 旧包：合并包 37381f11（13 上现装，含 T04 首版）

## 设备

- iPhone 13（iPhone14,5），iOS 16.3.1，UDID 00008110-001E543122E0401E，序列号 J9PX6X92NK，USB

## 结果汇总

| 验收项 | 结论 |
|---|---|
| 安装（保留数据覆盖）+ 普通启动 | 通过（ios-deploy 100% InstallComplete，13:05:58；未卸载、未清容器、未动历史任务；启动 PID 29184；启动台 DS918+ 在线、NAS 状态正常、CPU 11%、内存 21%、硬盘 5%、DSM 在线、Homepage 在线；无「Agent 已连接」显示，未配对，预期） |
| 既存告警清理 | **通过**（见下） |
| 手动检测后不复发 | 通过（「立即运行自动检测」13:09:26，等 45 秒后复核，待处理页「暂无待处理」，AX 树「服务不可达」0 处、`nastart-agent` 0 处、「即将到期」0 处） |
| 前后台刷新后不复发 | 通过（WDA homescreen 404，改用 WDA 重新拉起 App，13:10:47 复核，待处理页仍「暂无待处理」，AX 树 0/0） |
| 真实离线告警保留 | 通过（历史页「检查 NAS 证书」（DS918+）与「NAS Agent 连接中断」（未连接到 63b7d538e462 的 Agent 服务）均在，未被误删；监测项页证书/域名/存储状态均正常） |

## 既存告警清理 — 通过（机制说明）

- 首次打开「待办/事项」→「待处理」（13:08，安装新包并启动后、未跑任何检测前）：**「暂无待处理」**，AX 树「服务不可达」0 处、`nastart-agent` 0 处、「即将到期」0 处。证据 `shot13_t34r_03_pending_pre.png`、`shot13_t34r_03_pending_pre_ax.xml`。
- 监测项页（13:07）：证书剩余 64 天状态正常、域名 lagransun.cn 已配置、服务未配对、DS918+ 存储 5% 状态正常；「立即运行自动检测」显示 13:06（启动时自动检测时间）。证据 `shot13_t34r_02_tasks_pre.png`。
- 历史页（13:08）：**「服务不可达：nastart-agent-spk-agent-1」「最近健康检测未响应，请检查容器运行或网络映射」已结算到历史**；同时保留真实告警「检查 NAS 证书」与「NAS Agent 连接中断」。证据 `shot13_t34r_04_history_pre.png`、`shot13_t34r_04_history_pre_ax.xml`（历史 AX 树「服务不可达」5 处、`nastart-agent` 5 处，均为历史卡片元素）。
- **机制说明**：本轮未能在新包上捕捉到「重跑前告警仍在待处理页」的原状态——新包启动后（13:06:59 启动，13:08 首次打开待处理页）告警已不在待处理页。旧告警在旧包 37381f11 上的最后一次确认在场时间为 11:35（上一轮）。因此清理发生在新包启动加载任务存储时，而非本次手动检测触发时。核心断言仍成立，但机制是启动时清理。
- 告警在检测后与前后台刷新后均未复发，清理稳定。

## 恢复原状

- DSM 连接完好（在线），原 DSM/TMDB 凭据均未读明文、未修改、未删除；未卸载 App、未清除历史任务；未改 NAS/VPN；未动套件中心；未尝试配对。
- App 正常在启动台，无崩溃。
- 13 仍为未配对状态（上一轮断开测试留下的已知回归，本轮未动，需用户给配对码后重配）。

## 证据

Mac：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-01-audit/`，前缀 `shot13_t34r_`（本轮共 8 张截图 + 5 份 AX 树快照：`shot13_t34r_01` 至 `shot13_t34r_08`）。

## 结论

**发现 d 既存告警清理复验通过。** 新包 2550c2e2 启动后即把「服务不可达：nastart-agent-spk-agent-1」从待处理页清除并结算到历史，手动重跑自动检测与前后台刷新后均不复发，AX 树无残留，真实告警保留。T04 可关（配对相关项仍阻塞，须用户提供配对码）。
