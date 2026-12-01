# 2026-11-30 第 5 号大目标：SFTP + FTP/FTPS 闭环（全端源码落地、TLS 会话复用修复与设备部署）

## 实现内容

1. **FTP / FTPS 闭环与 TLS 会话复用修复（`NetworkMedia` + iOS/iPadOS）**：
   - 新增 [NetworkMediaTLSAnchorRegistry.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/NetworkMediaTLSAnchorRegistry.swift)，并在 [WebDAVConnectionFields.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/WebDAVConnectionFields.swift) 将解析得到的证书锚点传入 `FTPLibrarySource` 与 `FTPMediaResource`。
   - 修复 [FTPWire.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/FTPWire.swift) 在 TLS 通道上的隐藏会话复用缺陷：在 `NWProtocolTLS.Options` 显式禁用 TLS tickets 与 session resumption（`sec_protocol_options_set_tls_tickets_enabled(..., false)` / `sec_protocol_options_set_tls_resumption_enabled(..., false)`），确保 `FTPLibrarySource` 扫描之后再次发起 `FTPMediaResource` 拉流时 `verify_block` 仍稳定执行，不再因 `FTPTrustState` 为空而误报 `FTPReadError.tlsUnverified`。
   - iOS/iPadOS 端在 [NastartApp.swift](../../../../ios/Nastart/Nastart/App/NastartApp.swift) 注册 `NetworkMediaTLSAnchorRegistry`，按协议默认端口（`ftps: 990`、`ftpes/ftp: 21`、`https: 443`、`http: 80`）衔接 `CertificatePinStore.shared.trustedCertificateData`。
   - 在 [ftp_media_fixture.py](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/Fixtures/ftp_media_fixture.py) 与 [FTPLibrarySourceTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/FTPLibrarySourceTests.swift) 补齐显式 `ftpes://`、隐式 `ftps://` 锚点扫描、NFO 读取、`WebDAVPlaybackSession` HTTP `206` Byte-Range 流式播放及未信任证书前置阻断回归。

2. **纯 Swift RFC SFTP v3 只读协议与传输（`NetworkMedia` + iOS/iPadOS + Apple TV）**：
   - 保持 `NetworkMedia/Package.swift` 零外部远程依赖：新增 [SFTPClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SFTPClient.swift)，实现纯 Swift SFTP v3 二进制封包编解码（`INIT`/`VERSION`/`LSTAT`/`FSTAT`/`OPENDIR`/`READDIR`/`OPEN` 只读标志/`READ`/`CLOSE`）、`SFTPTransportRegistry`（连接器与主机公钥 TOFU 查找/保存回调）、`SFTPLibrarySource`（实现 `ReadOnlyDirectorySource`/`ReadOnlyMetadataSource`/`ReadOnlyArtworkSource`，过滤符号链接与越根路径、限制 NFO `256 KiB` / 海报 `2 MiB`、错误密码/未信任指纹零重试）及 `SFTPMediaResource`（实现 `NetworkMediaByteReader`，按 `128 KiB` 分片拼接服务器短读、校验 `size/mtime` 新鲜度并在文件变更时抛出 `.staleFile`）。
   - 扩展 [Models.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/Models.swift)（`WebDAVScope(storageAddress:)` 与 `sameOrigin` 支持 `sftp://` 默认端口 `22`）、[WebDAVConnectionFields.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/WebDAVConnectionFields.swift)（`.sftp` 方案与协议分发）、[NetworkMediaPlaybackSource.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/NetworkMediaPlaybackSource.swift) 与 [NetworkLibraryPlaybackView.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/NetworkLibraryPlaybackView.swift)。
   - 更新 [LibraryViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryViews.swift)：「添加存储源」在 `SFTPTransportRegistry.isConfigured` 下开放「添加 SFTP」，表单与连接编辑器支持 SFTP 端口/说明文案、错误本地化与首次连接 `SFTPError.hostKeyUntrusted` SHA-256 指纹确认弹窗（仅用户点击「信任并继续」后保存公钥并重试，密钥变更触发 `.hostKeyChanged` 立即阻断）。
   - 新增 [NIOSSHSFTPTransport.swift](../../../../ios/Nastart/Nastart/Core/Stores/NIOSSHSFTPTransport.swift)（基于已链接 `NIOSSH` 实现严格 TOFU 公钥校验 + 单次密码鉴权 + `"sftp"` 子系统双向通道及 Keychain 隔离存储 `SFTPHostKeyStore`），同时在 [NastartApp.swift](../../../../ios/Nastart/Nastart/App/NastartApp.swift) 与 [NastartTVApp.swift](../../../../tvos/NastartTV/Sources/NastartTVApp.swift)（`NastartTV` 工程同步链接 `NIOSSH`）完成全端注册。

## 验证结果

1. **`NetworkMediaTests`（SwiftPM macOS）**：全量运行 **386 项执行（6 项既跳过，0 失败）**，含 [FTPLibrarySourceTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/FTPLibrarySourceTests.swift)（12 项，含显/隐式 FTPS `206` 范围回环）、[FTPClientIntegrationTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/FTPClientIntegrationTests.swift)（22 项）及 [SFTPClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/SFTPClientTests.swift)（3 项）。
2. **iOS `NastartTests`（`iPhone 17e` Simulator，`Xcode 26.6`，`arm64`）**：
   - 全量运行 **824 项执行（2 项跳过，2 失败）**：[SFTPTransportTests.swift](../../../../ios/Nastart/NastartTests/SFTPTransportTests.swift) **4/4 全过**（包含实跑 `NIOSSH` TCP 加密握手 → 未 Pin 前置拒信 `hostKeyUntrusted` → 换钥拦截 `hostKeyChanged` → 错密码零重试 → `"sftp"` 子系统建链）；
   - `NonPlaybackPolicyTests.testMediaRangePolicyDoesNotTurnMalformedRangesIntoAnOpenResponse` 为既有基线失败；`PlaybackNextCoreTests.testVODPrewarmUsesItsFullDeadlineWhileProxyBuffersAMovingResponse` 在并行资源竞争下失败，随后单独无竞争 `test-without-building` 复跑 **1/1 通过**（`TEST EXECUTE SUCCEEDED`）。
3. **tvOS `NastartTVTests`（临时 `Apple TV 4K 3rd gen` Simulator，`tvOS 27.2`，`arm64`，含 `NIOSSH` 链接）**：全量运行 **79 项执行，0 失败**（测毕已删除临时模拟器）。
4. **真机签名与安装核对（`2026-11-30`）**：
   - **`NastartTV.app`**（`Debug-appletvos`，`codesign --verify --deep --strict` 通过，主二进制 SHA-256 `626df8e6271dca12e190a6926f19da6cdc3c1e7596a664373783542f9cecdc1a`）：
     - **Apple TV**（`00008110-000235903E99801E`）：保留数据覆盖成功（`prefs before=19 after=19 equal=True`）并已拉起。
   - **`Nastart.app`**（`Debug-iphoneos`，`codesign --verify --deep --strict` 通过，主二进制 SHA-256 `8c5d3b517893d4e9432c5941c5bed4b245f5ebfa9719490b490338210b3ea5a7`）：
     - **iPad A16**（`00008120-000865400C920032`）：保留数据覆盖成功（`prefs before=29 after=29 equal=True`）并已拉起。
     - **iPhone 18 Pro Max**（`00008160-001468D401A0000A`）：保留数据覆盖成功（`prefs before=33 after=33 equal=True`）；设备处于锁屏状态，系统拒绝自动拉起（`FBSOpenApplicationErrorDomain error 7`）。
     - **iPhone 13**（`00008110-001E543122E0401E`）：`ios-deploy` 返回 `Error 0xe800000b: Not connected to the device. AMDeviceValidatePairing(device)`，本轮未能完成覆盖安装，仍保留旧包待用户解锁并用 USB 重新配对后补装 `8c5d3b51…`。

## 待真机复核与下一步

- 用户解锁并重新配对信任 `iPhone 13` USB 后补装 `Nastart.app`（`8c5d3b51…`）；并在真机现场实测 SFTP（首次 SSH SHA-256 指纹弹窗确认、变更指纹拦截、目录扫描、NFO/封面及视频拖动）与 FTPS（显式/隐式证书锚点续流）。
- 下一步按 [大目标总纲](../../../project/BIG-TARGETS-ROADMAP.md) 推进第 6 号大目标（事项与通知）或先配合真机验收第 4/5 号服务闭环。
