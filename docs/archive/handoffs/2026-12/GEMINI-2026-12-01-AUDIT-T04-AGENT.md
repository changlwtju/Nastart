# Gemini T04 实施与离线验证交接：Agent 配对、保活与候选身份（2026-12-01）

## 交接边界与接续背景

- **源码基线**：接续 Codex 已合入的 T01～T03 主工作区（`/Users/lagransun/workspace/Nastart`）。Codex 本周额度耗尽后，本批次由 Gemini 接手代码修正与离线/模拟器验证；真机构建签名、设备验收及 NAS 实测仍由 Muse 负责。
- **安装包边界**：Codex 早前基于 T03 合入源码构建并验签的包（`Nastart` SHA-256 `1bd0872e85e1cb451970876ee95bd8e16b698a0832c8ea9200e148000ddb160e` / `Nastart.debug.dylib` SHA-256 `bc2f2a07c06eba658f626ec8b06e7d58877d96520911fc8fe545f234fdae8ce6`）**不包含**本 T04 源码改动；Muse 若要上机验收 T04，需在 `/Users/lagransun/workspace/Nastart` 重新签名构建，或先完成 `1bd0872e` 的 T03/TLS 隔离验收后再统一升级重签构建。
- **已合入问题覆盖**：`A-P1-04`（Agent 部分）、`C-P1-02`、`C-P2-01`（Agent 自建 `URLSession` 生命周期）、`C-P2-02` 及 Muse 附带发现 `d`（`nastart-agent-spk-agent-1` 误报离线告警）。

---

## 本批实际改动文件与实现说明

1. **[AgentClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/AgentClient.swift)**
   - **API v1 契约校验**：`AgentPairResponse` 解码 `apiVersion: Int?`；`pair(code:allowsSelfSignedCertificates:)` 拒绝 `apiVersion != 1`（抛出 `.unsupportedAPIVersion`）及空 `token` / `agentId`。
   - **自建会话生命周期（C-P2-01）**：新增 `sessionConfiguration: URLSessionConfiguration = .ephemeral` 初始化参数（通过 `.copy()` 保留测试用 `protocolClasses`），并在 `deinit` 中调用 `session.finishTasksAndInvalidate()`。
   - **候选地址遍历与身份校验**：`candidateURLs(for:sessionEndpoints:)` 允许私网/局域网自签 HTTPS（`scheme == "https" && connection.allowsSelfSignedCertificates && NetworkHostClassifier.isPrivate(primary.host)`）回退 `lanAddress`，同时保留公网未信任 HTTPS 不回退；新增 `performWithCandidates`，当早先候选地址返回 `.unauthorized`（或发生 `agentId` 不一致）时仍继续尝试后续候选地址，按 `.unsupportedAPIVersion > .unauthorized > .pairingRejected > .invalidAddress/.insecureAddress > .invalidResponse` 保留最高优先级错误。
   - **SSH 安装后配对协议（pairInstalledAgent）**：优先 HTTPS（私网自动允许自签校验），仅在 TLS/连通性失败时回退 HTTP，不吞掉 `.pairingRejected` / `.unsupportedAPIVersion`。
   - **Agent-only 快照与清理合并**：新增 `AgentSnapshotMerger.agentOnlySnapshot(from:agentBaseURL:health:)` 与 `AgentSnapshotMerger.withoutAgent(from:)`（剥离 `Agent · ` 合成服务与 `agentHealth`，降级 `NASConnectionMode`）。

2. **[AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)**
   - **DSMNASDataSource 候选恢复**：`loadSnapshot()` 改为通过 `AgentClient.performWithCandidates` 尝试所有候选地址，同时保证单实例仅使用同一身份来源。
   - **Agent-only 完整生命周期**：新增 `AgentOnlyNASDataSource`（`kind: .agent`）、`refreshAgentStatusOrSnapshot`、`refreshAgentOnlySnapshot`、`applyPairedAgentConnection`、`handleAgentDisconnected`；`reload`、`dataRefreshState`、`monitorConnectivity`、`runLiveAutoDetection`、`refreshForForeground` 完整接入 `.agentOnly` 模式，防止 Agent-only 快照覆盖持久化的 DSM 快照；`refreshDSM(..., force:)` 在 `force == true` 时可抢占进行中刷新，避免配对或断开后状态刷新被丢弃。
   - **基础设施容器告警过滤（发现 d）**：`runTaskAutoDetection` 过滤基础设施容器镜像及以 `nastart-agent` 开头的容器名，消除 `nastart-agent-spk-agent-1` 误报「服务不可达」待办告警。
   - **测试隔离辅助**：`#if DEBUG` 下新增 `AppDataStore.isolatedTestingStore(provider:defaults:)`，避免测试触及 `.standard` `UserDefaults`。

3. **[LaunchpadServiceIdentity.swift](../../../../ios/Nastart/Nastart/Core/Models/LaunchpadServiceIdentity.swift)** & **[ServiceWebUIProber.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/ServiceWebUIProber.swift)**
   - 将 `nastart-agent`、`nastart-agent-proxy`、`nastart-agent-discovery` 纳入基础设施容器镜像识别清单。

4. **[LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)** & **[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)**
   - 局域网发现点击与 QR 扫码对私网 HTTPS 自动开启自签信任；配对成功后调用 `dataStore.applyPairedAgentConnection` 立即恢复快照，断开调用 `dataStore.handleAgentDisconnected`。
   - `MobileSSHAgentInstallerView.installAndPair()` 改为调用 `AgentClient.pairInstalledAgent`。
   - `DeviceStatusView` 与 `AgentStatusView` 接入 `.agentOnly` 诊断状态与 `refreshAgentStatusOrSnapshot(..., force: true)`。

5. **[NASConnectionStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/NASConnectionStore.swift)**
   - `#if DEBUG` 下新增 `setTestingAgentConnection(_:)` 用于无 Keychain 副作用的隔离测试。

6. **[nastart_agent.py](../../../../agent/nastart_agent.py)** & 离线测试（[test_agent.py](../../../../agent/test_agent.py)、[TaskNotificationTests.swift](../../../../ios/Nastart/NastartTests/TaskNotificationTests.swift)、[ServiceWebUIProberTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/ServiceWebUIProberTests.swift)）
   - `AgentState.authenticates` 加锁读取 `self.tokens` 并拒绝空/空白 Bearer Token。
   - 补充 Python 契约测试与 iOS `AgentContractAndLifecycleTests`（4 项）、`ServiceWebUIProberTests` 基础设施镜像断言。

---

## 本批实测命令与精确结果（全部于末次代码改动后运行）

1. **Agent Python 单测**：
   - 命令：`python3 -m unittest discover -s agent -p "test_*.py" -v`
   - 结果：**35/35 通过，0 失败**（0.924s）。
2. **NetworkMedia 基础设施镜像单测**：
   - 命令：`swift test --package-path ios/Nastart/Packages/NetworkMedia --filter ServiceWebUIProberTests`
   - 结果：**6/6 通过，0 失败**（0.003s）。
3. **iOS 模拟器专项测试（iPhone 17e，无代码签名）**：
   - 命令：`xcodebuild -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 17e' CODE_SIGNING_ALLOWED=NO -parallel-testing-enabled NO -only-testing:NastartTests/AgentContractAndLifecycleTests -only-testing:NastartTests/LaunchpadAgentHealthTests -only-testing:NastartTests/TaskNotificationTests -only-testing:NastartTests/DSMRememberedLoginTests -only-testing:NastartTests/ServiceVisibilityIdentityTests test`
   - 结果：**25 executed，24 通过，1 skipped（`XCTSkip`），0 失败**（`TEST SUCCEEDED`）：
     - `AgentContractAndLifecycleTests`：**4/4 通过**（覆盖 API v1 校验、旧/撤销 token、`URLSession` `deinit` 回收、错误宿主 401/身份不匹配跳过、私网自签 HTTPS 候选回退、SSH HTTPS->HTTP 回退、Agent-only 握手与快照建立、重配更换 `agentID`、`nastart-agent-spk-agent-1` 误告警过滤、`withoutAgent` 剥离与断开清零）
     - `LaunchpadAgentHealthTests`：**8/8 通过**
     - `ServiceVisibilityIdentityTests`：**2/2 通过**
     - `TaskNotificationTests`：**6/6 通过**
     - `DSMRememberedLoginTests`：**5 executed，4 通过，1 skipped**（`testSuccessfulOptOutRemovesCredentialFromLiveKeychainBeforeCommittingChoices` 因共享模拟器已有 Keychain 项按前置条件跳过）

---

## 未测项与待 Muse 真机验收项

- **未在真机构建与验收**：本批仅在本地 Python、Swift Package 及 `iPhone 17e` 模拟器（`CODE_SIGNING_ALLOWED=NO`）完成验证；**真实设备签名包尚未更新为 T04**（`1bd0872e` 仍为 T03 产物）。
- **待 Muse 真机核对**：
  1. 先按 `CODEX-TO-MUSE-2026-12-01-AUDIT-T03-INTEGRATION.md` 决定先用现有 `1bd0872e` 完成 T03 回归还是直接使用当前含 T04 的主工作区源码重建签名 Debug 包。
  2. 使用含 T04 的新签名包在 **iPhone 13 与 iPad** 分别配对隔离/真实 Agent：验证 QR 扫码配对、手动配对、局域网发现点击配对、断开、同一宿主切换身份重配，以及触发条件下 `nastart-agent-spk-agent-1` 不再在「待办/任务」产生误报健康告警。
  3. 验证 Agent-only 模式（未登 DSM）与 DSM + Agent 模式切换：首配后立即恢复快照、断开后模式降级并移除 `Agent · ` 合成服务、前后台切换与手动刷新健康状态收敛正常。
  4. 依赖 T03 信任口径的自签 HTTPS Agent 证书信任/拒绝/轮换表现。

---

## 下一开发批次

- 代码侧下一批按 `GLOBAL-AUDIT-REPAIR-PLAN-2026-12-01.md` 推进 **T05（DSM 端点、探活与文件浏览：`A-P1-04` DSM/服务部分、`A-P1-05` 文件/设备部分）**。

---

## T04 返工记录（`37381f11` 真机发现 d · 既存基础设施容器告警清理，2026-12-01）

- **真机反馈原因**：Muse 在 `37381f11` 真机验收中确认 iPad 新检测无误报，但 iPhone 13 原有「服务不可达：nastart-agent-spk-agent-1」在手动点击「立即运行自动检测」后仍停留在待处理页。根因在于先前的过滤仅将该容器同时排除在 `offlineServices` 与 `healthyServices` 之外，导致 `TaskAutoDetectionEngine.reconcile` 未把对应既有任务纳入 `monitoredHealthyIDs` 完成结算。
- **本轮改动**：
  1. [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)：在 `runTaskAutoDetection` 中抽取 `isSuppressedInfrastructureService` / `isInfrastructureServiceName` / `isLegacyInfrastructureServiceAlert`。一方面把受抑制的基础设施容器（`docker-socket-proxy`、`nastart-agent`、`nastart-agent-proxy`、`nastart-agent-discovery` 及名称以 `nastart-agent` 开头）以 `isOffline: false` 传给 `reconcile` 结算同源任务；另一方面对 `result.pending` 中仍残留的历史 `"服务不可达：..."` 服务类待办按名称/镜像兜底结算到 `completedTasks`（标记 `completedAt = now`，同步取消提醒并阻止 iCloud 旧待办回流），而真实业务服务（如 `jellyfin`）离线仍正常建告警。
  2. [TaskNotificationTests.swift](../../../../ios/Nastart/NastartTests/TaskNotificationTests.swift)：新增 `AgentContractAndLifecycleTests.testRunTaskAutoDetectionResolvesPreExistingInfrastructureServiceAlerts`，通过 `LocalTaskStore` 预置持久化 `nastart-agent-spk-agent-1`（keyed ID）及孤立 `nastart-agent-proxy`（UUID）两类历史待办，验证重跑 `runTaskAutoDetection` 后全部清除并结算到历史完成，同时真实离线 `jellyfin` 告警保留。
- **补丁与源码 SHA-256**：
  - 变更文件自 `HEAD` 汇总补丁 `~/Library/Logs/Nastart-T04-Rework-20261201/t04-rework-files-from-head.patch`：`fbae8aeee5da3e9376d29d8e44d6c06570dfb76cf6852dc3c064de98702823be`
  - `ios/Nastart/Nastart/Core/Stores/AppStateStores.swift`：`54ed917678d81886e2bf09193e7c87f07261f9f94766e4aa15ff79a677ff1796`
  - `ios/Nastart/NastartTests/TaskNotificationTests.swift`：`38c2248267c24da8ec3bdc5b3a4f3492da940277189d53d702b928fd9b487488`
- **本轮实测记录**：
  - `python3 -m unittest discover -s agent -p "test_*.py" -v`：**35/35 通过，0 失败**（0.959s）
  - `swift test --package-path ios/Nastart/Packages/NetworkMedia --filter ServiceWebUIProberTests`：**6/6 通过，0 失败**（0.005s）
  - `xcodebuild ... -destination 'platform=iOS Simulator,name=iPhone 17e' CODE_SIGNING_ALLOWED=NO ... test`：**19/19 通过，0 失败，0 跳过**：
    - `AgentContractAndLifecycleTests`：**5/5 通过**
    - `LaunchpadAgentHealthTests`：**8/8 通过**
    - `TaskNotificationTests`：**6/6 通过**
