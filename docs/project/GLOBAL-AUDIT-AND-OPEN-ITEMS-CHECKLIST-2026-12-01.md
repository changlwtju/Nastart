# Nastart 全量未完成项与全局问题核查总表

- **生成日期**：2026-12-01
- **适用范围**：`ios/Nastart`（iPhone / iPad）、`tvos/NastartTV`（Apple TV）、`Packages/NetworkMedia`、`agent/` 与发版流水线
- **文档用途**：汇总当前 **既定未验收/未完成 backlog** 与 **本次只读全局代码审查新发现问题**，供 **Codex**（代码侧复查与补充遗漏）和 **Muse**（真机侧逐页面走查与体验补充）交叉核验定案。**定案确认范围后再分批排期修改，不在本阶段直接改业务代码。**
- **合规基线**：本次审查确认 WebDAV / SMB / DSM / Emby / Plex / Jellyfin / Navidrome / Audio Station 均严格遵守 NAS 只读访问原则，未见修改、移动、删除或写回源目录操作。

---

## 一、既有路线未完成项与近期真机待验收项（Existing Backlog）

> 来源：[大目标总纲](BIG-TARGETS-ROADMAP.md)、[CURRENT-PLAYBACK-HANDOFF.md](../handoffs/CURRENT-PLAYBACK-HANDOFF.md)、[PROGRESS.md](../../PROGRESS.md)、[Plus 与发布拆分](PLUS-RELEASE-BREAKDOWN.md)、[播放器基础拆分](PLAYER-BASICS-BREAKDOWN.md)、[其他媒体服务拆分](OTHER-MEDIA-BREAKDOWN.md)

- [ ] **B-01｜S1 音频「睡眠定时」子菜单真机确认**
  - **现状**：iPhone 13 的历史 WDA 窗口无法在未展开前定位嵌套菜单项。待 Muse 核新包和实际界面后用手指确认「睡眠定时」能否展开，以及「播完当前后停止」是否阻止推进下一曲。若手动无法展开，归 T11 修正。
- [ ] **B-02｜字幕调优（PX-08 / PX-09 / PX-10）完整覆盖验收**
  - **现状**：iPhone 13 包 `335e34cc` 已过 PGS 缩放与横屏位置。Muse 用 `0761620a` 验过双页签、延时读数、复位和切轨／重进／跨片独立保存。实际提前／延后仍待同句录屏量化，并补 seek 后时序、SRT／ASS、竖屏、PiP 和其余设备。 [Muse 验收](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-B02-B03-IPHONE13-ACCEPTANCE.md)
- [ ] **B-03｜F1 新建提醒日历自动收起与系统通知送达**
  - **现状**：iPhone 13 包 `0761620a` 已验日历选日收起、提前 0 天保存及 60 秒提醒窗口／待处理流转。60 秒横幅和冷热态点击仍待取证。15 秒 Debug 横幅实弹，点击进入提醒详情，提示文案归 T06／T14。 [Muse 验收](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-B02-B03-IPHONE13-ACCEPTANCE.md)
- [ ] **B-04｜第 4 / 5 号大目标真实服务端实机联调**
  - **现状**：Emby（iOS/tvOS）、Navidrome/Subsonic、Audio Station、Plex、SFTP 及 FTP/FTPS 已完成源码集成与装机，尚缺真实服务端（含隔离 Emby/Plex/Navidrome/SFTP/FTPS 环境）的真机完整播放、队列调序、Plex PIN、Audio Station 直通/转码、SFTP TOFU 验收；`iPhone 13` SFTP/FTPS 前序曾因 USB 配对被跳过，需确认最新包覆盖无遗漏。
- [ ] **B-05｜第 6 / 7 号大目标三端实机深化验收**
  - **现状**：iPhone 13 已抓到 15 秒 Debug 横幅，60 秒实弹留 B-03。Agent 巡检与双端独立配对、DS918+ 主卷百分比的跨端一致性，以及 Apple TV 端收藏／已看、DSM 外挂字幕、样式延时和 HDR／Dolby Vision 输出待逐项验收。
- [ ] **B-06｜Plus 与上架发布线阻塞项（第 3 号大目标第 1 / 4 / 5 件，需 `$99/年` 付费开发者计划）**
  - **现状**：StoreKit 2 仅完成本地测试，真机 Sandbox 购买/恢复/到期回收未验；生产 CloudKit 容器与跨真机真实同步因免费账号未启用；带完整 CloudKit entitlements 的正式签名 Release IPA 被免费描述文件阻塞；App Store Connect 隐私问卷、KSPlayer/FFmpegKit（GPL v3）与 MobileVLCKit（LGPL v2.1）分发路线决策（及向组件供方确认 4 个嵌入版本）与 TestFlight/App Store 提交未开始。
- [ ] **B-07｜第 8 号大目标（暂缓）与第 04 节既有开放边界**
  - **现状**：`PX-03` 自动画质/原画优先/必要回退（`PX-04` 清晰度入口按用户决定暂缓）；弱蜂窝/外网三入口大文件同条件实测与真实听音/帧时间；SMB 越根 blocker；Jellyfin 多设备同 Device ID 互踢及公网冷启动 401 稳定性；NAS 受损样本《请回答1988》S1E2/S1E3 替换健康源后复验；系统密码输入框首次焦点异常根因与读屏无障碍全量补验。

---

## 二、本次全局只读审查新发现问题清单

### P0｜安全隐患、闪退风险与误删凭据

- [ ] **A-P0-01｜TLS 证书固定（Pinning）被静默替换且读接口缺锁**
  - **位置**：[AppStateStores.swift](../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift#L60-L99)
  - **问题**：`CertificatePinStore` 遇到 `storedFingerprint != fingerprint` 时直接覆写 `pins[key] = fingerprint` 并仅打一条 warning 日志，不会拦截连接或弹窗让用户确认；`trustedCertificateData(host:port:)` 读取钥匙串时未加 `lock`。
- [ ] **A-P0-02｜Navidrome 恢复播放队列卡片存在数组越界崩溃风险**
  - **位置**：[NavidromeLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift#L156-L165)、[TVNavidromeView.swift](../../tvos/NastartTV/Sources/TVNavidromeView.swift)
  - **问题**：直接索引 `snapshot.songs[snapshot.currentIndex].title`，未先校验 `snapshot.songs.indices.contains(snapshot.currentIndex)`，快照与索引不一致时会直接闪退。
- [x] **A-P0-03｜「记住密码 / 记住填充信息」开关在点保存前即刻抹除 Keychain**
  - **位置**：[LaunchpadConnectionViews.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)
  - **问题**：切换 `rememberPassword` / `rememberFilledBinding` 时，binding `set` 在用户点击「保存」前（即使最终点「取消」）就立即删除 Keychain 与保存配置。
  - **验收**：`3176c582` 双机通过取消、下滑和连接失败后的配置回填，关闭原误删缺陷。成功关闭记忆的生产提交方法以隔离测试证实删除后才调用偏好保存回调。成功提交后的页面和冷启恢复仍待隔离走查。 [双机回传与隔离证据](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-AUDIT-T01-T02-DEVICE-ACCEPTANCE.md)
- [ ] **A-P0-04｜网络媒体会话泄露与凭据/TLS 边界薄弱**
  - **位置**：[AudioStationLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift#L188-L206)、[AudioStationClient.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift)、[WebDAV.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/WebDAV.swift)、[PlexStore.swift](../../ios/Nastart/Nastart/Features/Launchpad/PlexStore.swift)、[SubsonicClient.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SubsonicClient.swift)、[TMDBSettingsView.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TMDBSettingsView.swift)、[LaunchpadView.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)
  - **问题**：
    1. `AudioStationStore.makeSession` 每次请求新建 `URLSession(configuration: .ephemeral, delegate: ...)` 且从不调用 `finishTasksAndInvalidate()`，存在 `URLSession`/socket 泄漏；`AudioStationClient` 登录把密码放进 GET query 并在媒体 URL 暴露 `_sid`。
    2. `WebDAV.swift` 未接入 `NetworkMediaTLSAnchorRegistry`，自签名校验口径与其他协议脱节。
    3. `PlexStore` 默认用明文 `http://` 且默认 `allowsSelfSignedCertificates: true`。
    4. `SubsonicClient` 明文密码存入 Keychain 并拼进 query 参数（未在非 HTTPS 下做强提醒）。
    5. `TMDBCredentialVault.save` 先删旧 key 再写新 key，写入失败会丢原有 API Key；`Jellyfin` `signOut` 后 Keychain 仍残留 `fallbackEndpoints`。
  - **T02 TMDB 子项**：双机通过重开已保存状态，隔离真实 Keychain 通过首存、替换和删除，注入失败时保留原值。真机写删跳过。其余子项按任务书推进。 [双机回传与隔离证据](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-AUDIT-T01-T02-DEVICE-ACCEPTANCE.md)

---

### P1｜核心功能逻辑、状态机与跨端一致性缺陷

#### 1. Plus 会员门控与 iCloud 同步
- [ ] **A-P1-01｜Plus 过期后 iCloud 同步仍可运行、主题状态错位且部分权益未门控**
  - **位置**：[NastartApp.swift](../../ios/Nastart/Nastart/App/NastartApp.swift#L324-L384)、[MineView.swift](../../ios/Nastart/Nastart/Features/Mine/MineView.swift)、[LaunchpadView.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[AppTheme.swift](../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)、[AppStateStores.swift](../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)
  - **问题**：启动/前台/`CKAccountChanged` 只看 `cloudSyncStore.isEnabled` 未校验 `hasPlus`；主题过期时 `MineView` 回退 `.aurora` 与 `LaunchpadView`/`AppTheme` 逻辑不一致；`PlusView`/`NastartPlusPurchaseOptions` 读取 `plusStatus` 而非 `hasPlus`；`.unlimitedCards`/`.multipleDevices`/`.moreReminders` 未在对应功能处实施真实门控。
- [ ] **A-P1-02｜iCloud 同步顺序倒置与合并覆盖风险**
  - **位置**：[NastartApp.swift](../../ios/Nastart/Nastart/App/NastartApp.swift#L322-L329)、[NastartApp.swift](../../ios/Nastart/Nastart/App/NastartApp.swift#L361-L368)、[CloudSyncStore.swift](../../ios/Nastart/Nastart/Core/Stores/CloudSyncStore.swift)
  - **问题**：启动和回前台均**先运行 `runTaskAutoDetection()` 再执行 `syncNow()`**，本地刚生成的默认探测任务会反向覆盖远端已静音/处理状态；缺少全部写路径的 `scheduleSync` 调用，任务合存在单向覆写风险，部分失败仍更新 `lastSuccessfulSyncAt`。

#### 2. 连接、服务探测、文件浏览与任务自动检测
- [ ] **A-P1-03｜服务 `.unknown` 状态未探活即跑自动检测，且刷屏/抹掉 Snooze**
  - **位置**：[AppStateStores.swift](../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift#L1081-L1126)、[TaskAutomation.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TaskAutomation.swift)、[TasksView.swift](../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)
  - **问题**：`apply(provider:)` 把服务重设为 `.unknown` 后当场以 `connectionStore: nil` 执行 `runTaskAutoDetection()`；`runLiveAutoDetection` 未刷新 DSM 且断连时仍跑；`certificateUntrusted: false` 硬编码使证书不可信永不触发；外网域名断开时不聚合并按每项服务刷屏告警；自动检测把 `nextReminderOverrideAt` 清回 `nil` 直接抹掉用户点的「稍后提醒」；`domainReachable == nil` 在 LAN 下存在盲区。
- [ ] **A-P1-04｜端点覆盖、网络切换与状态刷新多处错位**
  - **位置**：[LaunchpadServiceDetailViews.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)、[LaunchpadConnectionViews.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)、[LaunchpadLayoutViews.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)、[LaunchpadView.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[AppStateStores.swift](../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)
  - **问题**：
    1. `ServiceEndpointOverrides` 以 `dsmSession?.baseURL.host ?? "nas"` 键存储导致多 NAS 串库，且 `refreshServiceHealth` 忽略覆写端点。
    2. `LaunchpadConnectionViews` 缺少 `accessLocation` 选择器，Tailscale / VPN / 单标签非 `.local` 主机被锁死 HTTP 访问；Agent-only 配对未调用 `/v1/snapshot`；SSH 安装命令硬编码 `http` + 不允许自签名；QR 扫码忽略自签名标记。
    3. 家庭 Wi-Fi 切蜂窝时残留过期 `lanAddress`，DSM `code 119` SID 过期恢复存在陷阱；DSM 断开时主页徽标与详情页/抽屉状态不一致；`LaunchpadView` 一次刷新触发两次 `refreshServiceHealth()`。
    4. `AgentStatusView` 缺 15 分钟自动变 `.stale` 定时器；`AppDataStore` 防抖导致手动强制刷新需连按两次才真请求。
- [ ] **A-P1-05｜文件浏览器、设备状态与提醒弹窗交互漏洞**
  - **位置**：[DevicesView.swift](../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)、[DSMClient.swift](../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift)、[TasksView.swift](../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)、[LocalTaskStore.swift](../../ios/Nastart/Nastart/Core/Stores/LocalTaskStore.swift)
  - **问题**：
    1. `FileBrowserView` `.onDisappear` 清除 `needsRetry`，失败后重进误显示「空文件夹」；空文件夹触发全量 `refreshDSM`；搜索将父路径一并匹配；`DSMClient.listFolder` 超过 25,000 项静默截断；`FilePreviewView` 存在不可达外部分享状态；`DeviceStatusView` 诊断行状态写死 `"good"`/`"watch"`。
    2. `ReminderCreateView` 在证书剩余 `< 48h` 时算出过期/无效提醒日；`TaskDetailView` 使用 `@State isMuted` 不同步且不显示日内提醒具体时间；`scheduleReminder` 与 `reconcileReminders` 存在权限竞态；`LocalTaskStore.reconcileTask` 始终返回 `nil`。

#### 3. 媒体库能力缺口与入口错乱
- [ ] **A-P1-06｜各原生媒体库能力断层及入口错乱**
  - **位置**：[LaunchpadView.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[EmbyLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)、[EmbyLibraryStore.swift](../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryStore.swift)、[PlexLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/PlexLibraryView.swift)、[PlexStore.swift](../../ios/Nastart/Nastart/Features/Launchpad/PlexStore.swift)、[NavidromeLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)、[AudioStationLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)、[LibraryPosterWall.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift)、[LaunchpadLayoutViews.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)、[ServiceCardView.swift](../../ios/Nastart/Nastart/Features/Launchpad/ServiceCardView.swift)
  - **问题**：
    1. **Jellyfin**：`.musicAlbum` 被映射为可播放单条项目而非专辑曲目列表。
    2. **Emby**：无搜索、无剧集切轨、无外部播放器接力；`EmbyLibraryStore.disconnect()` 在 `isLoading == true` 时被阻止，卡加载时无法断开。
    3. **Plex**：无子级分页、无剧集选轨、`PlexStore.resumeSeconds` 忽略时间戳、`PlexItemLink` 不观察续播变更。
    4. **Navidrome / Audio Station / File Station**：Navidrome 硬限 `60` 条、Audio Station 硬限 `100` 条且缺歌手/歌单封面、文件夹/歌单下 `.searchable` 失效；File Station 投射到 `NetworkMedia` 的文件在 `LibraryPosterWall` 中不可播。
    5. **入口重复与损坏**：`LaunchpadMediaShortcuts` / `LaunchpadMediaDestinations` 遗漏 Audio Station 且存在 `sheet` 套 `fullScreenCover`；`ServiceDetailView` 仍保留已失效的「打开外部应用」及冗余「输入媒体地址」。

#### 4. 音视频播放器与 Apple TV 对等缺陷
- [ ] **A-P1-07｜iOS/iPadOS 视频播放器核心引擎与生命周期缺陷**
  - **位置**：[GreenfieldVideoPlayerView.swift](../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift#L612-L615)、[GreenfieldVideoPlayerView.swift](../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift#L1833-L1836)、[LaunchpadView.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[LaunchpadServiceDetailViews.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)
  - **问题**：
    1. `AVPlayer` 分支下 `controls.updateRate` 在暂停时直接早退拦截；未接入 `PlaybackSubtitleAppearanceStore` 与 `subtitleDelayAction`；PiP 下缺少外挂字幕合成。
    2. `pipDidClose` 调用 `model?.stop(); closePresentation?()` 直接结束整个文件夹播放会话。
    3. `SharedBuiltInPlayerView` 在 `allowsExternalHandoff == true` 的出错态缺关闭/完成按钮；退出无差别清空 `MPNowPlayingInfoCenter`（误清后台音频锁屏）；独立 `GreenfieldVideoPlayerView` 不写 `MPNowPlayingInfoCenter`。
    4. `ServiceWebUIView` 仍调用老旧 `BuiltInMediaPlayerView`，源码中残留 `usesGreenfieldPlayer = true` 后的死代码；`VLCMediaPlayerSession` 字幕延时空实现、字幕样式硬编码且缺 `supportsPictureMode`。
- [ ] **A-P1-08｜音频播放器倍速、路由、布局与宿主架构不统一**
  - **位置**：[AudioPlayerView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift)、[FolderPlaybackPresentation.swift](../../ios/Nastart/Nastart/Playback/FolderPlaybackPresentation.swift)、[NastartApp.swift](../../ios/Nastart/Nastart/App/NastartApp.swift)
  - **问题**：iOS 每次切曲把倍速重置为 `1.0x`（与 tvOS 保留倍速相反），倍速菜单顺序与视频端不同；全端缺 `AVRoutePickerView`（AirPlay 入口）；单曲与队列入口顶部/控制栏布局跳变；`NowPlayingListView` `.disabled` 与操作能力不自洽；`AudioPlayerMoreMenu` 把「更多」无障碍标签错设为 `"audio.player.speed"`；`MiniPlayerBar` 以零散 overlay 挂载而非 `NastartApp` 根级 `AppPlaybackHost`；`AVAudioSession` 策略未统一。
- [ ] **A-P1-09｜Apple TV（tvOS）端死屏、无信任证书失败与能力缺失**
  - **位置**：[TVAudioPlayerView.swift](../../tvos/NastartTV/Sources/TVAudioPlayerView.swift#L456-L491)、[TVViews.swift](../../tvos/NastartTV/Sources/TVViews.swift)、[TVUnifiedPlayback.swift](../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift)、[TVEmbyView.swift](../../tvos/NastartTV/Sources/TVEmbyView.swift)、[TVNASViews.swift](../../tvos/NastartTV/Sources/TVNASViews.swift)
  - **问题**：队列自然结束或手动清空置 `didFinishQueue = true` 后陷入无出路死屏；音频元数据用 `URLSession.shared` 遇自签名 HTTPS 必败；`TVViews` 在无字幕或 AVPlayer 上仍展示不可用的 HDR/字幕面板；`TVUnifiedPlayback` 把 Plex 结束状态误报为 `.paused` 且未恢复已选音字幕轨；`TVEmbyDetailView` 忽略本地断点；tvOS 允许非 Plus 直接切入 `.commandCenter`/`.glassDeck` 主题。

---

### P2｜UI 视觉风格统一性、对比度、交互与 iPad 适配

- [ ] **A-P2-01｜核心按钮与警告色存在低对比度/不可读问题**
  - **位置**：[LaunchpadView.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[AppTheme.swift](../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)、[NetworkLibraryPlaybackView.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/NetworkLibraryPlaybackView.swift)、[EmbyLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryView.swift)、[PlexLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/PlexLibraryView.swift)
  - **问题**：`JellyfinLoginView` `.tint(AppTheme.primaryAction)` 导致深色背景下按钮几乎不可见；`#F58F30` 橙底配白字对比度约 `2.38:1`（远低于 WCAG AA 4.5:1）；`NetworkLibraryPlaybackView` 硬编码 `.tint(.orange)`；`EmbyDetailView` / `PlexDetailView` 使用纯黑背景与未包装的朴素系统按钮。
- [ ] **A-P2-02｜主题材质割裂与预览失真**
  - **位置**：[LaunchpadLayoutViews.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)、[MineView.swift](../../ios/Nastart/Nastart/Features/Mine/MineView.swift)
  - **问题**：`ServiceListRow` 与 `OtherDiscoveredServicesDrawer` 写死浅色/独立表面色，不随 Dark Mode / Glass Deck 联动；`MineView` 主题卡缩略预览与真实界面渲染不符。
- [ ] **A-P2-03｜圆角、iPad 宽度、列表风格与卡片规范高度碎片化**
  - **位置**：`ios/Nastart/Nastart/` 全局、[TasksView.swift](../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift)、[AudioStationLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)、[NavidromeLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)、[SourceContext.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/SourceContext.swift)
  - **问题**：全代码存在 `14` 种魔法 `cornerRadius`（`6` 到 `24`）；iPad 混用 `720/820/960/1400pt` 四套最大宽度；`TasksView` 分段 `Picker` 缺容器包装、多处页顶写死 `.padding(.top, -12)`、子页缺 `.inline` 标题、`ReminderWatchRow` 双层卡片圆角嵌套；Audio Station 5 段控件在窄屏文字截断、Navidrome 混用 7 种封面尺寸；`NetworkPageStyle.cleanGrid` 被忽略；`JellyfinPosterCard` 重复造轮子未复用 `MediaPosterCard`。
- [ ] **A-P2-04｜iPadOS < 18 切 Tab 丢导航状态、缺空态与缺删除/断开确认**
  - **位置**：[AppTabRootView.swift](../../ios/Nastart/Nastart/App/AppTabRootView.swift)、[DevicesView.swift](../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)、[LaunchpadServiceDetailViews.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)
  - **问题**：iPadOS `< 18` `NavigationSplitView` 使用 `.id(...)` 切 Tab 会重建销毁当前导航栈；`DockerContainersView` 等缺空状态页、`DevicesView`/`TasksView` 缺 `.refreshable` 与陈旧横幅；断开 Agent、重置服务隐藏态、恢复端点等高风险操作缺少 `confirmationDialog` 二次确认。

---

### P3｜文案准确度、多语言本土化缺口与死代码清理

- [ ] **A-P3-01｜页面标题与集成状态文案明显过时或错误**
  - **位置**：[MediaServiceViews.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaServiceViews.swift)、[AppTheme.swift](../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)、[MineView.swift](../../ios/Nastart/Nastart/Features/Mine/MineView.swift)
  - **问题**：`MediaServiceViews.swift` 连接页对 Plex / Navidrome / Subsonic **统统写错标题为 `"添加 Emby 连接"`**；`NastartPlayerIntegrationRows` 仍显示「原生媒体库尚未接入」等过时文案；「连接/登录/配对」「地址/端点/服务器」译法不统一。
- [ ] **A-P3-02｜多语言本地化大面积缺口与硬编码**
  - **位置**：[zh-Hans Localizable.strings](../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)、[en Localizable.strings](../../ios/Nastart/Nastart/en.lproj/Localizable.strings)、`ios/Nastart/Nastart/`、`tvos/NastartTV/Sources/`
  - **问题**：`zh-Hans` 相比 `en` 缺失 **`410` 个本地化 key**（`1360` vs `1770`）；iOS SwiftUI 代码含 **`117` 处未本地化硬编码中文**（集中在 `NavidromeLibraryView` 37、`AppTheme` 25、`PlexLibraryView` 21、`AudioStationLibraryView` 17、`TasksView` 10 等）；tvOS 全部 9 个源码文件含 **`246` 处硬编码中文**。
- [ ] **A-P3-03｜历史死状态与冗余组件清理**
  - **位置**：[DevicesView.swift](../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)、[LaunchpadServiceDetailViews.swift](../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)
  - **问题**：清理 `FilePreviewView` 不可达 `showExternalPicker`/`externalSharePayload` 与写死 `"iso"`、废弃 `BuiltInMediaPlayerView` / `usesGreenfieldPlayer = true` 旧分支及重复 `JellyfinPosterCard`。

---

## 三、复核记录区（供 Codex 与 Muse 回填确认）

> 说明：Codex 与 Muse 完成复核后，在各自确认结论处补充「**核实成立 / 误报撤回 / 补充新发现**」并附精确位置或真机截图证据，待全部清单封版定稿后再排批执行修复。

- **Codex 代码复核状态**：合入 T01 与 T02 TMDB 子项，隔离 iOS 宿主补验 6/6。A-P0-04 的其他风险继续按任务书拆分。 [双机回传与隔离证据](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-AUDIT-T01-T02-DEVICE-ACCEPTANCE.md) · [修复任务书](GLOBAL-AUDIT-REPAIR-PLAN-2026-12-01.md)
- **Muse 真机复核状态**：iPhone 13、iPad A16 用 `3176c582` 通过 T01 回填保护、T02 重开读取。B-01 本轮无音频窗口。`0761620a` 的 B-02／B-03 部分验收仍按原包归档，追加验证未回传新结论。 [双机回传](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-AUDIT-T01-T02-DEVICE-ACCEPTANCE.md) · [旧包验收](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-B02-B03-IPHONE13-ACCEPTANCE.md)

### Muse 附带发现（iPhone 13，0761620a）

| 观察 | 归口和后续证据 |
|---|---|
| a. 播放停在 1:39:26 后，两次点播放器「从头播放」仍留在片尾。 | **T11**。对照手指与 WDA 的实际命中、引擎结束状态及首帧，确认重播控制是否响应。 |
| b. 15 秒调试横幅写「待处理」，点击实际进入提醒详情。 | **T06／T14**。T06 核实际路由与冷热态，T14 对齐提示文案。 |
| c. 点字幕轨后自动关闭面板。 | **T11**。确认选轨后的预期交互，保留实际切轨与读数持久化通过的证据。 |
| d. 待处理有 Agent 容器健康告警，播放器拖动进度条疑似非线性。 | **T04** 核 `nastart-agent-spk-agent-1` 告警来源和同窗握手／服务探活；**T11** 分别核原生触控和 WDA 的拖动比例及实际 seek。 |
