# Batch S1 / S2（`T07` 同步调度、`T08` SFTP 并发与越根、`A-P0-04` 默认传输收紧）交接（2026-12-02）

- **交付方**：Gemini
- **日期**：2026-12-02
- **代码基准**：`main`（基于 `f2b4bc0`，新增 9 处代码/测试文件改动）
- **最终构建产物（本批验收基线）**：
  - `Nastart.app`（Debug-iphoneos）：`/Users/lagransun/Library/Logs/Nastart-U0-20261202/DerivedData/Build/Products/Debug-iphoneos/Nastart.app`
    - 二进制 `Nastart` SHA-256：`ed78a716ad30ac8a2fd42e190eee3a3383f81836bbb9080322472d56e385dd9a`
  - `NastartTV.app`（Debug-appletvos）：`/Users/lagransun/Library/Logs/NastartTV-U0-20261202/DerivedData/Build/Products/Debug-appletvos/NastartTV.app`
    - 二进制 `NastartTV` SHA-256：`1ff37494cfd91514d238d695fc7f6ecb01f70f17cfca6fe49cf29d9b133f0cf5`
- **私有证据目录（仓库外）**：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/20261202-s1s2/{ipad,appletv,iphone13}/`

---

## 一、本批代码修复清单（9 处代码/测试文件改动）

| 归属编号 | 修改文件 | 修复内容 |
|---|---|---|
| `T07`（写路径同步调度、Plus 到期拦截与防丢写） | [CloudSyncStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/CloudSyncStore.swift)、[NastartApp.swift](../../../../ios/Nastart/Nastart/App/NastartApp.swift)、[NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift) | 为 `CloudSyncStore` 新增 `bind(dataStore:appearanceStore:isSyncEntitled:)` 与 `pauseForEntitlementExpiration()`；使 `observeDataStoreChange(in:)` 与 `observePreferencesChange()`（返回真变更布尔值，消除 `UserDefaults` 回环）在授权且启用时自动触发 `scheduleSync`；为 `syncNow` 增加 `needsFollowUpSync` 防同步期间编辑丢失；在 `scheduleSync`、`syncNow` 与 `checkSynchronization()` 全链路执行 `isSyncEntitled()` 门控并在 `NastartApp` 监听 `entitlementStore.hasPlus` 到期/续期自动暂停或恢复同步；新增 `testBindSchedulesSyncOnChangesAndBlocksWhenPlusExpires` 与 `testSyncNowQueuesFollowUpSyncForEditDuringInFlightWrite`。 |
| `T08`（SFTP 并发首读、中间符号链接与即时取消） | [SFTPClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SFTPClient.swift)、[NIOSSHSFTPTransport.swift](../../../../ios/Nastart/Nastart/Core/Stores/NIOSSHSFTPTransport.swift)、[SFTPClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/SFTPClientTests.swift) | 为 `SFTPV3Session` 请求增加串行队列避免并行分包乱序，新增 `SFTPPathResolver.intermediatePOSIXPaths` 与 `verifyNoSymlinkComponents` 在列表、NFO、海报及媒体读取阶段逐段拦截根下中间目录符号链接；重做 `SFTPMediaResource.StreamWorker` 以 FIFO 串行调度消除并发首读（concurrent first reads）重复建立 SSH 会话与泄漏句柄的 Actor 重入竞态，并在错误/取消路径下 `await teardown()` 强制关句柄与关会话；为 `SFTPNIOChannelStream.readChunk()` 接入 `withTaskCancellationHandler` 即时唤醒取消。补充 `testConcurrentFirstReadsShareOneConnectionAndCleanHandlesOnError` 与 `testIntermediateSymlinkAncestorUnderRootAndPermissionDeniedRejected`。 |
| `A-P0-04`（Plex / AudioStation 默认传输收紧） | [PlexStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/PlexStore.swift)、[AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)、[LaunchpadMediaLibraryViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadMediaLibraryViews.swift) | `PlexStore.connectDirect` 对未写协议头的非私有/公网主机默认补 `https://`（仅私有网段默认 `http://`），并将 `MediaPlaybackRequest.allowsSelfSignedCertificates` 改随 `pinnedCertificateData != nil \|\| shouldTrustSelfSigned` 而非写死 `true`；`AudioStationStore` / `AudioStationLibraryView` 与 `LaunchpadMediaLibraryViews` 缺省自签参数收紧为随 `dsmSession?.allowsSelfSignedCertificates ?? false`（不再默认 `true`）。 |

---

## 二、离线与模拟器测试结果

1. **`NetworkMediaTests`（macOS SwiftPM）**：`SFTPClientTests|FTPClientContractTests|FTPClientIntegrationTests|FTPLibrarySourceTests|FTPPathTests|AudioStationClientTests|EmbyClientTests|PlexClientTests|SubsonicClientTests|WebDAVConnectionFieldsTests|WebDAVMediaHTTPTests|WebDAVMediaResourceTests|SMBLibrarySourceTests` → 执行 **102 项**，其中 SFTP、FTP/FTPS、Audio Station、Emby、Plex、Subsonic、WebDAV **96/96 通过，0 失败**（另 6 项 `SMBLibrarySourceTests` 因未设 `NASTART_SMB_FIXTURE_PYTHON` 环境变量按预期跳过）。
2. **`NastartTests`（`iPhone 17e` 模拟器 `AA9731E7-B98F-4721-914C-7BFD0337FD33`）**：**48 项通过，0 失败**（`AppearanceStoreInjectionTests` 6/6、`CloudSyncRecordSplitTests` 7/7、`CloudSyncStatusTests` 9/9 含 2 项新测、`CloudSyncTaskTombstoneTests` 4/4、`CloudSyncTwoDeviceTests` 7/7、`MiniPlayerTests` 13/13、`ServiceVisibilityIdentityTests` 2/2）。
3. **真机签名编译校验**：`Nastart.app`（`IOS_CODESIGN_OK`，`ed78a716…`）与 `NastartTV.app`（`TV_CODESIGN_OK`，`1ff37494…`）均零错误签出。

---

## 三、在位三台真机保留数据部署与核对

> `iPhone 18 Pro Max`（`00008160-001468D401A0000A`）随用户外出处于 `unavailable`，全程未触碰。

| 设备 | 型号 / 系统 / UDID | 安装包哈希 | 保留安装前 → 后 PID 与偏好核对 | 启动与截图核对 |
|---|---|---|---|---|
| **iPad (A16)** | `iPad15,7` / `iPadOS 26.6` / `00008120-000865400C920032` | `ed78a716…` | `7340` → 保留覆盖 → 无参正常拉起 `7357`；`29` 键全等（`diff_keys=[]`）。 | `post-install-launch.png`（`1640×2360`）正常。 |
| **Apple TV 4K** | `AppleTV14,1` / `tvOS 27.2` / `00008110-000235903E99801E` | `1ff37494…` | `6423` → 保留覆盖 → 无参正常拉起 `6449`；`19` 键全等（`diff_keys=[]`）。 | `post-install-launch.png`（`3840×2160`）正常。 |
| **iPhone 13** | `iPhone14,5` / `iOS 16.3.1` / `00008110-001E543122E0401E` | `ed78a716…` | `30383` → 保留覆盖 → 无参正常拉起 `30432`；`38` 键全等（`diff_keys=[]`）。 | `post-install-launch.png` 启动台主画面正常。 |

---

## 四、后续接续

- **`T07` 保留**：`.unlimitedCards` / `.multipleDevices` / `.moreReminders` 具体免费额度和 tvOS 付费主题策略需待产品拍板；真实 CloudKit 容器同步与 Sandbox 留归 `T15`。
- **`T08` 保留**：真实隔离 SFTP/FTPS/SMB 服务真机流媒体验收，及历史 `SMB 越根 blocker`。
- **下一波建议**：按 [全盘优化工作计划](../../../project/MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md) 推进 **Wave 2：`T09`/`T10`（媒体库补齐） + `T11`（iOS 播放器）**，并视用户今日 UI 评估与配对码就位推进 Phase 1 剩余真机验项。
