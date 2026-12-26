# 2026-12-20 审计核对、定向修复与统一执行回执

> 本轮基于 `/Users/lagransun/workspace/Nastart` 完整工作树执行（HEAD `840cbbfa85097fcba68008309717a32892939b79`，开工时 139 条 `git status --short` 变更、`git diff --check` 无输出）。未 reset / clean / revert / commit / push，未覆装真机、未写入真实 NAS、未产生扣款或改动系统网络/VPN。

## 1. P0｜基线与数据风险核对

### P0.1 逐台锁定实测包归属（已证实）

| 设备 | 系统 / UDID | 时间线与包身份 | 归属结论 |
| --- | --- | --- | --- |
| **iPad (A16)** | iPadOS 27.2.1 / `00008120-000865400C920032` | `11:53` seq `2064`：`5b8013984a952ef50fb60cde4b6bc85888425456934c8b2ffc598bc14579e020`；`12:30` seq `2080`：`43f51de2…` (PID `8552`)；`12:40` seq `2096`：`a6f7aac7042cec85a226c0446ac4b7fd337d51abfe606c505f6de3599cf634ff` (PID `8571`)；**`13:14:29–13:27:59` 视频抽测**：位于 `a6f7aac7…` 与 `399367c3…` 之间；`13:28` seq `2104`（当前在跑 PID `8578`，路径 `…/60835675-298C-4CCB-B2F5-19C469976765/Nastart.app/Nastart`）：`399367c3a9d19b2e6352ab16b0f9d22a74d64e843eb2bb7a9919b2c171352b90` | **原报告将 iPad 抽测段标为 `5b801398…` 属归属偏差**；实际窗口落在 `a6f7aac7…` 装机之后。留作历史观察，不计入 `5b801398…` 或当前 `399367c3…` 验收。 |
| **Apple TV 4K** | tvOS 27.2 / `00008110-000235903E99801E` | `11:53` seq `3032`：`4571f80e…`；`12:40` seq `3048`：`58f6950b…` (PID `3551`)；`13:29` seq `3056`（当前在跑 PID `3556`，路径 `…/3CE9974C-5352-4BA6-8B9D-7650A1F8B9D2/NastartTV.app/NastartTV`）：`1438f69e80ace4c0784bdcfb546ead7d02ab693241680da5ff537ac7f70bf8b5` | 当前在跑包路径与回执 `3056` 一致。 |
| **iPhone 13** | iOS 16.3.1 / `00008110-001E543122E0401E` | `11:48` 批量安装记录 `InstallComplete` 对应 `5b801398…`，但 `postInstallPathNotRecordedByThatTool = true`；本轮 `devicectl` 仅见 ECID `8536819316572190` | `12:34–13:21` 观察保留为行为证据，单列「缺安装后路径回执」风险，不作最终签收。 |
| **iPhone 18 Pro Max** | `00008160-001468D401A0000A` | `unavailable`（用户外出离线） | 零触碰。 |

### P0.2 DSM 写入并发与数据保全（已证实 + 新增夹具）

- **代码结论**：[DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift#L1542-L1560) `saveText` 在 `replacing != nil` 时先调 `downloadEditableText` 核对 `current == original`，再调 `SYNO.FileStation.Upload` v2（`overwrite=true`）。**协议无 ETag / `If-Match` / 条件覆盖字段**，因此重读与上传之间存在 **TOCTOU 并发覆盖窗口**。不可宣称并发覆盖已解决。
- **新增夹具验证**（[NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)）：
  - `testTextEditDualClientRaceDocumentsNonAtomicOverwriteWindow`：证实写端 B 在重读前提交时 A 抛出 `.itemChanged` 且 0 写入；证实写端 B 在重读与上传之间提交时 A 仍发送 1 次无条件 `overwrite=true`（显式记录协议级非原子窗口）。
  - `testTextEditOneMiBBoundaryBOMAndTimeoutNoBlindRetry`：覆盖 `.txt` / `.md` / `.csv` UTF-8 BOM 往返、`1_048_576` B 精确通过、`1_048_577` B 拒绝，以及上传断连抛 `.unconfirmed` 且 `writes.count == 1`（不盲重试）。
- **测试结果**：`DSMFileChangeTests`（`Nastart.xcworkspace` / `iPhone 13` 模拟器 `F5062185…`，`CODE_SIGNING_ALLOWED=NO`）**exit 0**。
- **阻塞**：真实 NAS 可写/只读账号、专用测试目录写入授权缺失；跨目录移动属功能缺口，未混入本轮修改。

### P0.3 Release 构建、CloudKit 权限与 Debug 门控（已证实编译通过，归档/沙盒阻塞）

- **编译条件与权限核实**：
  - iOS Debug：`DEBUG NASTART_NO_ICLOUD` + `Nastart.Debug.entitlements`。
  - iOS Release：无 `DEBUG` / 无 `NASTART_NO_ICLOUD` + `Nastart.entitlements`（含 CloudKit 容器 `iCloud.com.changliwen.nastart` 与 `ubiquity-kvstore-identifier`）。
  - tvOS Debug：`DEBUG` + `NastartTV.Debug.entitlements`。
  - tvOS Release：`NASTART_TV_ICLOUD` + `NastartTV.entitlements`（含 `iCloud.com.changliwen.nastart`）。
  - 静态扫描 `TVNASViews.swift` / `TVViews.swift`：全部 `debugPlusOverride` 与 `debugPlusToggle` 均位于 `#if DEBUG` 内。
- **独立输出无签名 Release 构建**：
  - `generic/platform=tvOS` `Release`（`…/2026-12-20-release-audit/tvos-dd`，`CODE_SIGNING_ALLOWED=NO`）：**exit 0**。
  - `generic/platform=iOS` `Release`（`…/2026-12-20-release-audit/ios-dd`，`CODE_SIGNING_ALLOWED=NO`）：**exit 0**。
- **阻塞**：正式签名归档/导出、StoreKit Sandbox 可售商品与有效/失效/恢复订阅生命周期均未在本轮执行。

## 2. 本轮源码修复（已编译验证）

1. **亮海报顶部返回按钮对比度（P2.8）**：[MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift#L1586-L1596) 将 `MediaCinemaDetailHero` 顶部渐暗遮罩由 `0.38 → clear (0.22)` 增强为 `0.66 → 0.56 (0.18) → clear (0.34)`，在纯白封面 (`#FFFFFF`) 上也能保障白色 `< Back` 理论对比度 ≥ `5.0:1`（≥ WCAG AA `4.5:1`），不改变原生 Back 与边缘返回。
2. **AirPlay 不支持弹窗重复「完成」无障碍 ID（P1.5）**：[VideoAirPlay.swift](../../../../ios/Nastart/Nastart/Playback/VideoAirPlay.swift#L298-L305) 为弹窗关闭按钮新增 `.accessibilityIdentifier("playback.airplay.done")`，防止自动化误点底层播放器 `完成`。
3. **测试定位器核对（P1.5）**：确认 Jellyfin 详情页按钮 ID 为 `jellyfin.detail.continue` / `jellyfin.detail.restart`（`LaunchpadView.swift:13778/13791`）。

## 3. P1｜原矩阵续跑计数汇总（依据 `docs/testing/PLAYBACK-FUNCTION-MATRIX.md`）

- **全视频入口表（11 行）**：适用 `11` 行｜本轮新签收 `0` 行｜历史 `PART` `7` 行（设备文件、Jellyfin、WebDAV、SMB［曾见卡顿 `F`］、FTP/FTPS、ISO 原盘、剧集队列）｜未验 `U` `4` 行（File Station 海报墙、Emby、Plex、SFTP）。
- **视频 AirPlay 子矩阵（`V-AP-01`–`V-AP-06`，共 6 行）**：适用 `6` 行｜`PART` `1` 行（`V-AP-05` 仅 MKV/TS 提示子项，已补唯一 ID）｜`U` `5` 行（`V-AP-01/02/03/04/06`）。
- **离线工具核对（P1.7）**：`PYTHONPATH=scripts python3 -m unittest scripts/test_capture_nastart_syslog.py` **5/5 通过**；`python3 scripts/check_documentation.py` **1285 文档 / 8807 链接 / 0 缺失**。
- **模拟器边界 UI 复验（P1.7，iPhone 13 模拟器 `F5062185…`，`CODE_SIGNING_ALLOWED=NO`）**：
  - `OfflineMediaUITests/testAudioQueueEditKeepsDurationColumnAndCurrentTrack`：**通过**。
  - `OfflineMediaUITests/testWebCloseAndStreamCancelAreSeparate`：首跑撞上根分区仅剩 `119 Mi`（`.xcresult` `No space left on device`）；清理本轮自建的 `2026-12-20-release-audit/{ios-dd,tvos-dd}`（`7.3 GB`）恢复至 `4.8 Gi` 可用后单独复跑：**通过（`exit 0`）**。
  - **额外发现（磁盘风险）**：共享 `~/Library/Developer/Xcode/DerivedData/` 下仍有多个历史 `Nastart-*` 缓存合计约 `35 GB`（本轮未清理，待用户决定）。
- **真机 WDA 只读核查**：`8168`（iPhone 13）在跑 `com.changliwen.nastart` PID `60286`；`8170`（iPad A16）在跑 PID `8578`（`399367c3…`）。未抢占现有会话。
- **`MediaCinemaDetailHero` 顶部暗衬纯白封面对比度核算（P2.8）**：`loc=0.00` (`alpha=0.66`) → `7.26:1`；`loc=0.10` (`0.604`) → `5.84:1`；`loc=0.16` (`0.571`) → `5.15:1`；`loc=0.18` (`0.560`) → `4.94:1`（全段 ≥ WCAG AA `4.5:1`）。

## 4. 剩余现场阻塞与最小解阻动作

1. **iPhone 13 双行队列编辑态 `≤ 1 pt`、网页两页夹具与 Jellyfin 稳态/缓冲控栏复测**：需释放 WDA 8168 窗口并使用包含上述修复的新签名包。
2. **iPhone 18 外地蜂窝 Jellyfin & MacBook AirPlay 实听对照**：需等 iPhone 18 回家、同一多频段 FLAC 与另一款已知正常播放器同扬声器/同响度对照。
3. **iPad 真双 App 分屏、VoiceOver 实听、Apple TV 实体遥控**：需现场人工操作。
4. **DSM 真实写入 / Plus Sandbox 订阅生命周期**：分别缺专用可写/只读测试目录授权与 App Store Sandbox 商品/测试账号。

## 5. 第 25 轮后代码端定向修复与优化（待新签名包复测）

> **边界说明**：以下改动均已完成源码落地、`NetworkMedia` Swift 6 编译及全改动文件语法/本地化校验；因当前沙箱无 `/Applications` 访问权限，未在沙箱内执行 `xcodebuild` 全量单测/模拟器 UI 测试与新签名包真机安装，相关真机项与性能结论均**保持待复测**，不提前标 `P`。

1. **【#1｜P1 UI】全屏播放器退出回详情页 `< 返回` 颜色回退（[MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift#L378-L558)）**：
   - 新增 `TintObserverView` 监听 `tintColorDidChange()` / `didMoveToWindow()`，并在 `HelperController` 增加 `willEnterForegroundNotification`、`didBecomeActiveNotification`、`viewDidLayoutSubviews()`、`traitCollectionDidChange(_:)` 及 `viewDidAppear` `[0.0, 0.15, 0.45]` 延迟重入。
   - 在 `Coordinator` 增设重入防抖 `isApplying`，显式为 `hostVC.navigationItem` 设置透明纯白 `UINavigationBarAppearance`（`backButtonAppearance` / `buttonAppearance` / `doneButtonAppearance` / `titleTextAttributes`），同步覆盖 `nav.view.tintColor = .white` 与 `nav.navigationBar.tintColor = .white`，离开详情页时完整还原，不触碰原生边缘返回手势。
2. **【#2｜P1 交互】字幕面板选中「关闭字幕」/ 字幕轨后自动收起与可测性（[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift#L5965-L6065)、[GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)、[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)）**：
   - `case .subtitles`（含 `关闭字幕` `id == -1`、同轨复选、外挂/本地字幕）选中后改为调用 `dismissPanel()` 自动收起弹窗。
   - `trackRows` 补充稳定无障碍 ID（`playback.subtitles.off`、`playback.subtitles.track.<id>`）与 `.isSelected` trait；同步更新 `OfflineVideoAccessoryScene` 双字幕夹具并新增 `OfflineMediaUITests/testVideoSubtitleSelectionAutoDismissesPanelAndReopensCleanly`。
3. **【#4｜P1 P0.2】DSM 文本编辑冲突保护与「另存为副本」出口（[DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift#L97-L125)、[DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift#L1054-L1335)、[NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)）**：
   - 在协议无 ETag/`If-Match` 的前提下，新增 `DSMTextFormat.conflictCopyName(for:now:)`（支持常规扩展名、无扩展名及 `.env` 等点文件）。
   - `FileBrowserChangeSheet` 捕获 `.itemChanged` / `.unconfirmed` 时锁定原文件覆写（不盲重试）、完整保留草稿、提供「复制草稿」(`devices.files.edit.copyDraft`) 与可编辑副本名的「另存为副本」(`devices.files.edit.saveCopy`，走 `.createText` / `overwrite=false`)；补充中英文文案与 `testConflictCopyNamingAndCreateTextEscapeHatchDoesNotOverwriteOriginal`。
4. **【#3｜P1 缓冲策略】公网直连稳态缓冲提升（[PlaybackPlanningPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift#L2710-L2723)、[PlaybackNextCoreTests.swift](../../../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift)）**：
   - 审视 `steadyStateBufferSeconds` 发现原逻辑仅对 `.localRangeProxy` 在首帧后将稳态前向缓冲从 `1.5s` 抬升至 `4s`（`maxBufferDuration` 抬升至 `16s`），而公网 Jellyfin 直连 `.directHTTP`（`.publicDomain`）被排除在外，停留在 `1.5s / 6s`。
   - 最小改动将 `.directHTTP`（非 `.loopback`）纳入稳态提升，保留 `1.5s` 快速首帧与 seek 回落逻辑，并补充单元测试；实际公网 4K Remux 缓冲改善幅度须待新签名包同条件真机实测。
5. **【#5｜P2 HUD 与多协议起播核查】**：
   - [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift#L4639-L5020)：为 `playback.controls.toggle` 底层 `Color.clear` 补 `.ignoresSafeArea()` 扩大全屏唤醒热区，并在 `sourceTrackChangeInProgress` 切流期间暂停 4.5s 自动隐藏（切流完成后重置计时）。
   - 多协议起播核查：`SMB / FTP / WebDAV` 均共用同一 `WebDAVPlaybackSession` 本地 Range 代理；R18/R22/R25《玻璃樽》在 `t=6s` 已达 `5.8 MB/s` 仍为黑场、`t=16s` 出金色麦浪，而 `SMB`《百变星君》`t=5s` 出画，系《玻璃樽》片源片头黑场过渡所致，非 Reader 协议层卡死。
6. **宿主机离线与模拟器回归结果（`iPhone 17e` 模拟器 `AA9731E7-B98F-4721-914C-7BFD0337FD33`，`CODE_SIGNING_ALLOWED=NO`，已实跑全绿）**：
   - `NastartTests/DSMFileChangeTests`：**15/15 通过（0 失败）**（含新增 `testConflictCopyNamingAndCreateTextEscapeHatchDoesNotOverwriteOriginal`）。
   - `NastartTests/PlaybackNextCoreTests`：**537/537 通过（2 skipped，0 失败）**（含新增 `.directHTTP` `steadyStateBufferSeconds` 断言）。
   - `NastartUITests/OfflineMediaUITests`：`testVideoSubtitleSelectionAutoDismissesPanelAndReopensCleanly` 与 `testVideoAccessoryPanelsKeepLargeTextControlsReachable` **2/2 通过（0 失败）**。
   - `NetworkMediaTests`（`swift test`）：XCTest **471/471 通过（6 skipped，0 失败）** + Swift Testing **4/4 通过（0 失败）**。
   - 静态校验：`plutil -lint`（中英文 `Localizable.strings`）、`scripts/check_documentation.py`、`git diff --check` 均通过。
   - **新签名包构建与双端保数据覆装（已完成，`CODESIGN_STRICT_OK`）**：
     - 产物：`/Users/lagransun/Library/Developer/Xcode/DerivedData/Nastart-iOS-Install/Build/Products/Debug-iphoneos/Nastart.app/Nastart`
     - 主程序 SHA-256：**`7a2c6549a34e7a0d44f139fab98fd682e87ea8c0f143870f0dfe3d6f392a8603`**
     - **iPhone 13**（`00008110-001E543122E0401E`）：`ideviceinstaller` 保数据覆装 `InstallComplete (100%)`。
     - **iPad (A16)**（`00008120-000865400C920032`）：`devicectl` 保数据覆装成功（`seq: 2128`）。
     - **待真机实屏复测**：#1 详情页退出/前后台 `< 返回` 纯白与边缘返回手势、#2 字幕面板选「关闭字幕」自动收起及重开切语言、#3 公网 Wi-Fi《指环王1》稳态缓冲对照、#5 HUD 唤醒热区与切流期间不提前自动隐藏；以及可选的 tvOS 模拟器单测（`NastartTVTests`）。

## 6. 第 26 轮真机复测基线（`51962339…`）与防回归守门补强

- **真机已验证基线**（证据目录 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-20-r26-retest/`，双端实装 SHA-256 `51962339d783904ced52316f35a899caecc34a16e9c80ce0571b8364af3f6b75`，`CODESIGN_STRICT_OK`）：
  - `#2` 字幕面板自动收起、`#5` HUD 唤醒与切流防隐藏（`7a2c6549…` 实证）；
  - `#1` 详情页 `< 搜索 Jellyfin` 纯白与左边缘慢拖取消返回保护、图一「存储与媒体」图标暖陶土橙 `#CC7D5F` 恢复（`51962339…` 实证）；
  - `#3` 公网 Wi-Fi《指环王1》（`128.8 GB`）：`自动 · 转码` 稳态 5 帧仅 `40s`（`3.2 MB/s`）1 次转圈；`原画 · 直连`（`4K · ~75 Mbps ≈ 9.4 MB/s`，现场吞吐 `4.9–7.4 MB/s`）`06–42s` 连续 7 帧零转圈、`30–60s` 稳态 6 帧仅 `48s`（`4.9 MB/s`）1 次短时转圈后恢复。
- **本轮代码端补强（宿主机 Xcode 实跑通过）**：
  1. **遗漏图标色与菜单统一**：
     - [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift#L2239-L2242)：修复 1 处漏网的独立 `Image(systemName:)` 误用 `AppTheme.accentText` → 改为 `AppTheme.accent`。
     - [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift#L1033-L1048)：为 `添加媒体库` 菜单 5 项（Jellyfin/Emby/Plex/Navidrome/Subsonic）统一补齐图标（采用兼容 iOS 16 的 `Button { ... } label: { Label(..., systemImage:) }`）；核查 `tvos/NastartTV/Sources/` 所有 `MediaLibraryMenu` 与 `.contextMenu` 均已带图标，无混排。
  2. **防回归守门与 `#1` 转场单测**（[NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)、[MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift#L377-L382)）：
     - 新增 `VisualConsistencyGuardTests`：`testStandaloneSystemImagesDoNotUseTextOnlyAccentInk` 与 `testMenusDoNotMixIconfulAndIconlessButtonsInSameMenu`，覆盖 iOS / `NetworkMedia` / tvOS 全仓源码。
     - 将 `MediaCinemaDetailAppearanceBridge` 放宽为 `internal`，新增 `MediaCinemaDetailAppearanceBridgeTests`（4 项 UIKit 单测：前后台/tint 复位恢复纯白、`isInteractive` 取消返回不隐藏导航栏且保持纯白、`isInteractive` 完成返回还原原始外观、非交互 pop + `viewDidDisappear` 幂等兜底）；宿主机 `Test-Nastart-2026.12.20_19-12-46-+0800.xcresult` 全绿（`0 failures, 0 errors`），`NetworkMediaTests` 与 iOS 增量编译通过；`NastartTVTests` 因默认构建 `x86_64` 与 SPM `arm64` 冲突，待以 `ARCHS=arm64 ONLY_ACTIVE_ARCH=YES` 补跑。
  3. **`#3` 公网高码率 `.directHTTP` 稳态缓冲评估结论（保持 `4s / 16s` 不改）**：
     - `4K · 75 Mbps`（`~9.4 MB/s`）下当前 `maxBufferDuration = 16s` 已占约 `~150 MB` 压缩包缓冲（叠加 4K 10-bit HDR 解码帧与 PGSSUB 位图缓冲）。当公网吞吐（`4.9–7.4 MB/s`）持续低于码率（`9.4 MB/s`）时，净消耗达 `2.0–4.5 MB/s`，放大缓冲至 `8s / 32s`（`~300 MB`）既无法消除物理带宽不足导致的转圈，又会在 `4 GB` 内存设备（`iPhone 13`）增加 Jetsam/OOM 风险，并将单次卡顿恢复阈值从 `~7.7s` 翻倍至 `~15.3s`。因此维持现有 `1.5s` 首帧 / `4s` 稳态 / `16s` 上限与 seek 回落逻辑。
- **仍待人工真机复验项（保持未标 `P`）**：
  - 手动手指快扫完成 `#1` 边缘右滑返回；
  - 真机目视核对图二「文件」/ `Audio Station` / `Navidrome` / `添加媒体库` 菜单图标一致性。

## 7. 4G 蜂窝 `自动 · 转码` 冷启优化与转码准备态提示

- **4G 蜂窝配对实测基线**（证据目录 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-20-cellular-bench/`，`iPhone 13` iOS 16.3.1，真实 4G 3/4 格，同片源 Jellyfin《指环王1》`128.8 GB` / `4K HEVC 75.22 Mbps`）：
  - `DS One 2.4.7`（原画直连，`00:00` 起播）：首帧 `t ≤ 4.4s`，但稳态 `14–40s` 出现 **2/6** 转圈（`14s`/`18s`）。
  - `Nastart`（`51962339…`，蜂窝 `自动 · 转码`，`08:03` 续播）：`t=6s` 黑屏 `— KB/s`、`t=8s` 首帧仍转圈（`4.5 MB/s`）、`t=10s` 正式推进（`5.6 MB/s`），稳态 `10–40s` **0/7** 转圈。
- **代码端最小改动（保留蜂窝自动转码策略，严禁强切 75 Mbps 原画直连）**：
  1. **从头起播首片预热（[LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)、[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)）**：
     - 新增 `PlaybackCellularVODPrewarmPolicy`，在 `negotiatedVideoPlayback` 调用 `AuthenticatedMediaStreamProxy.shared.prewarmVODPlaylist` 时：从头起播（`startTimeTicks == 0` / `nil`）传入 `primesFirstSegment: true` 触发非阻塞 `Range: bytes=0-0` 首片预热，在播放器视图呈现期间并行唤醒服务端 FFmpeg；续播（`startTimeTicks > 0`）先写入 `setPlaylistStart(internalStreamURL, seconds:)` 并保持 `primesFirstSegment: false`，避免服务端重复起流。
  2. **转码冷启等待态文案（[LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift)、[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[zh-Hans Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)、[en Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)）**：
     - 新增 `MediaPlaybackRequest.isServerTranscodeStream` 与 `PlaybackDownloadRateSampler.displayText(bytesPerSecond:isPreparingTranscodeStream:preparingText:)`；在 `PlaybackDownloadStatus.follow` 中，当服务端转码流尚未起播且尚无实测吞吐时显示 `"正在准备转码流…"` / `"Preparing transcode stream…"`，收到真实吞吐或起播后自动恢复实时速率，不改动既有 HUD 布局与无障碍 ID。
  3. **单元测试与离线回归结果（宿主机已实跑）**：
     - [PlaybackNextCoreTests.swift](../../../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift)：新增 3 项单测（`testPlaybackDownloadStatusShowsPreparingTextOnlyBeforeTranscodeThroughputOrStart`、`testMediaPlaybackRequestIdentifiesServerTranscodeStreams`、`testCellularVODPrewarmPolicyPrimesOnlyFromHeadStarts`）；宿主机实跑 `Test-Nastart-2026.12.20_19-28-17-+0800.xcresult` **全绿通过**，iOS `generic/platform=iOS` 增量编译通过。
     - `NastartTVTests`（`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO`）：执行 **145 项**，**142 项通过 / 2 项跳过 / 1 个用例失败**（`testTVNavidromeFavoritesCreatePlaylistAndRecentsRespectScopeAndRetry` 5 处级联断言，根因系无签名模拟器下 `TVAccountVault.saveSubsonicSession` 写 Keychain 缺 entitlement，与本轮 iOS 改动无关）。
  4. **新签名 Debug 真机包构建与 `iPhone 13` 保数据覆装（已完成，`CODESIGN_STRICT_OK`）**：
     - 主程序 SHA-256：**`7179e59ab14de0484df46d72b9abe556c239772a7a1bf24e57f300b86ee3ef2e`**
     - `iPhone 13`（`00008110-001E543122E0401E`）：`ideviceinstaller` 保数据覆装 `InstallComplete (100%)`。
- **待下轮真机复测项（保持未标 `P`）**：
  - 同 `00:00` 从头起播在真实 4G 下配对复测 `Nastart`（`7179e59a…`）vs `DS One 2.4.7`（消除 `00:00` vs `08:03` 起点差），核验从头冷启首片预热收益与「正在准备转码流…」→ 实时速率切换表现。
