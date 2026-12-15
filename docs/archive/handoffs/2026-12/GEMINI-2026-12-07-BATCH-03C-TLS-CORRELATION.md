# 第 3C 批 TLS 可观测性与单次请求 ID 关联交接（2026-12-07）

## 1. 承接前提与真机回执登记

- 依据回执：[MUSE-2026-12-07-BATCH-03C-ARTWORK-TLS-BUFFERING-DEVICE-RECEIPT.md](MUSE-2026-12-07-BATCH-03C-ARTWORK-TLS-BUFFERING-DEVICE-RECEIPT.md)（iPhone 13 `iOS 16.3.1 (20D67)`，UDID `00008110-001E543122E0401E`，签名主程序 SHA-256 `e0bff60946b4169bf247ea1021626966bd1991239ac14fc7b4eb2cc6161fb340`）。
- **已通过且保留不重写的真机行为**：
  1. Audio Station《夜曲》默认 `320k` 转码在 `cover.cgi` 404 时由 `direct-embedded-prefix ext=flac`（同曲同授权原流文件头）兜底出图，重选命中 `same-song-cache`，主播放器、迷你条与 SpringBoard 下拉媒体卡均有图（真实锁屏点亮抓拍黑屏无标题，锁屏物理点亮保持待验）。
  2. 《蓝色风暴》起播缓冲期 17:31:30 暂停后 17:31:32/17:31:35 保持 `00:00` 与「播放」按钮，17:31:40 恢复后推进至 `00:03`（未清缓存实证，未采物理扬声器实声，实声保持待验）。
- 本轮未自动覆装真机，未修改真实 NAS 文件、歌单、凭据、保存端点或证书策略。

## 2. 两条真机 TLS 诊断缺口定位（可核验源码依据）

1. **为何 `dsmClient` `pin_mismatch` 记录 `requestID=-`**：
   - [DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift) 原 `DSMCertificateTrustDelegate` 构造 `TLSPinDiagnosticsContext(stage: "dsmClient", targetURL: ...)` 时未传入 `requestID`（缺省为 `nil` → 日志输出 `-`），且 `DSMClient` 四个 `urlSession` 请求点（`idempotentData`、`dataWithAbsoluteTimeout`、`endpointProbeResponse`、`sniffWebUIEndpoint`）直接调用 `urlSession.data(for:)`，未向 `URLSessionTask.taskDescription` 写入单次请求 ID（[LANDiscoveryService.swift](../../../../ios/Nastart/Nastart/Core/Stores/LANDiscoveryService.swift) 亦共用该委托）。
2. **为何 `requestID=62E77E8E`（`probe_succeeded` `HTTP 206`）未采到 `diagnostics.media.probe_tls_decision`**：
   - [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift) 原 `MediaProbeTrustDelegate` 仅在 `urlSession(_:didReceive:completionHandler:)` 回调内部调用 `recordDecision(...)`。
   - 当 `MediaPlaybackProbe.probeAudio` 执行 `session.bytes(for: request)` 且目标为明文 `http://`（无 TLS 握手），或为 `https://` 但系统层直接处理/复用 TLS 会话而未向 `URLSessionDelegate` 派发 `NSURLAuthenticationMethodServerTrust` 质询时，证书回调不会被触发，原代码既未写 `probe_tls_decision(decision=notObserved)`，也未在 `probe_succeeded`/`probe_failed` 区分「已执行回调 / 未观察到回调 / 明确拒绝」。

## 3. 本轮最小改动

1. **[DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift) & [LANDiscoveryService.swift](../../../../ios/Nastart/Nastart/Core/Stores/LANDiscoveryService.swift)**：
   - 新增 `DSMClient.makeRequestID()` 与 `DSMClient.data(for:on:requestID:)`（本地 `URLSessionDataTask.taskDescription = requestID`，不经 HTTP Header 发送，保留 `Task` 取消传递），接入 `call`/`idempotentData`/`dataWithAbsoluteTimeout`/`endpointProbeResponse`/`sniffWebUIEndpoint`（`folder_response` 同步带 `requestID`）以及 `LANDiscoveryService`。
   - `DSMCertificateTrustDelegate` 支持注入 `stage`、`fallbackRequestID`（`DSMClient` 传 `diagnosticClientID`）与 `pinStore: CertificatePinStore`，优先读取 `task.taskDescription` 写入 `TLSPinDiagnosticsContext.requestID`，确保 `pin_mismatch` 不再出现 `requestID=-`；证书不符时仍严格 `.cancelAuthenticationChallenge`，不放宽校验。
2. **[LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)**：
   - `MediaProbeTrustDelegate` 线程安全记录 `observedDecisions`，提供 `decisionCount`、`callbackState(since:)`（严格区分 `executed:<decision>`、`rejected` 与 `notObserved`）及 `recordUnobservedIfNeeded(scheme:targetURL:since:stageOverride:)`，并支持 `pinStore` 注入。
   - `MediaPlaybackProbe.probeAudio` 与 `probePlaylistChild` 在 `probe_succeeded` / `probe_invalid_response` / `probe_failed` 附带 `tlsCallback`（`executed:*` / `rejected` / `notObserved`），且当未触发证书回调时主动补记 `diagnostics.media.probe_tls_decision`（`decision=notObserved`，`reason=plaintextHTTP` 或 `noChallengeFromURLSession`）。
3. **[AudioLyricsTests.swift](../../../../ios/Nastart/NastartTests/AudioLyricsTests.swift)**：
   - 扩充 `testCertificatePinMismatchLogsRedactedRequestCorrelationWithoutBypass`，校验 HTTP `206` 探针落 `tlsCallback=notObserved` 与 `probe_tls_decision(decision=notObserved, reason=plaintextHTTP)`。
   - 新增 `testDSMClientRequestIDCorrelationMultiPortPinMismatchAndProbeCallbackStates`，使用两张独立 X.509 DER 证书构造真实 `SecTrust` 质询，在同一脱敏主机两个端口（`:5001` vs `:5006`）隔离验证：`dsmClient` 单次 `requestID` 与兜底 ID 不为 `-`、`pin_mismatch` 严格取消而不修改已有 pin、同主机另一端口独立 pin 与 `MediaProbeTrustDelegate` 三态（`executed:storedCertificate`、`rejected`、`notObserved`/`noChallengeFromURLSession`）以及 `DSMClient.data(for:on:requestID:)` 本地 HTTP 执行。

## 4. 本轮编译与测试结果（均在最终改码后实跑）

| 检查项 | 设备/目标 | 结果 | 备注 |
| --- | --- | --- | --- |
| `NastartTests` 定向音频/TLS/队列/通知/迷你条 | iPhone Simulator (`FB419079-E9C7-40A0-97D9-7F884CED5777`) | **101/101 通过，0 失败** | `AudioLyricsTests` 50/50、`CertificatePinStoreTests` 3/3、`MediaPlaybackQueueTests` 21/21、`MiniPlayerTests` 16/16、`TaskNotificationTests` 11/11 |
| `NastartUITests/OfflineMediaUITests` | iPhone Simulator (`FB419079-E9C7-40A0-97D9-7F884CED5777`) | **12/12 音频 UI 通过**；4 WebDAV 通过；2 iPad 用例跳过；**1 失败** | 唯一失败为历史非音频用例 `testWebDAVPasswordVisibilityWithTouchAndKeyboard`（`offline.connection.togglePassword` 不可点击）；2 项 Tablet UI 仅适用 iPad |
| `Nastart` Generic iOS Release | `generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED** | 无代码签名环境通用 Release 编译通过 |
| `NastartTV` Generic tvOS Release | `generic/platform=tvOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED** | 无代码签名环境通用 Release 编译通过 |

## 5. 待 Muse 后续真机验证（保持待验，未标通过）

- 用本轮源码构建并保数据覆装后，在真实 HTTPS 场景核：
  1. `dsmClient` `pin_mismatch`（如有）不再出现 `requestID=-`；
  2. 流探针 `probe_succeeded` / `probe_failed` 明确附带 `tlsCallback`（`executed:*` / `rejected` / `notObserved`）及对应 `probe_tls_decision`；
  3. 点亮真实锁屏截取带图带标题画面（人工/物理屏幕取证）；
  4. 《蓝色风暴》物理扬声器出声采样；
  5. 继续保留待验：自然私网→4G 切网选路、原生 Navidrome 曲库/服务端喜欢与歌单边界、CoreDevice `4016` 设备（Apple TV 4K & iPhone 18 Pro Max）及长无损/冷门真实格式样本。

## 6. Muse 实机回执登记（2026-12-07 18:33–18:37）

- 回执：[MUSE-2026-12-07-BATCH-03C-TLS-CORRELATION-DEVICE-RECEIPT.md](MUSE-2026-12-07-BATCH-03C-TLS-CORRELATION-DEVICE-RECEIPT.md)（iPhone 13 `iOS 16.3.1 (20D67)`，签名主程序 `669f6910ed71aa6648a268646b8fdbede72c0194a6900c2a2f4b85d60d7e344d`，18:34:51 InstallComplete，覆装前后及普通启动 44 键偏好字节一致）。
- **已转实机通过（不再重测）**：
  1. `dsmClient` `pin_mismatch` 三次（`B228F6B3`、`37AC63FA`、`D7974A48`）均带 8 位 `requestID` 且未放宽证书校验/未见转成功；
  2. 《夜曲》`mediaProbe`（`C54C38ED`）与 `206 audio/mpeg` 同 ID 对齐，记录 `tlsCallback=notObserved`、`reason=noChallengeFromURLSession`（同主机不同端口，未将未观察回调视作校验通过或绕过）；
  3. 实际锁屏短亮屏显示《夜曲》、周杰伦与封面，解锁恢复正常。
- **仍保留待验（未标通过）**：
  - 物理扬声器实声（本次 MacBook 内建麦 8 秒播放→暂停对照无可靠声学差异且未留环境录音，**不判产品失败**，留近距离麦克风或现场有声录像验证）；
  - **iPhone 18 Pro Max（`iOS 27.0 / 24A8428`）已恢复连通可读 App 列表，列为下一独立签装窗口优先项**（保留原 DSM 域名与端口）；
  - Apple TV 4K 仍 `4016 (0xFB0)`；自然私网→4G（本次 `routePrivate=no` 未切 4G）、原生 Navidrome 与冷门真实样本继续待验。
