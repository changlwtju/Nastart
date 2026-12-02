# Phase 1（V1）复验与 Phase 2 前序缺陷修复交接（2026-12-02）

- **交付方**：Gemini
- **日期**：2026-12-02
- **代码基准**：`main` 工作区新增 13 项代码/测试文件修改（基于 `6ea39ed`）
- **最终构建产物（本批唯一验收基线）**：
  - `Nastart.app`（Debug-iphoneos，单二进制 `ENABLE_DEBUG_DYLIB = NO`）：`/Users/lagransun/Library/Logs/Nastart-U0-20261202/DerivedData/Build/Products/Debug-iphoneos/Nastart.app`
    - 二进制 `Nastart` SHA-256：`e4ebda50da5575c2071c59a2025f72ae93a8a98d9324a5b0de23396c9674afc7`
  - `NastartTV.app`（Debug-appletvos）：`/Users/lagransun/Library/Logs/NastartTV-U0-20261202/DerivedData/Build/Products/Debug-appletvos/NastartTV.app`
    - 二进制 `NastartTV` SHA-256：`8a2d5c9fbba4437759c155160abcc6fabbe2e6c65c4589bd9fe4438be05dc574`
- **私有证据目录（仓库外）**：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/20261202-v1-final/{ipad,appletv,iphone13}/`

---

## 一、本批代码修复清单（13 处代码/测试文件改动）

| 归属编号 | 修改文件 | 修复内容 |
|---|---|---|
| `B-01` / `A-P1-08` | [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) | `AudioPlayerMoreMenu` 取消嵌套 `Menu { SleepTimerMenuItems }`，改为与倍速同级分组的 `Section(header: Text(sleepTimerHeaderTitle))` 以消除 iOS 16 点击子菜单无法展开问题；同时把 `audio.player.more_menu` 的 `.accessibilityLabel` 从误标的播放速度修正为 `"player.more_controls"`（中文「更多播放控制」）。 |
| `A-P0-02` | [NavidromeLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)、[TVNavidromeView.swift](../../../../tvos/NastartTV/Sources/TVNavidromeView.swift) | 为 iOS 与 tvOS 恢复队列卡片补充 `!snapshot.songs.isEmpty && snapshot.songs.indices.contains(snapshot.currentIndex)` 边界守卫，避免快照与索引错配越界崩溃。 |
| `A-P0-04`（AudioStation） | [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)、[AudioStationClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift)、[AudioStationClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/AudioStationClientTests.swift) | `AudioStationStore` 增加可复用 `cachedURLSession` 并在参数变化、`disconnect()` 与 `deinit` 时调用 `invalidateAndCancel()` / 清理复用；`AudioStationClient.signIn` 改走 `postFormJSONData`（`POST` + `application/x-www-form-urlencoded`，不再将明文密码拼接至 GET query），补充单测 `testSignInPostsCredentialsInFormBodyInsteadOfURLQuery`。 |
| `A-P0-04`（Jellyfin） | [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) | `JellyfinLibraryStore.signOut()` 登出时清理所有 `endpointCandidates`、`configuredPlaybackEndpoint` 与 `endpoint` 对应的 Keychain `fallbackEndpoints` 残留条目。 |
| `A-P1-01` / `A-P1-02`（`T07` 核心同步序与门控） | [NastartApp.swift](../../../../ios/Nastart/Nastart/App/NastartApp.swift)、[CloudSyncStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/CloudSyncStore.swift)、[NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift) | 启动、回前台与 `.CKAccountChanged` 统一先校验 `cloudSyncStore.isEnabled && entitlementStore.canUse(.iCloudSync)`；启动与回前台先执行 `cloudSyncStore.syncNow`，随后再跑 `runTaskAutoDetection` 与 `reconcileReminders`，避免新生成探测覆盖远端静音/状态；`CloudSyncStore` 将 `lastSuccessfulSyncAt = Date()` 移出单域同步，仅在 `failures.isEmpty` 全域成功后更新，并补充 `testPartialSyncFailureDoesNotAdvanceLastSuccessfulSyncAt`。 |
| `A-P1-06`（Emby） | [EmbyLibraryStore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryStore.swift) | 移除 `disconnect()` 的 `guard !isLoading` 死锁拦截，取消加载并立即清 Keychain 与本地会话后再尽力登出远端。 |
| `A-P1-09`（tvOS 队列结束） | [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift) | 补充 `.onChange(of: session.didFinishQueue)`，队列播完或清空时自动 `dismiss()` 退出播放器，避免死屏。 |
| `A-P3-01`（MediaServiceViews） | [MediaServiceViews.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaServiceViews.swift) | 修正指引文案硬编码 `"添加 Emby 连接"` 为动态 `"添加 \(product.title) 连接"`。 |

---

## 二、离线与模拟器测试结果（最终改码后重跑）

1. **`NetworkMediaTests`（macOS SwiftPM）**：`swift test --filter "AudioStationClientTests|EmbyClientTests"` → **11 项通过，0 失败**（`AudioStationClientTests` 4/4，`EmbyClientTests` 7/7）。
2. **`NastartTests`（`iPhone 17e` 模拟器 `AA9731E7-B98F-4721-914C-7BFD0337FD33`）**：**46 项通过，0 失败**（含 `CloudSyncStatusTests`、`CloudSyncRecordSplitTests`、`CloudSyncTaskTombstoneTests`、`CloudSyncTwoDeviceTests`、`AppearanceStoreInjectionTests`、`MiniPlayerTests` 13/13、`ServiceVisibilityIdentityTests` 2/2）。
3. **真机签名编译校验**：`Nastart.app`（`IOS_CODESIGN_OK`，`e4ebda50…`）与 `NastartTV.app`（`TV_CODESIGN_OK`，`8a2d5c9f…`）均零错误签出。

---

## 三、在家三台真机保留数据部署与实测结论

> 说明：`iPhone 18 Pro Max`（`00008160-001468D401A0000A`）随用户外出处于 `unavailable`，全程未触碰。

| 设备 | 型号 / 系统 / UDID | 安装包哈希 | 保留安装前 → 后 PID 与偏好核对 | 本批实测结果 |
|---|---|---|---|---|
| **iPad (A16)** | `iPad15,7` / `iPadOS 26.6` / `00008120-000865400C920032` | `e4ebda50…` | 终态 `7338` → 保留覆盖 → 无参正常拉起 PID `7340`；`com.changliwen.nastart.plist` `29` 键全等（`diff_keys=[]`），实屏截屏 `1640×2360` 正常。 | 前序包（`76d7dd9d`）已实证 `Audio Station → 大灌篮` 专辑播放、断点续播确认、双栏歌词舞台与 `MiniPlayerBar`；终包 `e4ebda50` 已覆装并正常启动。 |
| **Apple TV 4K** | `AppleTV14,1` / `tvOS 27.2` / `00008110-000235903E99801E` | `8a2d5c9f…` | 终态 `6415` → 保留覆盖 → 无参正常拉起 PID `6423`；`com.changliwen.nastart.tv.plist` `19` 键全等（`diff_keys=[]`），4K 实屏截屏 `3840×2160` 正常。 | 已将 `A-P0-02` 与 `A-P1-09` 修复覆装至电视并正常启动（`B-05` 遥控与多曲完播待实机进一步操作）。 |
| **iPhone 13** | `iPhone14,5` / `iOS 16.3.1` / `00008110-001E543122E0401E` | `e4ebda50…` | 终态 `30370` → 保留覆盖 → 无参正常拉起 PID `30383`；`com.changliwen.nastart.plist` `38` 键全等（`diff_keys=[]`），实屏截屏与 WDA 操作完成。 | **终包 `e4ebda50` WDA 实测通过**：进入 `存储与媒体 → Audio Station → 电影大灌篮原声（周杰伦）→ 播放全部` 起播《周大侠》FLAC，实测 `audio.player.more_menu` 的 accessibility `label == "更多播放控制"`（`A-P1-08` 标签闭环）；点击 `•••` 当场可见内联「睡眠定时」（`关闭`、`播完当前后停止`、`15 分钟`、`30 分钟`、`60 分钟`），点选「播完当前后停止」后顶栏出现「播完停止」状态胶囊（`B-01` 子菜单展开闭环；多曲队列完播自然阻断与 15/30/60 分钟真实到点暂停留待后续多曲测试），随后关闭定时、收起并停止播放器退回干净界面。 |

---

## 四、后续接续（未闭环余项）

- **Phase 1 余项**：`T06` 真机 `60` 秒通知冷热态跳转 / 日历周日列 / 同日延后明天同时间；`T04` Agent 6 位配对码重连实测；`iPhone 13` 15 分钟真实到点暂停及多曲下「播完当前后停止」自动停播验证；竖屏内联视频播放器顶部关闭/暂停真实手指热区；`P2 #7` 展开策略定夺与用户白天 UI 反馈吸收。
- **Phase 2 余项**：`T07` 补齐全部写路径 `scheduleSync` 与 `.unlimitedCards` / `.multipleDevices` / `.moreReminders` 门控；`T08`（WebDAV TLS 锚、Plex/Subsonic/TMDB、SFTP/SMB 越根）；`T09`/`T10`/`T11`/`T12`/`T13`/`T14` 剩余项。
