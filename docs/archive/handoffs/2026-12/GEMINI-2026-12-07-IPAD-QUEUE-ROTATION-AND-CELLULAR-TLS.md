# 2026-12-07 iPad 队列双向旋转保持、「更多 → 音频输出」首屏可达与蜂窝切网证书阻断回归

> 基于 `MUSE-2026-12-07-IPAD-AIRPLAY-AND-CELLULAR-DEVICE-RECEIPT.md` 真机回执在 `/Users/lagransun/workspace/Nastart` 完整工作树接续修补；保留第 3 批全曲库切换及此前全部未提交改动，未改动用户端点、凭据、NAS 文件、真实歌单或证书校验策略，未自动部署真机。

---

## 1. 根因定位与代码改动

1. **iPad 队列旋转消失（横屏开队列 → 竖屏 sheet → 旋回横屏侧栏消失且按钮取消选中）**
   - 根因：[AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) 紧凑态队列 `.sheet(isPresented:)` 的 `Binding` `set` 闭包按值捕获了竖屏渲染时的局部布尔值 `let wide`（`false`）。当 iPad 由竖屏旋回横屏（`wide` 变为 `true`）、SwiftUI 因 `get` 变为 `false` 关闭紧凑 sheet 并回写 `set(false)` 时，旧闭包内的 `if !wide` 仍以竖屏快照 `false` 成立，误把共享 `queuePresentation?.wrappedValue` 清为 `false`。
   - 改动：
     - 新增引用协调器 `AudioPlayerLayoutCoordinator`（`@StateObject private var layoutCoordinator`），每次 `GeometryReader` 布局前同步更新 `layoutCoordinator.isWide = wide`。
     - 紧凑队列 `.sheet(isPresented:)` 改为读取实时 `layoutCoordinator.isWide`：仅当 `!layoutCoordinator.isWide` 时将关闭事件回写至共享 `queuePresentation`，布局切换至横屏分栏期间不再误清状态。
     - 为紧凑 sheet 内的 `NowPlayingListView` 显式传入 `close: { queuePresentation?.wrappedValue = false }`，保持用户点击关闭或下滑收起可真实清除队列选中状态。

2. **「更多 → 音频输出 → 系统输出列表」中等高度弹层可达性**
   - 根因：真机回执显示在 iPad `.medium` 高度 `AudioPlayerOptionsPanel` 中，「音频输出」行位于 `Section 2` 的 `±15 秒` 下方而未被首屏发现或点击到达，且 `showsOutput` 内的 `PlaybackAirPlayRouteButton` 未将 `audio.player.airplay`  Identifiers 透传至内部 `UIButton`。
   - 改动：[AudioPlayerView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift) 将 `音频输出` 行上移至该分组首位（位于 `±15 秒` 上方，`accessibilityIdentifier("audio.player.more.output")`），确保在 `.medium` 中等高度弹层无需深滚即可直接可见与点击，并为弹出输出面板中的 `PlaybackAirPlayRouteButton` 传入 `accessibilityID: "audio.player.airplay"`。

3. **蜂窝选路三态脱敏日志区分与证书失败严格阻断**
   - 针对真机回执指出 iPhone 13 本次 Wi-Fi 目录与 4G 起播恰好使用同一已保存公网端点（未触发私网→公网换地址分支），在 [AudioTrackMetadata.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioTrackMetadata.swift) 与 [AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift) 完成以下强化：
     - `AudioStationEndpointResolver.evaluate` 显式区分 `status = kept`（`already-external` / `local-wifi-kept`）、`status = reselected`（`cellular-external-fallback` / `external-session-fallback`）与 `status = failed`（`no-external-endpoint-on-cellular` / `no-candidate`）。
     - `AudioStationStore.refreshEndpointIfNeeded` 与 `verifyUsingNAS` 在不同源重选发起时先失效旧 `URLSession` 并清空旧私网 `session`，避免重选失败后退回不可达局域网会话；分别记录脱敏 `route-kept`（未重选）、`route-reselection`（已重选）与 `route-reselection-failed`（含无可用公网端点及 `tls-...` 证书拒绝），始终保留用户原端点且不放宽证书校验。

---

## 2. 隔离测试与验证（均在最后一次代码改动后执行）

| 检查项 | 环境 / 目标 | 结果与实测明细 |
| :--- | :--- | :--- |
| `swift test --package-path ios/Nastart/Packages/NetworkMedia` | macOS SwiftPM | **450 项执行（6 既有跳过，0 失败）** |
| iPad 音频 UI 回归 (`OfflineMediaUITests`) | Simulator `3488A178-6D7D-41ED-9A65-04D473854CE0` (iOS 27.0) | **3/3 通过（0 失败）**：`testAudioNowPlayingKeepsControlsAndQueuePosition` 新增验证**暂停态**与**播放中**双向队列旋转（`.landscapeLeft/.landscapeRight → .portrait → .landscapeLeft/.landscapeRight` 队列侧栏与选中态及曲目时间保留）、竖屏 `audio.player.queue.close` 主动关闭彻底清除队列、「更多 → 音频输出 → 系统输出列表」首屏可达、歌词双向旋转保留、横竖屏快捷 AirPlay 与底部主控位置不偏移；`testAudioMainStageQuickControlsAndFavoriteAction` 与 `testAudioNowPlayingOutputUsesLocalizedLabels` 通过 |
| iPhone 13 单元测试 (`NastartTests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` (iOS 26.5) | **75/75 通过（0 失败）**：`AudioLyricsTests` **44/44**（含 `testPrivateSessionOnCellularRebuildsSessionAndDistinguishesRouteOutcomes` 覆盖「旧私网会话 → 蜂窝 → 保存的公网地址」及未重选/已重选/失败日志与无公网阻断；`testCellularRouteReselectionStrictlyBlocksUntrustedHTTPSCertificate` 验证未受信任 HTTPS 证书 `-1202` 严格阻断会话且不放宽校验）、`MediaPlaybackQueueTests` **20/20**、`TaskNotificationTests` **11/11** |
| iPhone 13 音频 UI 回归 (`OfflineMediaUITests`) | Simulator `FB419079-E9C7-40A0-97D9-7F884CED5777` | 定向 **3/3 通过（0 失败）** |
| `Nastart` Generic iOS Release 编译 | `generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |
| `NastartTV` Generic tvOS Release 编译 | `generic/platform=tvOS`, `CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED（exit 0）** |

---

## 3. 待 Muse 后续真机验收（未实测项不标通过）

- **iPad（iPadOS 26.6）**：使用最新工作树重签保数据安装后，分别在**播放中**与**暂停态**验收「横屏开队列 → 转竖屏保持 sheet → 不关闭旋回横屏保持侧栏与选中态 + 曲目进度保留」、主动关闭队列、以及横屏「更多 → 音频输出 → 系统输出列表」中等高度直达与弹出（快捷 AirPlay 保留此前已通过状态并继续复核）。
- **iPhone 13（iOS 16.3.1）**：若以真机验证 Wi-Fi 局域网与 4G 公网域名换址分支（先在 Wi-Fi 以局域网会话打开再切 4G），核对 `route-reselection` / `routePrivate=no` / 严格证书阻断；此前实测 4G 走公网端点 `206` 与解码 `320,000 bps` MP3 均非扬声器实际出声证据。
- **既有待验项**：iPhone 18（iOS 27.0）、Navidrome 服务端喜欢/歌单边界、长无损音轨、冷门格式（`APE`/`WMA`/`DSF`/`DTS`/非 faststart `M4A`）真声、Apple TV（待 4016 恢复）。
