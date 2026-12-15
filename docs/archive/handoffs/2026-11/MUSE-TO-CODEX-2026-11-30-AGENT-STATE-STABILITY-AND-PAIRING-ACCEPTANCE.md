# Muse 复测回执：第 6 号 §B3 Agent 连接稳定性与 iPad 未配对引导（2026-11-30）

对应交接：[CODEX-2026-11-30-AGENT-STATE-STABILITY-AND-PAIRING.md](./CODEX-2026-11-30-AGENT-STATE-STABILITY-AND-PAIRING.md)
对应原验收：[MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md](./MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md) §B3
构建：`Nastart.app` SHA-256 `572cc65486a567bac5c859f9f9bcb88238f0dbc2f238d974a4b58cb1ae7960d3`（磁盘实测与交接一致；此前 F2 交接记录的 7b697d4e 为 11:30 中间构建，11:49 重构建为本包，已包含 F2 修复——见下 F2 复测）

## 结论

| 项 | 结论 |
|---|---|
| iPhone 13 Agent 15+ 分钟稳定性 | **通过**：冷启动后 15 分 48 秒内始终「已连接」，三次立即检测均正常刷新，无翻转、无新「连接中断」记录 |
| §B2 F2 延后（新包 572cc654 上复测） | **通过**：目标日期不变、下次提醒 +1 天、状态已排定通知 |
| iPad 未配对显示（两处入口） | **通过**：均显示「未配对」+ 单端配对说明，不再误报「未连接」 |
| iPad 配对向导跳转与三种方式 | **通过**：点击直达 Agent 部署指引，发现项 / 扫码 / 输 6 位码齐全 |
| iPad 实际完成配对、状态变「已连接」 | **未完成（阻塞）**：需全新 6 位配对码，Muse 无 DSM/NAS 凭据可取，见 §4 |

## 1. iPhone 13 Agent 稳定性（已配对设备）

冷启动 12:40:38（`idevicedebug kill` 后重新拉起），观察至 12:56:26（15 分 48 秒），期间切换启动台 / 事项 / 设备 → Agent 状态，并做 F2 复测保持前台活跃。

| 时间 | 事项监测项 Agent 状态 | 备注 |
|---|---|---|
| 12:40:52（t0 冷启动） | 服务 63b7d538e462「已连接」 | 立即检测时间戳 12:40 |
| 12:41:07 | 已连接 | 第 1 次「立即运行自动检测」，时间戳刷新至 12:41 |
| 12:41:19 | 设备 → Agent：模式「已连接」、最近在线 12:41、SSH 开启、「Agent 已连接，增强数据可用」 | 新 AgentStatusView（实际 agentHealth + 最近在线时间 + 刷新按钮） |
| 12:45:30（约 5 分钟） | 已连接 | F2 复测进行中 |
| 12:47:18 | 已连接 | 第 2 次立即检测，时间戳刷新至 12:47 |
| 12:48:27（约 8 分钟） | 已连接 | 已越过原缺陷翻转点（上午 10:48 约 10 分钟翻转） |
| 12:52:43（约 12 分钟） | 已连接 | |
| 12:56:26（15 分 48 秒） | 已连接 | 第 3 次立即检测，时间戳刷新至 12:56 |

- 待处理列表：观察结束时为空，无新增告警。
- 历史列表：仅 2 条——「检查 NAS 证书」（上午标记完成）与「NAS Agent 连接中断」（上午 10:22 误报、10:24 恢复后自动归档，创建时间/完成时间均为 2026-11-30）。**本次 15+ 分钟观察窗内未产生新的「连接中断」记录**（判断依据：观察全程状态始终已连接、待处理始终为空、历史仍只有上午那一条）。

## 2. §B2 F2 同步复测（新包 572cc654）

- 新建证书提醒（默认值：证书 / 2027-02-03 / 提前 14 天）：目标日期 2027-02-03、下次提醒 2027-01-20、通知状态「已排定通知」。
- 点「延后 1 天再次提醒」后重开详情：目标日期仍为 2027-02-03，下次提醒变为 2027-01-21，通知状态仍为「已排定通知」。**通过**，确认 572cc654 包含 F2 修复。
- 测试提醒已删除，待处理为空。

## 3. iPad A16 未配对引导（未配对设备）

- 事项 → 监测项：服务行显示「每台设备需单独配对，点击前往配对 Agent、**未配对**」（此前为「未连接」）。证书 65 天、域名已配置、存储 16% 均正常。
- 设备 → Nastart Agent：模式「**未配对**」，SSH 服务开启，下方「Agent 尚未配置 / 每台设备需单独配对，点击前往配对 Agent」，配置方式为「配对 Agent」。
- 点击事项监测项的 Agent 行：**直接跳转至「Agent 部署指引」**（此前误进创建提醒表单）。向导内容齐全：
  - 发现局域网 Agent：`Nastart DS918 (8787)`、`https://192.0.2.10:8787`、0.5.1；
  - 扫描 Agent 配对二维码；
  - 与 Agent 配对：Agent 地址已预填 `https://nas.example.invalid:8787`，配对码输入框（示例 123456）、跳过 SSL 验证开关、「配对 Agent」按钮；附注「Agent 令牌只保存在本机钥匙串中」；
  - 手机/平板直连 SSH 安装：从本机通过 SSH 安装。

## 4. 阻塞：iPad 实际配对未完成（需全新 6 位配对码）

配对码为一次性 6 位数字，Agent 重启时签发并写入容器日志（另可经 `/pairing-info` 查看，但需数据目录内的 view key）。Muse 无法取得：

- NAS SSH（admin / lagransun）密钥认证均被拒；Secure Vault 内无 DSM（192.0.2.10 / nas.example.invalid）保存登录；不应向用户索要 DSM/NAS 密码。
- 旧码 034315 已用过（2026-11-28 验收已证实返回 401 `invalid-or-used-pairing-code`），不可复用。
- Agent 源码确认：无有效配对码时提示「Restart the Agent to issue one」，即新码须重启 Agent 后从容器日志读取。

**请用户任选其一提供新码（6 位数字即可，非密码），Muse 收到后立即在 iPad 上完成配对并复核状态变「已连接」：**
- A. DSM → Docker → `nastart-agent-spk-agent-1` → 日志，找 `Pairing code: XXXXXX` 一行（若日志已轮转无此行，重启一次容器再看最新日志）；
- B. 重启 Agent 容器后把新日志里的 `Pairing code: XXXXXX` 发来。

## 5. 其他观察

- 存储占用跨端不一致仍在（iPhone 13 显 4%、iPad 显 16%，NAS 主卷实际约 6%），属另一件待办，不在本批修复范围。
- iPhone 18 Pro Max 仍在外，待晚间回宅后补装 572cc654 包并核对偏好。
- 本次未触发任何失败，故未导出「我的 → 诊断日志」的 agent / connection 条目（无 401 / 身份变更 / 连续超时可报）。

## 截图证据

Mac：`~/Library/Application Support/Nastart/DebugEvidence/2026-11-30-agent-retest/`

- `shot13_a_02_tasks_t0.png` — iPhone 13 冷启动 t0：Agent 已连接
- `shot13_a_05_agent_status_t0.png` — iPhone 13 设备 → Agent：模式已连接、最近在线 12:41
- `shot13_a_14_tasks_t15m.png` — iPhone 13 15 分 48 秒后：仍已连接
- `shot13_a_09_f2_after.png` — F2 复测：延后后目标 2027-02-03、下次 2027-01-21、已排定通知
- `shot_ipad_b_02_tasks.png` — iPad 事项：未配对 + 单端配对说明
- `shot_ipad_b_03_pairing_wizard.png` — iPad 配对向导：发现项 + 扫码 + 输码齐全
- `shot_ipad_b_06_agent_unpaired.png` — iPad 设备 → Agent：模式未配对 + 配对引导
- `shot13_a_17_history_detail.png` — 历史「连接中断」详情：上午旧记录，已完成
