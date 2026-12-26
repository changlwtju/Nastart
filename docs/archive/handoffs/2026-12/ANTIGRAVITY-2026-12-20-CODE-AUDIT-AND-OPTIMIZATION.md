# 全仓静态审计优化与 iPad / Apple TV 真机验证

2026-12-20（避开 ChatGPT/dot 占用中的 `iPhone 13`，`iPhone 18 Pro Max` 离线）。

## 审计范围

扫描 `ios/Nastart/Nastart`、`tvos/NastartTV/Sources`、`ios/Nastart/Packages/NetworkMedia/Sources` 共 **196 份 Swift / 151,458 行**，覆盖：`TODO/FIXME/fatalError/preconditionFailure`、`try!/as!/DateFormatter/ISO8601DateFormatter` 分配热点、空 `catch` 块、`zh-Hans`/`en` 本地化词条一致性及编译器 Swift 6 告警。

## 已落地优化

1. **LRC 歌词正则缓存** — [AudioLyrics.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioLyrics.swift)
   - 将 `lrcTimestampPattern`、`lrcOffsetPattern`、`lrcTagPattern` 提为 `private static let`，消除每次 `parseLRC(_:)` 调用时重复编译 3 个 `NSRegularExpression`。
2. **数据导出 ISO8601 格式化器缓存** — [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift)
   - 新增带 `NSLock` 保护的 `exportISOFormatter`，消除导出时每条任务最多 4 次的 `ISO8601DateFormatter()` 重复分配。
3. **照片时间轴零 `DateFormatter` 分组格式化** — [PhotoAlbumModels.swift](../../../../ios/Nastart/Nastart/Features/Photos/PhotoAlbumModels.swift)
   - 用 `Calendar.dateComponents([.year, .month, .day], from:)` 直接拼装 `day`/`month`/`year` 的 `sectionKey` 与标题，移除每次分组无条件创建的 4 个 `DateFormatter`（线程安全、零分配、输出一致）。
4. **本地化词条补齐** — [Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)
   - 补齐 `en.lproj` 已有而 `zh-Hans.lproj` 缺失的 `"相册" = "相册";`。校验结果：`zh=2090 / en=2090 / missing_in_en=0 / missing_in_zh=0`。
5. **tvOS 编译器 / Swift 6 告警清理** — [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)
   - `nonisolated static let suiteName`（修复 `deinit` 隔离告警）。
   - `nativeDestination:` 显式参数标签（消除弃用的尾随闭包回溯匹配）。
   - `return self.networkServicesContext`（消除 getter 自引用告警）。

## 测试验证

- **iOS 模拟器（`F5062185…`）**：
  - `AudioLyricsTests` + `AudioPlaylistRecentsCarPlayTests` + `NonPlaybackPolicyTests` + `PhotoAlbumTests`（`CODE_SIGNING_ALLOWED=NO`）：**286 通过 / 1 既有跳过 / 2 失败**（2 项失败为依赖 Keychain 权限的证书 Pin 测试）。
  - 保留默认模拟器签名复跑上述 2 项证书 Pin 测试：**2/2 通过**（合计 **288 有效通过 / 1 既有跳过 / 0 失败**）。
- **Apple TV 模拟器（`03648080…`，`arm64`）**：
  - 全量 `NastartTVTests`：**145/145 通过 / 0 失败 / 0 跳过**（`TVNASViews.swift` 三处告警已清零）。
- **文档校验**：`python3 scripts/check_documentation.py`（0 缺失）。

## 真机签装与验证（保数据、无参数启动）

| 设备 | 构建 SHA-256 | 安装回执 | 进程与偏好验证 |
| --- | --- | --- | --- |
| **iPad (A16)**（`00008120-000865400C920032` / iPadOS 27.2.1，USB） | `a6f7aac7042cec85a226c0446ac4b7fd337d51abfe606c505f6de3599cf634ff` | `seq: 2096`，`…/3ABB853E-C180-4199-B34F-F6C82879F153/Nastart.app/` | PID **`8571`**，**`41 -> 41` 键，`changed keys: []`** |
| **Apple TV 4K**（`00008110-000235903E99801E` / tvOS 27.2，Wi‑Fi） | `58f6950bc88fd377ab860df377546aec51d056f94fc6044450cd711686a1bc86` | `seq: 3048`，`…/49013BD5-D217-4ED0-8FB7-F85185750CE3/NastartTV.app/` | PID **`3551`**，**`22 -> 22` 键，`changed keys: []`，`byte_equal: True`** |
| **iPhone 13**（`00008110-001E543122E0401E`） | 未覆装 | — | 避让 ChatGPT/dot 活跃调试会话 |
| **iPhone 18 Pro Max**（`00008160-001468D401A0000A`） | 未覆装 | — | 当前离线 |

## 第二批代码优化（Swift 6 隔离清零、格式化器缓存与写缓存可观测，2026-12-20 13:22–13:26）

1. [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)：`OfflineRootStoresHost.suiteName` 改为 `nonisolated static let`，清零 `deinit` Swift 6 隔离告警。
2. [PhotoAlbumStore.swift](../../../../ios/Nastart/Nastart/Features/Photos/PhotoAlbumStore.swift)：`syncIndexWithCloud(cloudSyncStore:)` 默认参数改为 `nil` 并在方法内解析 `.shared`，清零默认参数主线程隔离告警。
3. [PhotoSourceAdapter.swift](../../../../ios/Nastart/Nastart/Features/Photos/PhotoSourceAdapter.swift)：以 `NSLock` 缓存 `rfc1123` 与 `ISO8601DateFormatter`。
4. [PhotoVisionIndexer.swift](../../../../ios/Nastart/Nastart/Features/Photos/PhotoVisionIndexer.swift)：以 `NSLock` 缓存 EXIF `DateFormatter`。
5. [TasksView.swift](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)：为 `formattedReminderTimestamp` 增加按 `locale|timeZone|hasNonZeroSeconds` 分键的有界缓存（上限 16，`NSLock` 保护）。
6. [LocalArtworkCache.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LocalArtworkCache.swift)：将写缓存失败空 `catch { }` 改为 `trace(identity, role, "cacheWrite", LocalArtworkTrace.outcome(error))`（保留不阻塞展示的兜底语义，补齐磁盘/权限失败可观测性）。
7. [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)：`sleepTimer` 默认参数改为 `nil` 并在构造器内解析 `.shared`，清零 tvOS Swift 6 默认参数隔离告警。

### 本批测试验证

- `NetworkMedia` `LocalArtworkCacheTests`：**5/5 通过 / 0 失败**。
- **iOS 模拟器（`F5062185…`）** `PhotoAlbumTests` + `TaskNotificationTests` + `NonPlaybackPolicyTests`：**235 通过 / 1 既有跳过 / 0 失败**。
- **Apple TV 模拟器（`03648080…`，`arm64`）** 全量 `NastartTVTests`：**145/145 通过 / 0 失败 / 0 跳过**（`TVAudioPlayerView.swift:967` 告警清零）。
- **未重装真机**：本批未触发重签覆盖，**iPad (A16)** 保持上一批 `a6f7aac7…`，**Apple TV 4K** 保持 `58f6950b…`，**iPhone 13** 避让中，**iPhone 18** 离线。

## 第三批：尾部告警清零与双端真机同步更新（2026-12-20 13:28–13:30）

- [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)：`self.networkServicesContext`（消除 getter 自引用告警）。
- [AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)：`MainActor.run { [weak self] in ... }`（消除并发闭包捕获告警）。
- 增量重签与保数据更新：
  - **iPad (A16)**（`00008120-000865400C920032`）：严格验签 `399367c3a9d19b2e6352ab16b0f9d22a74d64e843eb2bb7a9919b2c171352b90`（`seq: 2104`，路径 `…/60835675-298C-4CCB-B2F5-19C469976765/Nastart.app/`），无参数正常启动 PID **`8578`**；`41 -> 41` 键，仅运行时键 `diagnostics.entries.v1` / `playback.localResume.v1` 变化，所有非运行时键保持。增量编译 0 告警。
  - **Apple TV 4K**（`00008110-000235903E99801E`）：严格验签 `1438f69e80ace4c0784bdcfb546ead7d02ab693241680da5ff537ac7f70bf8b5`（`seq: 3056`，路径 `…/3CE9974C-5352-4BA6-8B9D-7650A1F8B9D2/NastartTV.app/`），无参数正常启动 PID **`3556`**；**`22 -> 22` 键，`changed keys: []`，`byte_equal: True`**。
  - **iPhone 13**：仍运行 `com.changliwen.nastart`（PID `60286`），继续避让 ChatGPT/dot。
  - **iPhone 18 Pro Max**：仍离线。

## 审计留存观察（未强改，避开活跃调试或需独立设计）

- **iOS / tvOS 既有 Swift 6 告警**（不影响当前编译，建议后续统一迁移 Swift 6 时处理）：`PhotoAlbumStore.swift:1012`（`.shared` 默认参数隔离）、`AppTheme.swift:3797`（`OfflineRootStoresHost.suiteName`）、`AudioPlayerView.swift:1741`、`TVAudioPlayerView.swift:967`（`PlaybackSleepTimer.shared` 默认参数隔离）。
- **死分支提示**：`DevicesView.swift:6815`（`Release` 下 `debugThrottleActive` 为常量 `false`），避开活跃视频调试未改动。
- **静默写缓存 `catch { }`**：`TMDBMetadata.swift:418`、`LocalArtworkCache.swift:166`（设计上允许写盘失败不阻塞显示，后续可按需补节流告警）。
