# 2026-12-02 播放器双击暂停/恢复与横滑快进退修正 + DS One「音视频相册」主界面对标

- **完成日期**：2026-12-02
- **真机包身份**：`Nastart.app/Nastart`（Debug，SHA-256 `07f075e08b785c00db235823efb5dc83f9892cfb8d335fba17a369bcb4046626`）

---

## 1. 视频播放手势交互修正

1. **双击屏幕改为「播放 / 暂停」**
   - 在 [VideoPlayerInteractionPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/VideoPlayerInteractionPolicy.swift) 新增 `VideoDoubleTapAction`（`.togglePlayPause` / `.seek(VideoDoubleTapZone)`）及 `VideoPlayerGesturePolicy.doubleTapAction(at:playerWidth:seekOnDoubleTap:)`，默认 `seekOnDoubleTap = false`（左/中/右全屏域双击均返回 `.togglePlayPause`），同时保留既有的分区快进退计算策略供可选扩展与回归覆盖。
   - 在 [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 更新 `SharedBuiltInPlayerView.handleDoubleTap` 与 `VideoGestureHUD.playbackState(isPlaying:)`：双击屏幕任意有效区域时切换 `session.togglePlayback()` 并居中显示半透明暂停/播放 HUD 反馈与轻触震动；横向滑动（`panMode == .seeking`）承担快进/快退职责，并将横滑提示胶囊升级为「方向图标 + 目标时间/总时长 + `(+/-XXs)` 差值读数」。
2. **回归单测**
   - [MiniPlayerTests.swift](../../../../ios/Nastart/NastartTests/MiniPlayerTests.swift) `VideoPlayerGestureAndPictureTests` 补充左/中/右三域默认返回 `.togglePlayPause`、越界 `nil` 与显式 `.seek` 回退分支断言。
   - `iPhone 17e`（`iOS 27.0` 模拟器，`-skip-testing:NastartTests/PlaybackNextCoreTests`）：**366 项中 365 通过 / 1 既有跳过 / 0 失败**。

---

## 2. DS One「视频 / 音频 / 相册」主界面深度对标补充

- 在 [DS One 全量拆解与对标方案](../../../research/DSONE-FULL-UI-UX-TEARDOWN-2026-12.md) 第 3 章增补「视频 / 音频 / 相册」三大核心主界面逐帧对标：
  - **视频主界面**：零噪声顶栏三胶囊 + 8 页剧照艺术字轮播 + 剧照主色渐变延续 + 底部 3 格库容统计磁贴 + 海报墙 4 筛选胶囊（同时指明需规避 DS One 浮动顶栏滚后与状态栏撞车缺陷）。
  - **音频主界面**：推荐专辑对称缩放主视觉轮播 + 4 格统计磁贴（歌曲/歌手/专辑/歌单）+ 我的歌单/专辑封面货架 + `PopupBarView` 迷你条（对照 Nastart 建议将转码/直通配置收敛入右上菜单，提升首屏音乐杂志感）。
  - **相册主界面**：个人/共享空间切换 + 4 格拼图分类（最近添加/人物/位置/标签）+ 4 列高密度时间轴网格（视频含时长角标）+ 底部悬浮 `天 / 月 / 年 / 文件夹` 分段器（对照 Nastart 目前通过 [DevicesView](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift#L722) 纯列表浏览文件的体验差距，规划 P2「网格相册视图」演进）。

---

## 3. 全端 iOS / iPadOS 真机保数据更新核验

| 设备 (`UDID` / 通道) | 偏好前后核对 | 域名保留 / 启动状态 |
| :--- | :--- | :--- |
| `常立文的iPad` (`00008120-000865400C920032`, devicectl) | `PRE_KEYS: 29 -> POST_KEYS: 29` (`diff_keys: []`) | `REMEMBERED_HOST_PRESERVED: True`，已拉起 PID `7763` |
| `iPhone 18 Pro Max` (`00008160-001468D401A0000A`, devicectl) | `PRE_KEYS: 39 -> POST_KEYS: 39` (`diff_keys: []`) | `REMEMBERED_HOST_PRESERVED: True`，已拉起 PID `50397` |
| `iPhone 13` (`00008110-001E543122E0401E`, USB `ios-deploy` / HouseArrest) | `PRE_KEYS: 38 -> POST_KEYS: 38` (`diff_keys: []`) | `REMEMBERED_HOST_PRESERVED: True`，`--justlaunch` 拉起成功 |
