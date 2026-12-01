# Codex 修复回执：统一并修正 DS918+ 三端存储占用百分比（2026-11-30）

## 1. 实机取证与问题根因

对照验收记录 [MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md](./MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md) §B3 与连接设备在装快照取证，确认三端原先分歧来自以下三处真实缺陷（同时确认「内存/缓存」与「硬盘/存储占用」代码侧并未混用）：

1. **iPhone 13 显示 `4%` 的原因**：[AgentClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/AgentClient.swift) `AgentSnapshotMerger.merge` 此前无条件用 Agent 上报的 `agent.host.storage` 覆盖 `dsm.device.storageUsed`。由于 NAS Agent 运行在 Docker 容器内，[nastart_agent.py](../../../../agent/nastart_agent.py) 执行 `shutil.disk_usage("/")` 仅读到了容器根挂载卷（iPhone 13 旧缓存实测 `20.05 GB / 469.01 GB = 4.27%`），而非 DSM 主数据卷 `/volume1`。
2. **iPad A16 与 Apple TV 同显 `16%` 的原因**：[DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift) 与 [TVDSMClient.swift](../../../../tvos/NastartTV/Sources/TVDSMClient.swift) 此前均对 `SYNO.Storage.CGI.Storage` 返回的 `volumes` 全量累加求和（iPad 覆盖前旧缓存实测 `4.6 TB / 28 TB = 16.24%`），把主数据卷 `/volume1`（`7.0 TB`、`375 GB`）与 `/volume2`（`Backup`）等其他卷混算在一起，而非聚焦主数据卷 `volume_1`（Mac `/Volumes/home` 的 `df` 为 `7.0Ti / 375Gi`）；此外 Apple TV 实屏启动台第 3 卡标题实为「硬盘」（与 iPad 同取自 `SYNO.Storage.CGI.Storage` 的 `16%`），非「缓存」。
3. **Apple TV「事项」页单位换算隐患**：[TVDSMClient.swift](../../../../tvos/NastartTV/Sources/TVDSMClient.swift) 的 `TVNASStatusSnapshot.storage` 存的是 `0...100` 百分数（供启动台与资源概览 `%.0f%%` 展示），但 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) `TVTasksView` 此前直接把该值按 `0...1` 比例 `ratio * 100` 格式化（会显示为 `1624%`）并传入 `TaskAutoInput.storageUsedRatio`，导致误触发 `"NAS 存储空间严重不足"`。

## 2. 修改内容

1. 新增共享策略 [DSMStorageMetrics.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/DSMStorageMetrics.swift)：
   - 定义 `DSMStorageVolumeSample`、`DSMStorageSummary` 与 `DSMStorageMetrics.selectPrimarySummary(from:)`：排除 `crashed`、`cache`、`hotspare`、`usb`、`esata` 条目；当存在带显式编号的 Synology 卷（`volume_1` / `volume1` / `/volume1`）时固定选取最低编号主数据卷（`volume_1`），无显式卷编号的轻量测试夹具保持原有累加兼容；
   - 提供 `DSMStorageMetrics.ratioFromPercentage(_:)` 规范 `0...100` 到 `0...1` 比例换算。
2. [DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift) 与 [TVDSMClient.swift](../../../../tvos/NastartTV/Sources/TVDSMClient.swift)：
   - 统一改用 `DSMStorageMetrics.selectPrimarySummary(from:)` 解析 `SYNO.Storage.CGI.Storage`（`DSMClient` 备用 `SYNO.Core.System.Utilization` 路径同步修复先取 `volume/volumes/items` 再降级 `total`，避免双算 `total + volume`）。
3. [AgentClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/AgentClient.swift)：
   - `AgentSnapshotMerger.merge` 当 `dsm.device.storageUsed != nil` 时保留 DSM 主卷存储指标与容量文案，仅在无 DSM 存储数据（如纯 Linux 主机）时回退使用 `agent.host.storage`。
4. [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)：
   - `TVNASStatusSnapshot` 新增 `storageUsedRatio`（`storage / 100`），`TVTasksView` 文案展示与 `TaskAutoInput.storageUsedRatio` 统一改用 `0...1` 比例。
5. 单元测试补强：
   - [TaskAutomationTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/TaskAutomationTests.swift)：`testPrimaryVolumeStorageSelectorMatchesAcrossMultiVolumeAndCacheEntries`；
   - [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)：验证有 DSM 存储数据时 `AgentSnapshotMerger.merge` 不被容器 `disk_usage("/")` 覆盖；
   - [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：验证多卷 `volume_1 + volume_2` 选用 `volume_1` 及 `storageUsedRatio` 单位换算。

## 3. 验证与真机实测结果（2026-11-30）

- **单元测试**：
  - `NetworkMediaTests --filter TaskAutomationTests`：**4/4 通过**；
  - iOS `LaunchpadAgentHealthTests` + `TaskNotificationTests` + `testAgentSnapshotMergerUsesSharedServiceRegistryForVisibility`（`Xcode 26.6` / `iPhone 17e`）：**13/13 通过（0 失败）**；
  - tvOS `NastartTVTests`（`Xcode 27.2` / `Apple TV 4K (3rd generation)` 临时模拟器）：**82/82 通过（0 失败）**。
- **签名真机部署与实测**：
  - `Nastart.app`（`Debug-iphoneos`，Xcode 26.6，二进制 SHA-256 `6e9f6202ec18d781ef416b914066ac4965dfad6719ce908fcc1a7d56d42b11fe`，构建时间 `2026-11-30 13:05:49`）：
    - `常立文的iPad`（iPad A16，`00008120-000865400C920032`）：保留数据覆盖并拉起，**28/28 非诊断偏好一致**；更新后实采 `dsm.cachedSnapshot.v1` 立即收敛为 **`375 GB / 7.0 TB`（`storageUsed: 0.05252`，即 5%–6%，与 NAS 主卷实际一致）**；
    - `iPhone 13`（`00008110-001E543122E0401E`）：经 USB `ios-deploy -W` 保留数据安装，**33/33 非诊断偏好一致**；
    - `iPhone 18 Pro Max`（`00008160-001468D401A0000A`）：`unavailable`（用户带出家门，待晚间补装）。
  - `NastartTV.app`（`Debug-appletvos`，Xcode 27.2，二进制 SHA-256 `0f81e7a2d9937f921a3e9d3534fdd54213917f59ccda7e149e9c3d6c3ec28837`，构建时间 `2026-11-30 13:08:06`）：
    - `Appletv`（`00008110-000235903E99801E`）：保留数据覆盖并拉起，**18/18 非诊断偏好一致**。
  - 私有证据目录：`~/Library/Application Support/Nastart/DebugEvidence/2026-11-30-storage-metrics/`。
