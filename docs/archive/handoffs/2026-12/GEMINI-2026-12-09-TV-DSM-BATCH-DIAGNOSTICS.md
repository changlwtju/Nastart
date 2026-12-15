# tvOS DSM 启动台批次隔离、分阶段耗时与连接池防争用修复（2026-12-09）

## 1. 背景与根因分析

针对 Apple TV 真机「加载耗时」反馈（`utilization 6002 ms [timeout]`、`storage_catalog 6002 ms [timeout]`、`system_info 18290 ms [ok]`、`directory_shares 18289 ms [ok]`、`storage_info 3636 ms [ok]` 且界面无请求批次标识），排查 [TVDSMClient.swift](../../../../tvos/NastartTV/Sources/TVDSMClient.swift) 与 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 后定位到以下根因：

1. **无批次归属与跨轮混合显示**：
   - `TVNASOverview` 原先使用平坦字典 `phaseDiagnostics: [TVDSMDiagnosticStage: TVDSMPhaseDiagnostic]`，全刷或独立重试开始时既无 `batchID` 也不重置关联子阶段。当新批次 `storage_catalog` 在 `6002 ms` 超时后，`loadStorageWithDiagnostics` 仅返回 `.storageCatalog` 超时诊断而不刷新 `.storageInfo`，导致上一轮的 `storage_info 3636 ms [ok]` 留在当前诊断带与 `6002 ms [timeout]` 混排。
   - `TVNASOverview` 同时存在 `.task(id: refresh)` 与 `.task(id: optionalRetryToken)` 并发修改同一状态，没有按阶段代次拦截晚到响应；保留上一轮成功资源利用率／存储指标时亦未标记旧值来源批次与当轮失败状态。
2. **两个核心阶段均约 `18290 ms` 且几乎同毫秒返回**：
   - `TVNASOverview` 原先在 `t = 0` 同时并发发起 `loadCoreSystemSnapshot`（`timeoutInterval = 10`）、`files(path: "/")`（`timeoutInterval = 20`）以及 `client.discoverServices()`（含 `SYNO.API.Info`、`Docker.Container`、`Core.Package`、`ReverseProxy`、最多 8 个 Jellyfin 探测和最多 `10 × 4` 个 WebUI 探测）。
   - `discoverServices()` 默认复用 `TVDSMTransport.session`（全局 `.default` 单例会话，受单主机连接池上限约束）。在 `URLSession` 中，`timeoutInterval` 是**相邻字节事件间的不活动超时**而非总墙钟上限；连接池排队、NAS 唤醒或 TLS/TCP 等待期间计时器随进度刷新，`system_info` 与 `directory_shares` 同批解阻并在 `18290 ms` / `18289 ms` 几乎同毫秒返回；且原先未采集 `URLSessionTaskMetrics`，无法区分连接建立耗时与首字节／响应耗时。

## 2. 改动内容（不放宽超时门槛、不改 NAS／账号／端点／证书策略）

- [TVDSMClient.swift](../../../../tvos/NastartTV/Sources/TVDSMClient.swift)
  - 保留 `defaultSystemInfoTimeout = 10`、`defaultOptionalMetricTimeout = 6` 不变；对 `send`、`files`、`systemInfo` 保持原生错误类型向外透传（不泄漏内部 `TVDSMTimedError`）。
  - 新增 `TVDSMBatchKind`（`fullRefresh` / `optionalRetry` / `discoveryRetry`）、`TVDSMRequestTimings`（`connectMs` / `ttfbMs` / `totalMs`）、`TVDSMStageError`，并扩展 `TVDSMPhaseDiagnostic`（`batchID`、`batchKind`、`connectMs`、`ttfbMs`、`durationMs`、`attempt`、`errorCode`、`message`、`formattedTimingsSummary`、`makeBatchID`）。
  - 新增 `TVDSMTaskMetricsDelegate`（复刻 `TVDSMTransport` 同源重定向校验）采集 `URLSessionTaskMetrics` 分阶段连接与首字节耗时；新增 `TVDSMTransport.probeSession`（`URLSession(configuration: .ephemeral)`）使 `webUIProbeTransport()` 与 DSM RPC 连接池隔离。
  - 新增 `TVDSMClient.sanitizedErrorCode(for:)`（仅输出 `DSM-*` / `HTTP-*` / `URLError-*` / `InvalidResponse` / `UnavailableAPI` / `UnsafePath` / `CatalogFailed` 等枚举码，禁止携带主机、URL、`_sid`、口令或路径），并在 `loadCoreSystemSnapshot` 失败抛出 `TVDSMStageError` 时保留实测时长与脱敏错误码；当 `storage_catalog` 失败时同批产出 `.storageInfo` `.skipped (errorCode: "CatalogFailed")`。
  - 新增 `@MainActor final class TVDSMDashboardCoordinator` 统一管理批次生成（`Fxx-*` / `Rxx-*` / `Dxx-*`）、逐阶段 `activeBatchByStage` 栅栏（拒绝旧批次晚到响应）、`utilizationIsStale` / `storageIsStale` / `sharesIsStale` 旧值标注、以及 **核心先上线** 调度（等待 `system_info` 落地后再启动 `runOptionalMetrics` 与 `runDiscovery`，消除 `t = 0` 连接池与后端争用）。
- [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)
  - `TVNASOverview` 切换至 `@StateObject private var dashboard = TVDSMDashboardCoordinator()`。
  - 启动台摘要、`dsmDiagnosticsStrip`（显示 `批次 <batchID>（全量刷新／可选重试／服务重探）`、当前阶段 vs `旧值·<batchID>`、`连XXms 首YYms 总ZZms`、状态与脱敏错误码）及 `inlineTelemetryBar`／`inlineMetricPill`（明确标示 `失败 <code>` 或 `旧值(<batchID>) · 失败 <code>`）。
- [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)
  - 在 `TVDSMClientTests` 新增 `testDSMLoadCoreFailurePreservesMeasuredDurationAndSanitizedErrorCode` 与 `testDSMDashboardCoordinatorSeparatesBatchesLabelsStaleValuesAndRejectsLateResponses`。

## 3. 最终编辑后验证

- `xcodebuild test -project tvos/NastartTV/NastartTV.xcodeproj -scheme NastartTV -destination "id=79C34677-305D-44BD-9D8F-61D404FA3C13" -only-testing:NastartTVTests ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`：执行 `129` 项，`0` 失败（含新增批次隔离、晚到覆盖拦截、旧值与 `CatalogFailed` 标注、脱敏错误码）。
- `xcodebuild build -project tvos/NastartTV/NastartTV.xcodeproj -scheme NastartTV -configuration Release -destination "generic/platform=tvOS" CODE_SIGNING_ALLOWED=NO`：`** BUILD SUCCEEDED **`。
- 真机未触碰，待 Muse 重签保数据装入 Apple TV 4K 实测验收。
