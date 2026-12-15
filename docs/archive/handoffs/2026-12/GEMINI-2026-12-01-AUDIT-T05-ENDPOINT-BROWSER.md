# Gemini T05 实施与离线验证交接：DSM 端点、探活与文件浏览（2026-12-01）

## 交接边界与接续背景

- **前置状态**：Muse 已于 `2550c2e2` / `75127174` 在 iPhone 13 与 iPad A16 复验通过 T04 返工（发现 `d` 既存基础设施容器告警自动结算清除与无新误报；Agent 重配需等待用户提供 6 位配对码）。详见 [iPhone 13 复验](MUSE-2026-12-01-AUDIT-T04-REWORK-IPHONE13.md) · [iPad 回归](MUSE-2026-12-01-AUDIT-T04-REWORK-IPAD.md)。
- **本批范围**：按 [GLOBAL-AUDIT-REPAIR-PLAN-2026-12-01.md](../../../project/GLOBAL-AUDIT-REPAIR-PLAN-2026-12-01.md) 执行 **T05（`A-P1-04` DSM／服务部分、`A-P1-05` 文件／设备部分）**。

---

## 本批实际改动文件与实现说明

1. **端点隔离、旧键迁移与服务探活去重**
   - [LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)
     - `ServiceEndpointOverrides` 去除公共 `"nas"` 兜底，改为按 `deviceScope`（优先 `dsm:<deviceID>`，其次 `host:<primaryDomain|baseURL>` 或 `agent:<agentID>`；无身份时不跨设备共享）存储 `v2` 键，并在读取时从历史 `host` 键与服务名键自动迁移且清理旧键。保存自定义端点后立即触发 `refreshServiceHealth()`。
     - `ServiceDetailView` 头部状态圆点与「服务状态」文本改读 `dataStore.displayedStatus(for:)` / `dataStore.displayedStatusTitleKey(for:)`，与启动台主卡断连表现一致。
   - [KeychainStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/KeychainStore.swift)、[LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift)、[LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)、[ServiceCardView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/ServiceCardView.swift)
     - 统一传递完整 `DSMSession` 与 `agentConnection` 作用域给 `ServiceEndpointOverrides`，并将 `OtherDiscoveredServicesDrawer` 与 `ServiceCardView` 的状态点接入 `dataStore.displayedStatus(for:)`。
   - [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)
     - `refreshLaunchpad` 对已登录 DSM 改调 `refreshDSM(..., force: true)`（使手动刷新可抢占卡住的后台/前台刷新），并取消 `refreshDSM` 结束后重复的第二次 `refreshServiceHealth()`。

2. **Tailscale/VPN/单标签主机、切网清理 `lanAddress`、`code 119` 恢复与手动/前台互斥**
   - [NASModels.swift](../../../../ios/Nastart/Nastart/Core/Models/NASModels.swift)：`NetworkHostClassifier.isPrivate` 扩展支持 RFC 6598 CGNAT（`100.64.0.0/10`，Tailscale）、`.internal`、`.home.arpa` 及单标签主机名（无 `.` 且非字面 IPv6）。
   - [LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)：`DSMConnectionFlowView` 补充显式「访问位置（`connect.location`）」分段选择器，修复修改端口/路径时重置手工所选 `.local`/`.remote` 状态的问题，并同步收紧 `.remote` 本地主机校验。
   - [NASConnectionStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/NASConnectionStore.swift)：新增 `updateDSMSession(_:)` 就地更新端点而不改变 `authenticationGeneration`。
   - [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)
     - `refreshServiceHealth(defaults:agentConnection:)` 优先探测 `ServiceEndpointOverrides` 覆盖端点，并按 `ServiceCertificatePolicy.allowsBypass` 判断私网自签证书权限。
     - 新增 `pruneStaleLANAddressIfNeeded(using:isOnLocalWiFi:)` 并在 `monitorConnectivity`、`refreshForForeground`、`refreshDSM` 接入（由 `DSMConnectionOperations.isOnLocalWiFi` 注入），离开局域网 Wi-Fi 后从会话与数据源剥离过期 `lanAddress`。
     - `reconnectDSM` 传入 `force: true`。
     - `loadFolderListing` 遇到 `DSMClientError.apiFailed(code: 119)` 时标记 `isDSMReachable = false`，在传入 `connectionStore` 时执行一次 `restoreDSMConnection` 重建新会话并用新 SID 自动重试一次；失败仍原样抛出 `.apiFailed(code: 119)`。

3. **目录浏览、25,000 截断提示、文件外部打开入口、设备诊断与 Agent 状态定时收敛**
   - [DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift)：新增 `listFolderListing` 返回 `DSMFolderListing(items:isTruncated:)`，当分页达到 `25,000` 上限且仍有剩余时显式标记 `isTruncated = true`（`listFolder` 保留兼容封装）。
   - [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)：`DSMFolderCache` 与 `FolderBrowserLoader` 透传 `isTruncated`；`FolderBrowserLoader.invalidate()` 在未完成加载被中断（`!didLoad`）时保留 `needsRetry = true`，避免退出重进后误显示「暂无文件」。
   - [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)
     - `FileBrowserView` 仅在根目录 `folderPath == "/"` 为空时触发回退 `refreshDSM`，停止对任意空子目录触发全量快照刷新；重进遇到 `needsRetry == true` 自动重拉；`filteredItems` 不再匹配父路径 `path`，仅匹配名称与非路径副标题；截断时显示 `devices.files.truncated` 页脚提示。
     - `FilePreviewView` 操作区补充「外部打开（`devices.files.open_external`）」按钮，接通原不可达的外部分享/打开与凭据提醒弹窗流程。
     - `DeviceStatusView` 诊断行改为真实计算：结合 `dataStore.isRestoringConnection` / `isDSMReachable`、`device.certificateDaysRemaining <= 30` 与 `dataStore.agentHealth?.state`。
     - `AgentStatusView` 接入 `TimelineView(.periodic(from: .now, by: 30))`，页面停留跨过 15 分钟窗口时自动从已连接转为陈旧（`.stale`）。
   - [en.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) & [zh-Hans.lproj/Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)：补充 `devices.files.truncated`、`devices.diagnosis.unreachable`、`devices.diagnosis.checking` 与 `diagnostics.route.lan_pruned_off_wifi`。

4. **隔离测试新增**
   - [TaskNotificationTests.swift](../../../../ios/Nastart/NastartTests/TaskNotificationTests.swift)：新增 `T05EndpointAndBrowserTests`（5 项测试），覆盖多 NAS 端点隔离与旧 `host` 键迁移、Tailscale CGNAT/单标签私网分类与断连状态显示一致性、Wi-Fi→蜂窝剥离过期 `lanAddress` 与手动 `force: true` 刷新抢占前台刷新、`FolderBrowserLoader` 中断保留 `needsRetry` 与 `DSMClient` 25,000 条截断标记，以及基于环回 `NWListener` 的覆盖端点真实探活和 `code 119` 会话重建单次重试。

---

## 离线与模拟器实测结果（全部于末次改动后运行）

- 命令：`xcodebuild -workspace /Users/lagransun/workspace/Nastart/ios/Nastart/Nastart.xcworkspace -scheme Nastart -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 17e' CODE_SIGNING_ALLOWED=NO -parallel-testing-enabled NO -only-testing:NastartTests/T05EndpointAndBrowserTests -only-testing:NastartTests/AgentContractAndLifecycleTests -only-testing:NastartTests/LaunchpadAgentHealthTests -only-testing:NastartTests/TaskNotificationTests -only-testing:NastartTests/NonPlaybackPolicyTests/testPrivateNetworkClassification ... test`
- 结果：**33/33 通过，0 失败，0 跳过**（`TEST SUCCEEDED`，1.877s）：
  - `T05EndpointAndBrowserTests`：**5/5 通过**
  - `AgentContractAndLifecycleTests`：**5/5 通过**
  - `LaunchpadAgentHealthTests`：**8/8 通过**
  - `NonPlaybackPolicyTests`（目录状态机 8 项 + 私网分类 1 项）：**9/9 通过**
  - `TaskNotificationTests`：**6/6 通过**

---

## 未测项与待 Muse 真机验收项

- **未在真机与真实 NAS 构建验证**：尚未签名构建并安装到 iPhone 13 / iPad / iPhone 18，真实多页目录、DSM 断连/119 恢复、蜂窝切网及覆盖端点探活待 Muse 实测。
- **待 Muse 真机验收清单**：
  1. 基于 `/Users/lagransun/workspace/Nastart` 重新签名构建 Debug 包并逐机保留覆盖安装（iPhone 13、iPad；iPhone 18 仅在明确授权窗口且严格保留原有域名+端口）。
  2. **连接页与端点覆写**：进入 DSM 连接页检查新增「访问位置（内网/外网）」选择器及 Tailscale/单标签域名协议解锁；给任一服务设置自定义端点并保存，检查服务状态立即按覆写地址探活刷新；确认首页与服务详情页在 DSM 离线时显示一致。
  3. **文件浏览与设备诊断**：浏览空子目录不触发首页全量刷新；在子目录内搜索父目录关键字不误中所有子项；加载中返回再进入不会误报空目录；进入视频/音频/ISO 详情检查新增「外部打开」可用；打开设备详情核对诊断行不再写死。
  4. **切网与 iPhone 18 授权窗**：如在授权窗口回归蜂窝切网，确认离开 Wi-Fi 后剥离过期内网路线、iPhone 18 仍保留「域名+端口」且 `119` 过期能触发会话重建。

---

## 下一开发批次

- 代码侧下一批按 [GLOBAL-AUDIT-REPAIR-PLAN-2026-12-01.md](../../../project/GLOBAL-AUDIT-REPAIR-PLAN-2026-12-01.md) 推进 **T06（自动检测与通知调度：`A-P1-03`、`A-P1-05` 事项部分）**。
