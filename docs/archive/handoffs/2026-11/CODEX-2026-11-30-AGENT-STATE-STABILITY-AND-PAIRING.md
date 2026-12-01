# Codex 修复回执：Agent 连接状态频繁翻转与 iPad 未配对 UX 明确化（2026-11-30）

## 1. 问题根因定位

对应验收反馈 [MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md](./MUSE-TO-CODEX-2026-11-30-TASKS-NOTIFICATIONS-AND-TV-PARITY-ACCEPTANCE.md) §B3：

1. **iPhone 13 同会话内 Agent 状态频繁翻转（10:22 未连接 +「NAS Agent 连接中断」→ 10:24 已连接 → 10:38 已连接 → 10:48 未连接）**：
   - `AppDataStore.monitorConnectivity`（每 15 秒一次）此前在 DSM 可达时调用 `recordSuccessfulDSMContact()`，持续刷新 `lastSuccessfulDSMContactAt = Date()`，导致 `refreshForForeground`（判断 `secondsSinceContact >= 5 * 60`）长期跳过完整刷新；同时 `monitorConnectivity` 只检测 DSM 而从未保活 Agent `/v1/handshake`，使 `agentHealth.lastSeenAt` 在活跃使用超过 15 分钟（`AgentHealthSnapshot.staleInterval = 15 * 60`）后自动过期为 `.stale`。
   - `AppDataStore.runTaskAutoDetection` 此前将 `agentHealth.state(at:) == .connected` 直接映射为 `agentReachable`，把「超过 15 分钟未刷新」的 `.stale`（及冷启动恢复完成前的旧缓存）当成 `false`，直接误触发 `"NAS Agent 连接中断"` 告警并在 10:24 恢复时自动归档进历史记录；而「立即运行自动检测」按钮此前只重新评估本地缓存快照、并未实际联网探测 Agent/DSM。
   - `AgentClient.authenticatedData` 原先为单次 8 秒无重试请求，且 `DSMNASDataSource.loadSnapshot()` / `AppDataStore.reload` 在单次瞬时超时或网络波动时立即用 `lastSeenAt = nil` 的 `.failed` 覆盖已有已连接快照，缺乏容错防抖与 HTTP `.local`/私网 LAN 地址兜底。
2. **iPad A16 始终显示「未连接」及跨端同步归属核实**：
   - `StoredAgentConnection`（[NASConnectionStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/NASConnectionStore.swift) 与 [KeychainStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/KeychainStore.swift) `com.nastart.app.agent`）**为单端本地钥匙串凭据，不经 CloudKit 跨端同步**（每台终端在 `/v1/pair` 时独立签发本机 Bearer token，且网络入口可能因设备不同而异）。iPad A16 是本机尚未配对 Agent，并非 CloudKit 漏同步。
   - [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift) 此前将 `connectionStore.agentConnection == nil` 折叠为 `"tasks.watch.status.not_connected"`（「未连接」），保留「配对 Agent 后可监测状态」却点击进入创建提醒表单而非配对向导；[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 的 `AgentStatusView` 同样以 `usesAgent` 一刀切显示「已连接 / 未连接」。

## 2. 修改内容

1. [AgentClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/AgentClient.swift)：
   - `AgentHealthSnapshot` 新增可选 `lastSeenAt` 透传的 `init(connection:failure:seenAt:)`、`isTransientConnectivityFailure` 与 `preservingLastSeen(_:)`；
   - `AgentClient` 请求超时调优至 `10s / 25s`，`authenticatedData` 增加最多 2 次（`300ms` 退避）的瞬态网络/`502–504` 重试（`401`/取消/版本错误不重试）；
   - 新增 `AgentClient.candidateURLs(for:sessionEndpoints:)`，在 HTTP 私网/`.local` 配对遇到前后台切换卡顿时补充已验证 DSM 局域网主机（不降级 HTTPS）。
2. [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)：
   - `DSMNASDataSource.loadSnapshot()` 按候选地址顺次尝试（认证失败立即终止），并增加 `resolvedAgentHealth` 连续 2 次瞬态失败防抖与 `lastSeenAt` 保留（`.unauthorized` / 版本 / 地址异常仍立即转 `.failed`）；
   - 分离心跳 `markDSMReachableFromHeartbeat()` 与完整刷新时间，避免 15 秒心跳阻塞 5 分钟 `refreshForForeground`；新增 `refreshAgentHealthIfNeeded` 与 `runLiveAutoDetection`，使活跃巡检每隔 5 分钟保活 Agent 且点击「立即运行自动检测」实际执行联网探测；
   - `runTaskAutoDetection` 仅在 `agentHealth.state(at:) == .failed` 时判为不可达（`.stale` 映射为 `nil`，消除冷启动/15 分钟过期误报）。
3. [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)、[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)、[LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift) 与中英文 [Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)：
   - 新增 `AgentMonitoringPresentation` 统一区分「未配对（`tasks.watch.status.not_paired`） / 已连接 / 待刷新（`tasks.watch.status.stale`） / 未连接」；
   - 未配对时「Agent 状态监测」显示「未配对」及「每台设备需单独配对，点击前往配对 Agent」，点击直接跳转 [AgentSetupGuideView](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)；
   - 「立即运行自动检测」接入 `runLiveAutoDetection` 并展示加载态；`AgentStatusView` 改为展示实际 `agentHealth`、最近在线时间、单端未配对提示与手动「刷新 Agent 数据」按钮；`pairAgent` / `disconnectAgent` 后同步更新 `agentHealth`。
4. [TaskNotificationTests.swift](../../../../ios/Nastart/NastartTests/TaskNotificationTests.swift) 与 [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)：
   - 新增 `testAgentTransientFailureDebounceAndStaleDoNotFlipOrEmitOfflineTask` 与 `testCandidateURLsAddVerifiedPrivateLANFallbackForHTTPOnly`。

## 3. 验证与真机部署（2026-11-30）

- 单元测试：
  - `NastartTests/LaunchpadAgentHealthTests` + `NastartTests/TaskNotificationTests`（Xcode 26.6 / `iPhone 17e` 模拟器）：**12/12 通过（0 失败）**；
  - `NastartTests/NonPlaybackPolicyTests`（同批先跑，含 `testCandidateURLsAddVerifiedPrivateLANFallbackForHTTPOnly`）：197/198 通过（1 跳过，1 项既有无关 `testMediaRangePolicyDoesNotTurnMalformedRangesIntoAnOpenResponse` 失败）；
  - `NetworkMediaTests`（`--filter TaskAutomationTests`）：**3/3 通过**。
- 签名构建与保留数据安装（未改 `NetworkMedia` 与 `NastartTV`）：
  - 包：`Nastart.app`（`Debug-iphoneos`，Xcode 26.6，`codesign --verify --deep --strict` 通过，构建时间 `2026-11-30 11:49:37`，二进制 SHA-256 `572cc65486a567bac5c859f9f9bcb88238f0dbc2f238d974a4b58cb1ae7960d3`）。
  - `常立文的iPad`（`iPad A16`，UDID `00008120-000865400C920032`，iOS 26.6）：已保留数据覆盖安装并拉起，**28/28 非诊断偏好一致**。
  - `iPhone 13`（UDID `00008110-001E543122E0401E`，iOS 16.3.1）：已通过 `ios-deploy -W`（USB）保留数据安装，**33/33 非诊断偏好一致**。
  - `iPhone 18 Pro Max`（UDID `00008160-001468D401A0000A`）：`unavailable`（用户带出家门，待晚间补装）。
  - 私有证据目录：`~/Library/Application Support/Nastart/DebugEvidence/2026-11-30-agent-stability-and-pairing/`。
