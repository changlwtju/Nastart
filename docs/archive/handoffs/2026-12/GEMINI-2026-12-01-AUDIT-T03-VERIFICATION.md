# Gemini T03 补丁核对与回归复测交接（2026-12-01）

## 1. 候选补丁与主工作区基线核对结论

- **候选补丁**：`/Users/lagransun/Library/Logs/Nastart-T02-20261201-l7vfd8ed/T03/t03-trust-candidate.patch`，实测 SHA-256 为 `c62c4a1081088e3da219afbe3f0f2805a68b95f060453481ce1cd1f092c2d545`。
- **主工作区当前基线**：`/Users/lagransun/workspace/Nastart`，`HEAD` 为 `aa35948e`（加在位未提交源码）。
- **冲突与原因核实（未强行合入）**：
  - 在 `/Users/lagransun/workspace/Nastart` 执行只读 `git apply --check` 与 `git apply -R --check` 均在以下 7 个文件报冲突，因此**未重复强行合入**：
    - `ios/Nastart/Nastart/Core/Stores/AppStateStores.swift`
    - `ios/Nastart/Nastart/Core/Stores/DSMClient.swift`
    - `ios/Nastart/Nastart/en.lproj/Localizable.strings`
    - `ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings`
    - `ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift`
    - `ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/WebDAV.swift`
    - `ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/WebDAVMediaResource.swift`
    - `ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/WebDAVMediaHTTPTests.swift`（共 8 个补丁文件、其中 7 个路径触发冲突检测）
  - **根本原因**：Codex 已于 2026-12-01 09:53–09:58 在主工作区完成 **T03 合入与加强**并产出签名 Debug 包 `1bd0872e` / `bc2f2a07`（详见 [CODEX-TO-MUSE-2026-12-01-AUDIT-T03-INTEGRATION.md](CODEX-TO-MUSE-2026-12-01-AUDIT-T03-INTEGRATION.md)），此后主工作区又继续合入了 **T04**（详见 [GEMINI-2026-12-01-AUDIT-T04-AGENT.md](GEMINI-2026-12-01-AUDIT-T04-AGENT.md)）。
  - 主工作区现行代码还包含对候选补丁的加强：例如 `CertificatePinStore.acceptPresentedCertificate` 改为先确认写入/可读叶证书锚再写入指纹；`NonPlaybackPolicyTests` 新增 `testUnreadableFingerprintRecordDoesNotEnrollAnAnchor` 与 `testConcurrentAnchorReadsAndCertificateChallengesKeepTheOriginalPin`（`CertificatePinStoreTests`）及 `testReleasedDSMClientLeavesInjectedSessionUsable`；`WebDAVMediaHTTPTests` 覆盖列表、NFO、封面图、直接读及池化 Range 锚验证。

---

## 2. 主工作区 T03 实现条目逐项核查

1. **证书指纹锁、损坏防御与变更拒连**：[AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift#L32-L165)
   - `CertificatePinStore` 使用同一把 `NSLock` 保护 `acceptPresentedCertificate`、`trustedCertificateData` 与 `clearAll`。
   - `loadPins()` 仅在 `errSecItemNotFound` 时视为空字典，其他钥匙串错误或解码失败返回 `nil`，外层直接拒绝，避免按空库采纳新指纹。
   - 已有 `pins[key]` 且指纹变化时记录 `diagnostics.certificate.pin_mismatch`（[Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings#L971) / [zh-Hans Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings#L971)）并拒绝连接、保留原指纹；读取时同时核对叶证书 SHA-256 与已存指纹一致。
2. **WebDAV 目录 / NFO / 封面 / 直读 / 池化 Range 接入 HTTPS 证书锚与系统信任**：[WebDAV.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/WebDAV.swift#L75-L290)、[WebDAVMediaResource.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/WebDAVMediaResource.swift#L83-L168)、[NastartApp.swift](../../../../ios/Nastart/Nastart/App/NastartApp.swift#L226-L236)
   - `BoundedWebDAVTransport`（`propfind`、`readNFO`、`readArtwork`）、`WebDAVMediaByteReader`（`DAVPlaybackTransport`）与 `WebDAVMediaResource.read` 均传入 `DAVCertificateAnchor`。
   - `DAVCertificateAnchor.credential(for:)` 校验 `NSURLAuthenticationMethodServerTrust`、`host`（不区分大小写）、`port`（HTTPS 默认 443）、叶证书精确字节匹配 `data`、`SecPolicyCreateSSL(true, host)` 及仅锚定该证书评估通过；未配置锚时走系统信任默认评估；传输层在 `DAVPlaybackTransport.deinit` 及 `DAVRequestOperation.urlSession(_:task:didCompleteWithError:)`（非共享传输时）调用 `invalidateAndCancel()`。
   - 端到端通过 [NetworkMediaTLSAnchorRegistry.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/NetworkMediaTLSAnchorRegistry.swift) 读取对应主机和端口的受信任证书。
3. **DSM 客户端自建 `URLSession` 收尾**：[DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift#L372-L402)、[ServiceHealthProbe.swift](../../../../ios/Nastart/Nastart/Core/Stores/ServiceHealthProbe.swift#L65-L68)
   - `DSMClient` 通过 `ownsURLSession = urlSession == nil` 区分自建会话与外部注入会话，在 `deinit` 中仅对自建会话调用 `urlSession.finishTasksAndInvalidate()`；`ServiceHealthProbe.probe` 每次创建临时 `DSMClient(baseURL: target.url, ...)`，返回后即触发该临时会话的释放。
4. **FTPS 自签锚回归**：[FTPWire.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/FTPWire.swift#L64-L110)
   - 通过 `SecPolicyCreateSSL` + `anchor` 锚定与 `pin` 比对验证，禁止 TLS tickets/resumption 以确保控制与数据连接均执行完整证书验证。

---

## 3. 本次复测命令与精确结果（全部于当前主工作区运行）

1. **macOS NetworkMedia（FTPS + WebDAV 定向 24/24）**：
   - 命令：`swift test --package-path ios/Nastart/Packages/NetworkMedia --filter "FTPLibrarySourceTests|WebDAVMediaHTTPTests"`
   - 结果：**24/24 通过，0 失败**（4.999s）：
     - `FTPLibrarySourceTests`：**12/12 通过**（含 `testExplicitFTPSAnchorRegistrationAnd206Range`、`testImplicitFTPSAnchorRegistrationAnd206Range`、`testUntrustedFTPSStopsBeforeSendingCredentials`）
     - `WebDAVMediaHTTPTests`：**12/12 通过**（含 `testApprovedHTTPSAnchorIsUsedForListingMetadataArtworkAndRanges`、`testPrecancelAndInFlightCancelStopTheOwnedRead`）
2. **iOS 洁净临时模拟器宿主回归（iPhone 17e / iOS 26.5，开启常规模拟器签名）**：
   - 命令：`xcodebuild -workspace /Users/lagransun/workspace/Nastart/ios/Nastart/Nastart.xcworkspace -scheme Nastart -configuration Debug -destination "platform=iOS Simulator,id=$SIM_ID" -parallel-testing-enabled NO ... test`（测试结束后自动关停并删除临时模拟器）
   - 结果：**20/20 通过，0 失败，0 跳过**（`TEST SUCCEEDED`）：
     - `CertificatePinStoreTests`：**3/3 通过**（原指纹保留/换证拒绝/重置、损坏记录不误采纳、并发读与挑战一致性）
     - `DSMRememberedLoginTests`：**5/5 通过**
     - `HostedTMDBCredentialVaultTests`：**1/1 通过**
     - `NonPlaybackPolicyTests`（T03/固定域名/探活取消定向 7 项）：**7/7 通过**（含 `testReleasedDSMClientLeavesInjectedSessionUsable`、`testFixedDSMAddressRestoresOnlyDomainAndPersistsAcrossDiscoveredLANAndRestart`、`testCancellingAutomaticRestoreCancelsAllProbesWithoutCredentialPOST`）
     - `AgentContractAndLifecycleTests`（T04 顺带回归）：**4/4 通过**
   - 注：若在命令行传入 `CODE_SIGNING_ALLOWED=NO`，未签名的模拟器无 Keychain entitlement，会导致 `CertificatePinStoreTests` 3 项的钥匙串读写断言失败；使用 Xcode 默认模拟器签名即 3/3 全过。

---

## 4. 失败及未测项

- **本地/模拟器无失败项**。
- **未测项**：真实设备（iPhone 13 / iPad / iPhone 18）真机签名安装、真实 NAS 与受控隔离 TLS 换证服务实测仍未执行，由 Muse 负责（`1bd0872e`/`bc2f2a07` 为 T01～T03 签名包，当前工作区另含 T04，请 Muse 按需选择直接验收 `1bd0872e` 或基于主工作区重签构建）。
