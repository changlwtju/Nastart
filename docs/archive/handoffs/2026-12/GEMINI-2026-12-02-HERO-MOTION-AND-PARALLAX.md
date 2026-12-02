# 2026-12-02 详情页 Hero 电影级动态海报重构与滑动流畅度修复

- **完成日期**：2026-12-02
- **真机包身份**：
  - `Nastart.app/Nastart`（Debug，SHA-256 `652f8019d6a5b34ac7ec2fb5f047bbe3751160bb349e1cf0ea5ab53848c1b53c`，构建时间 `2026-12-02 22:46:36 +0800`）
  - `NastartTV.app/NastartTV`（Debug，SHA-256 `7d29bf5f134ad40263875a7dd73f5123e4b9714c9acdd29b84c667669d403c15`，构建时间 `2026-12-02 22:47:31 +0800`）

---

## 1. 根因定位与重构方案

针对实机反馈的 3 项体验问题完成逐点拆解与全面重构：

1. **修复「仅播放退出后才触发动态、刚进详情页静态不动」**：
   - 原 `MediaMotionBackdrop.onAppear` 在 `NavigationStack` push 转场事务内同步翻转 `@State drifting`，导致 `.repeatForever` 动画被系统转场事务吞掉或错过首帧布局稳定时机；直到从全屏播放器退出、视图重新求值才被触发。
   - 已改为 `.task(id: motionEnabled)` 中重置 `drifting = false` 并让出 `60ms` 等待 push 转场稳定后，显式通过 `withAnimation(.easeInOut(duration: subtle ? 13 : 14).repeatForever(autoreverses: true)) { drifting = true }` 启动纯 GPU 仿射缓动镜头推拉（`1.04 -> 1.15`，`±18pt X / ±9pt Y`，`subtle` 档 `1.02 -> 1.08`、`±10pt X / ±5pt Y`），进入详情页即刻平滑生效。
2. **清除廉价光影条与左下角小海报晃动，接入 Infuse / Apple TV+ 级视差缩放**：
   - 移除 `MediaMotionBackdrop` 中 3 层 `.blendMode(.plusLighter)` 倾斜扫光渐变，以及 `MediaDetailHero` 前景小海报的 `posterFloat` / `posterParallaxOffset` 垂直上下浮动，让海报卡 100% 稳固锁定。
   - 在 [MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift) 新增共享 `MediaDetailScrollSpace`、`mediaDetailScrollParallaxEnabled` 环境键及 `View.mediaDetailScrollContainer()`（仅 iOS/iPadOS），为 [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)（`JellyfinMediaDetailView` / `JellyfinSeriesView` / `JellyfinAlbumDetailView`）、[EmbyLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)、[PlexLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/PlexLibraryView.swift) 与 [LibraryPosterWall.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift) 统一启用 **下拉弹性扩展缩放（顶部无白边无缝贴合延伸 + 最高 `1.24x` 缩放）与上滑 `0.35x` 景深视差**。
   - 缩短 `LiveTrailerController` 启播防抖至 `300ms`；将 iOS [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 多剧照轮播切换间隔由 `8s` 收紧至 `4.5s`（`1.4s` 淡入融合），tvOS [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) `TVBackdrop` 由 `10s` 收紧至 `5s`。
3. **消除详情页上下滑动卡顿**：
   - 彻底移除前述 3 层全屏 `.plusLighter` 实时混合叠加，同时移除 [EmbyLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)、[TVEmbyView.swift](../../../../tvos/NastartTV/Sources/TVEmbyView.swift) 内动画层 `.blur(radius: 14)` 与 [LibraryPosterWall.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift) `#if os(tvOS)` `.blur(radius: 8)` 离屏模糊渲染通道，动效仅由单层硬件 `scaleEffect` + `offset` 驱动。

---

## 2. 离线与模拟器测试结果

- **`NetworkMedia` SwiftPM**（`swift test --package-path ios/Nastart/Packages/NetworkMedia --skip HTTP --skip TransportIntegration`，跳过需本机子进程拉起测试 HTTP 服务在代理/沙盒环境阻塞的用例）：**370 项执行 / 6 项既有 SMB/fixture 跳过 / 0 失败**。
- **`iPhone 17e` iOS 27.0 模拟器 `NastartTests`**（`-skip-testing:NastartTests/PlaybackNextCoreTests`）：**366 项执行 / 1 项既有跳过 / 0 失败**（`** TEST SUCCEEDED **`）。
- **`Apple TV 4K (3rd gen)` tvOS 27.2 临时模拟器**：`NastartTVTests` **84/84 通过** + `NastartTVUITests` 4 项离线焦点/Hero/任务回归（`testOfflineHeroActionsRecoverWhenRetryAndOverviewDisappear`、`testOrderedDetailFocusRoundTrip`、`testCastEdgesMoveUpToHeroAndDownToRelatedShelf`、`testOfflineTasksFocusSwitchingAndHeaderButtons`）**4/4 通过 / 0 失败**（`** TEST SUCCEEDED **`）。

---

## 3. 全四台真机保数据更新核验

| 设备 (`UDID` / 通道) | 偏好前后核对 | 域名保留 / 启动状态 |
| :--- | :--- | :--- |
| `常立文的iPad` (`00008120-000865400C920032`, `devicectl`) | `PRE_KEYS: 29 -> POST_KEYS: 29` (`diff_keys: []`) | `REMEMBERED_HOST_PRESERVED: True`，已拉起运行 |
| `iPhone 18 Pro Max` (`00008160-001468D401A0000A`, `devicectl`) | `PRE_KEYS: 39 -> POST_KEYS: 39` (`diff_keys: []`) | `REMEMBERED_HOST_PRESERVED: True`，已拉起运行 |
| `iPhone 13` (`00008110-001E543122E0401E`, USB `ios-deploy` / `pymobiledevice3`) | `PRE_KEYS: 38 -> POST_KEYS: 38` (`diff_keys: []`) | `REMEMBERED_HOST_PRESERVED: True`，已拉起 `PID 31294` |
| `Appletv` (`00008110-000235903E99801E`, `devicectl`) | `PRE_KEYS: 20 -> POST_KEYS: 20` (`diff_keys: []`) | 签名与嵌入库校验通过，已拉起运行 |
