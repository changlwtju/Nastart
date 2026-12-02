# Gemini Phase 2 Wave 3A 交接记录（T12 / A-P1-09：Apple TV tvOS 播放对齐与 Plus 主题门禁）

- **完成时间**: 2026-12-02 14:02 CST
- **任务来源**: [全盘优化工作总计划](../../../project/MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md) 第 2 阶段 Wave 3A（`T12` / `A-P1-09`）及 [全量审计遗留清单](../../../project/GLOBAL-AUDIT-AND-OPEN-ITEMS-CHECKLIST-2026-12-01.md)

## 本批改动清单（8 个文件）

1. **音频元数据 / 歌词 / 封面自签名 HTTPS TLS 锚定与 TOFU 校验**：
   - [TVDSMClient.swift](../../../../tvos/NastartTV/Sources/TVDSMClient.swift)：暴露 `TVDSMTransport.session` 为 `sharedTransportSession`。
   - [TVAudioPlayerView.swift](../../../../tvos/NastartTV/Sources/TVAudioPlayerView.swift)：新增 `TVAudioMetadataTrustDelegate` 与 `metadataTransportSession(for:)`，为音频条目/封面/LRC 主机复用 `NetworkMediaTLSAnchorRegistry`、`SecTrustEvaluateWithError` 与会话内叶证书 SHA-256 TOFU 校验，解决自签名环境下 `resolveMetadataAndLyrics(for:)` 失败问题。
2. **Plex 停止上报、音轨/字幕偏好恢复与多引擎能力描述**：
   - [TVUnifiedPlayback.swift](../../../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift)：
     - 修正 `.plex` 状态上报中 `"stopped"` / `"Playing/Stopped"` 落入 `.stopped`（原漏写导致误报 `.paused`），补全 `.plex` `buildResource` / `load` 的 `savedAudioTrackID`、`savedSubtitleTrackID`、`savedSubtitlesDisabled` 与 `PlexResumePosition.seconds(for:localPosition:localUpdatedAt:)` 断点。
     - 提取 `TVPlaybackSourceAdapter.embyResumeKey(session:itemID:)`。
     - 为 `TVUnifiedPlaybackControls` 增加 `supportsSubtitlePreferences` / `supportsHDRPreferences`（`engine == .ksPlayer` 时为真），并将已保存音轨与字幕偏好透传给 `TVPlayerControlsModel`（非 KS 路线）。
   - [TVPlaybackSession.swift](../../../../tvos/NastartTV/Sources/TVPlaybackSession.swift)：`TVPlayerControlsModel` 新增 `preferredAudioTrackID`、`preferredSubtitleTrackID`、`preferredSubtitlesDisabled`，并在 `AVPlayerItem` 就绪且无 `sourceRoute` 时按 `AVMediaSelectionGroup` 恢复 `.audible` / `.legible` 选项。
3. **Emby 详情页断点同步与播放器能力面板收敛**：
   - [TVEmbyView.swift](../../../../tvos/NastartTV/Sources/TVEmbyView.swift)：新增 `TVEmbyStore.resumeEntry(for:) -> LocalPlaybackResumeStore.Entry?`，并在 `TVEmbyDetailView` 中订阅 `LocalPlaybackResumeStore.shared` 与使用 `EmbyResumePosition.ticks(for:item:localPosition:localUpdatedAt:)` 判定 `hasResume`。
   - [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)：`TVPlaybackControlling` 增加 `supportsSubtitlePreferences` 与 `supportsHDRPreferences` 默认属性（默认 `false`），按能力与实际字幕轨隐藏不支持的 HDR 徽标、HDR 面板及字幕样式/同步区块。
4. **tvOS Plus 会员主题门禁收口与单元测试**：
   - [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) 与 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)：新增 `TVPlusEntitlement`（`isActive` / `effectiveTheme`），在 `TVInformationLayout`、`TVCapsuleButtonStyle`、`TVTileStyle`、`TVPageBackground`、`TVCardSurface`、`TVInformationCard` 强制未开通 Plus 时回退 `"cleanGrid"`；`TVAppearanceSettings` 增加 Plus 锁标、提示与自动回落；`TVPlusView` 关闭 `debugPlusOverride` 时同步重置主题为 `"cleanGrid"`。
   - [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift)：新增 `testTVPlusEntitlementEffectiveThemeGatingAndControlCapabilities` 验证门禁逻辑、控制器能力矩阵与 `embyResumeKey`。

## 自动化测试与构建签名证据

- **tvOS 模拟器单测**：创建临时 `tvOS 27.2` 模拟器（`Apple-TV-4K-3rd-generation-4K`）执行 `xcodebuild test -project tvos/NastartTV/NastartTV.xcodeproj -scheme NastartTV ... ONLY_ACTIVE_ARCH=YES ARCHS=arm64 -only-testing:NastartTVTests`，**83/83 全部通过（0 failures）**，临时模拟器退出自动销毁（`NO_TEMP_SIM`）。
- **Apple TV 真机签名构建**：`xcodebuild build ... -configuration Debug -destination "generic/platform=tvOS"` 编译通过，`codesign --verify --deep --strict` 返回 `TV_CODESIGN_OK`。
  - `NastartTV.app/NastartTV` SHA-256：`71cf42a0ed84f6c354d300a929b0e7dafe7c9b32edbd7df13a756f843aa82494`（构建时间 `2026-12-02 14:01:31`）。

## Apple TV 4K 真机保留数据覆装与截图核验

- **目标设备**：`Appletv`（`AppleTV14,1` · `tvOS 27.2` · UDID `00008110-000235903E99801E`，`available (paired)`）。
- **包一致性与偏好核验**：停掉旧进程 PID `6461` 后保留数据覆装 `com.changliwen.nastart.tv`（`0.1.0 (1)`）；对比 `/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/20261202-w3a/appletv/` 下的 `pre-prefs.plist` 与 `post-prefs.plist`，`PRE_KEYS: 19`、`POST_KEYS: 19`、`diff_keys: []`。
- **启动截屏核验**：覆装后冷启动 PID `6548`，`xcrun devicectl device capture screenshot` 截取 `3840x2160` 画面 `post-install-launch.png` 并核验可见 `Synology DSM`（`DS918+ · DSM 7.4.1-90080 Update 1` 在线、CPU `12%` / 内存 `20%` / 硬盘 `5%`、Docker `10 / 18 项显示`、`cleanGrid` 主题）。
- **未动设备**：`iPad A16` / `iPhone 13` 保持 Wave 2B 签名包（`00b44ffe…`）；`iPhone 18 Pro Max`（`unavailable`）未动。

## 后续工作

- 进入 **Wave 3B**：`T13`（UI 细节微调与跨端视觉收口）与 `T14`（剩余多语言本地化与代码清理）。
