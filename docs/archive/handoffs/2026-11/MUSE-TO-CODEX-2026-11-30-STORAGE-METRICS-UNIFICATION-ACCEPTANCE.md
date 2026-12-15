# Muse 复测回执：第 6 号 §B3 存储占用三端统一（2026-11-30）

对应交接：[CODEX-2026-11-30-STORAGE-METRICS-UNIFICATION.md](./CODEX-2026-11-30-STORAGE-METRICS-UNIFICATION.md)
对应原验收：[MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md](./MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md) §B3

构建（磁盘实测与交接一致）：
- iOS `Nastart.app` SHA-256 `6e9f6202ec18d781ef416b914066ac4965dfad6719ce908fcc1a7d56d42b11fe`（2026-11-30 13:05:49 构建；iPad A16 28/28、iPhone 13 33/33 偏好一致）
- tvOS `NastartTV.app` SHA-256 `0f81e7a2d9937f921a3e9d3534fdd54213917f59ccda7e149e9c3d6c3ec28837`（2026-11-30 13:08:06 构建；Apple TV 18/18 偏好一致）

NAS 基线（Mac `/Volumes/home` 的 `df -h`，复测时实测）：`7.0Ti / 375Gi 已用 / 6.6Ti 可用`，即 `375 / 7000 ≈ 5.36%`，期望三端显示约 `5%`。

## 结论

| 项 | 结论 |
|---|---|
| 三端存储占用收敛 | **通过**：iPhone 13、iPad A16、Apple TV 全部显示约 5%（375 GB / 7.0 TB 主卷），不再出现 4% / 16% 分歧 |
| iPhone 13 Agent 稳定性（§B3） | **通过**：冷启动后仍「已连接」（本轮为快速复核，非 15 分钟长观察；长观察已于上一批 12:56 完成） |
| iPad 未配对显示与向导（§B3） | **通过**：事项与设备均显「未配对」，点击直达配对向导 |
| §B2 F2 延后（新包复测） | **通过**：目标日期不变、下次提醒 +1 天、状态已排定通知 |
| Apple TV 事项页存储告警 | **未直接验证（受限）**：无遥控器，无法导航到 TV 事项页；启动台硬盘 5% 已证实，见 §4 |

## 1. 三端对照（13:18–13:22）

| 位置 | iPhone 13（旧 4%） | iPad A16（旧 16%） | Apple TV（旧 16%） |
|---|---|---|---|
| 事项 → 自动监测 | DS918+ 存储空间占用 **5%**，状态正常 | DS918+ 存储空间占用 **5%**，状态正常 | —（见 §4） |
| 设备 → 资源概览 → 硬盘 | **375 GB / 7.0 TB**，可用存储 6.6 TB | **375 GB / 7.0 TB**，可用存储 6.6 TB | — |
| 启动台 | 服务卡片正常（无存储 % 直接显示） | — | 硬盘卡 **5%**（CPU 14%、内存 21%） |

- iPhone 13 资源概览同时显示：内存 RAM 3.91 GB / 16.75 GB、DSM 7.4.1-90080 Update 1、运行 18 天 6 小时、连接方式 DSM + Agent、证书剩余 65 天、SSH 开启。
- iPad 资源概览同时显示：内存 RAM 3.4 GB / 16 GB、连接方式 DSM（未配对故无 Agent）、诊断「Agent 健康度 未连接」——属未配对设备的正确状态，非回归。
- Apple TV 启动台同时显示：Synology DSM 在线、DS918+ · DSM 7.4.1-90080 Update 1、运行 18 天 6 小时、资源状态已更新；硬盘卡标题确为「硬盘」（与交接一致，非「缓存」）。

## 2. §B3 与 §B2 F2 同步复核（新包 6e9f6202）

- iPhone 13：事项监测项 Agent「服务 63b7d538e462，已连接」；立即检测时间戳 13:17 正常刷新。本轮为快速复核，15 分钟长观察已于上一批（12:40–12:56）通过，不再重复。
- iPad：事项监测项「服务、每台设备需单独配对，点击前往配对 Agent、未配对」；点 Agent 行直达「Agent 部署指引」（安装 Nastart Agent / 发现局域网 Agent / 扫码 / 输 6 位码）。
- F2（iPhone 13，13:19）：新建证书提醒 → 延后 1 天后重开详情：目标日期仍为 2027-02-03，下次提醒 2027-01-21（+1 天），通知状态「已排定通知」。**通过**。测试提醒已删除，待处理为空。

## 3. 仍待用户处理（与上一批相同）

- **iPad 实际配对未完成（阻塞）**：需全新 6 位配对码。Muse 无 DSM/NAS 凭据（SSH 密钥被拒、Vault 无 DSM 登录、旧码 034315 已用过 401）。请用户在 DSM → Docker → `nastart-agent-spk-agent-1` → 日志里找 `Pairing code: XXXXXX` 发来（6 位数字即可），收到即在 iPad 上完成配对并复核变「已连接」。
- iPhone 18 Pro Max 仍在外，待晚间回宅后补装 6e9f6202 包并核对偏好。

## 4. Apple TV 事项页说明（未直接验证）

- 限制：电视无遥控器可操作（pyatv 需电视 PIN 配对，用户不在家无人可读；`devicectl` 只能拉起与截图）。本次仅拉起并截图启动台，确认硬盘 5%。
- 间接依据：启动台硬盘 5% 与事项页同源（同一 `TVNASStatusSnapshot.storage`，0...100 百分数）；交接修复把事项页改为 `storageUsedRatio = storage / 100`（0.05），不再按 0...1 比例 `×100` 误算为 1624% 触发「NAS 存储空间严重不足」。启动台 5% 证实快照值本身已正确，事项页的误报根因（单位换算）已在同一快照上修正。
- **待用户回家后用实体遥控器复核**：电视 → 事项页，确认无「NAS 存储空间严重不足」告警、存储显示约 5%。

## 截图证据

Mac：`~/Library/Application Support/Nastart/DebugEvidence/2026-11-30-storage-retest/`

- `shot13_c_02_tasks.png` — iPhone 13 事项：存储 5% + Agent 已连接
- `shot13_c_04_overview.png` — iPhone 13 资源概览：硬盘 375 GB / 7.0 TB
- `shot13_c_06_f2_after.png` — iPhone 13 F2：延后后目标 2027-02-03、下次 2027-01-21、已排定通知
- `shot_ipad_c_01_tasks.png` — iPad 事项：存储 5% + 未配对
- `shot_ipad_c_02_overview.png` — iPad 资源概览：硬盘 375 GB / 7.0 TB
- `shot_ipad_c_03_wizard.png` — iPad 配对向导
- `tv_c_01_launchpad.png` — Apple TV 启动台：硬盘 5%（CPU 14%、内存 21%）
