# Nastart 后续全盘优化思路与指导性工作计划（2026-12-02）

- **制定背景**：第一轮 Claude 规范 UI 重塑与 Agent 四步引导（`6e2e50f1`）已实签部署至全部四台真机（`iPhone 18 Pro Max`、`iPhone 13`、`iPad A16`、`Apple TV 4K`）。用户今日白天评估 UI 实机观感并将携带 **iPhone 18** 外出，家里保留 **iPhone 13 + iPad A16 + Apple TV 4K + DS918+** 调试环境；同时用户明确指出 **当前真机无法解锁 Plus 会员权益，导致「流光 / 栈列」等主题与会员功能无法查验**。
- **规划范围**：逐项盘点截至 2026-12-02 的已实现项、待验收项（`B-01`–`B-07`）、全局只读审计未闭环项（`T04`–`T15` / `A-P0-01`–`A-P3-03`）、UI 主题与 Plus 调试短板，形成可执行、按终端能力切分的分批落地路线，供今日继续推进及明日 Codex 额度恢复后协同执行。
- **无损回退基线**：本地分支锚点 `checkpoint/pre-claude-ui-2026-12-02`（`c71da954`）继续保留，UI 微调期间可随时对照或退回。

---

## 一、调试环境变化与终端分工矩阵（iPhone 18 外出期间）

| 设备 | 现状与连接 | 本阶段承担职责 | 暂不覆盖场景 |
|---|---|---|---|
| **iPhone 13**（`iOS 16.3.1`，USB） | 在位，可直连 `ios-deploy` / `pymobiledevice3` / WDA；*注意：`T04` 断连后当前 Agent 处于未配对态* | 窄屏 UI & 深浅色三主题验收、iOS 16 兼容性、音频复播完整场景（A/B/C + 15/30/60m 到期暂停）、`T06` 通知与日历周日、Agent 重配实测、媒体库（Audio Station/Navidrome/Emby/Plex）与 SMB/WebDAV/SFTP/FTPS | 弱蜂窝/无 SIM 外网场景以单列标注或 18 回位补测 |
| **iPad (A16)**（`iPadOS 26.6`，USB） | 在位，可直连 `devicectl` / `pymobiledevice3` | 宽屏与横竖屏自适应、iPadOS 导航保活、三主题宽屏与侧栏效果、`P2 #7` 添加 NAS 定夺、Audio Station 双栏歌词实播、`T06` 同日延后明天同时间 & 日历宽度、SFTP/FTP/Jellyfin 三入口 | 外出蜂窝/公网冷启 |
| **Apple TV 4K**（`tvOS 27.2`，LAN Wi-Fi） | 在位，可 `devicectl` 安装/拉起/4K 截屏 | tvOS 顶栏胶囊与 `220pt` 分类大卡、三主题与 Plus 门控、音频播完死屏修复、自签名封面 TLS 修复、`B-05`（Jellyfin 收藏/已看、DSM 外挂字幕、样式延时、HDR/Dolby Vision）、Emby/Plex/Navidrome 遥控体验 | 远程外出网络 |
| **iPhone 18 Pro Max**（`iOS 27.0`，用户随身） | **用户携带外出**；保留用户域名+端口配置 | 用户白天日常使用并评估 **UI 观感 + 公网访问直观体验**（不远程改写其设备状态与 DSM 配置） | 待用户带回后补做整机新包覆盖、外网/蜂窝 `lanAddress` 剥离与 `code 119` 终验 |

---

## 二、全面体检：到底还缺什么（六大维度彻底盘点）

### 维度 A：会员与多主题实机验证阻塞（用户新指出的直接痛点）
1. **iOS 真机无法开启 Plus 模拟权益（阻断流光/栈列主题与会员门控实测）**：
   - [AppStateStores.swift](../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift) 中 `EntitlementStore.isDebugPlusActive` 目前 **只读取启动参数 `-NastartDebugPlusActive`**；正常真机点击图标启动时恒为 `false`，且免费开发签名下 StoreKit 无商品可购，导致 `.glassDeck`（流光）和 `.commandCenter`（栈列）在真机永远锁死。
   - **已有状态错位（`A-P1-01`）**：`MineView.PlusView` 与 `NastartPlusPurchaseOptions` 读取的是 `plusStatus` 而非 `hasPlus`；主题过期回退逻辑中 `MineView` 曾写 `.aurora` 与当前默认 `.cleanGrid` 口径不一。
2. **tvOS 主题门控与 Plus 页脱节（`A-P1-09`）**：
   - [TVNASViews.swift](../../tvos/NastartTV/Sources/TVNASViews.swift) 中 `TVPlusView` 硬编码传入 `membership: .unavailable`，而主题切换直接写 `@AppStorage("appearance.launchpadTheme")`，未统一读取 Plus 状态，也无 Debug Plus 调试开关。
3. **新版 UI 下流光/栈列主题实机一致性尚未逐页打磨**：
   - 本轮 Claude 重塑优先落准了默认 `.cleanGrid`（清流）；**流光（`.glassDeck` 渐层+毛玻璃）** 与 **栈列（`.commandCenter` 左侧指标轨+紧凑列表）** 在新版卡片圆角、黑白反色胶囊、悬浮 TabBar 与 `LaunchpadThemePreviewArtwork`（预览图仍为旧版样式，见 `A-P2-02`）上必须逐页真机验证。

### 维度 B：UI 细节、竞品/审计遗留与交互微调（原 `T13` / `P2` / 播放器交互）
1. **用户白天真实体验反馈**：待用户评估本轮 Claude UI 在 18 / 13 / iPad / Apple TV 上的布局松紧、配色、信息密度与流畅度。
2. **已知交互/视觉遗留**：
   - **`P2 #7` 定夺**：`LaunchpadConnectionViews` 在 `usesOnlyConfiguredAddress == true`（如 iPad）时自动展开「高级选项」，需用户定夺是保持「非默认设置自动展开展露风险」还是严格默认折叠。
   - **竖屏内联播放器热区/坐标偏移**：`MUSE-2026-12-02` 记录 iPhone 18 内联竖屏播放器左上 X / 暂停键 AX 坐标与截图偏约 `20pt`，需在 iPhone 13 / iPad 手指实点确认是否影响真手点击。
   - **对比度与组件残余（`A-P2-01` / `A-P2-03`）**：`#F58F30` 与白字对比度约 `2.38:1`（低于 WCAG AA 4.5:1）、`JellyfinLoginView` 深色按钮不可见、`NetworkLibraryPlaybackView` 硬编码 `.tint(.orange)`、`EmbyDetailView`/`PlexDetailView` 纯黑原始按钮、`ReminderWatchRow` 双层圆角嵌套、`AudioStation` 窄屏 5 段控件截断、`JellyfinPosterCard` 未复用 `MediaPosterCard`、全局残余魔法圆角与 iPad `720/820/960/1400pt` 碎片宽度、`NetworkPageStyle.cleanGrid` 被忽略。

### 维度 C：在位真机尚未补齐的近期功能验收（原 `T04` / `T06` / `B-01`–`B-05`）
1. **iPhone 13 待补闭环**：
   - `MUSE-2026-12-02` 中途暂停后的音频复播场景 A/B/C（特别是 **15/30/60 分钟定时器真实到点暂停 + 锁屏控制清理**，以及 **`B-01` 手指实点展开「睡眠定时」子菜单**）。
   - `T06` 返工项逐条验证：`Debug ·` 独立行、`访问位置` 标题与 AX、**60 秒本地通知实弹送达及冷/热态点击跳转「待处理」**、日历周日列点选、`Test Notification` 横幅跳转路由对齐。
   - `T04` Agent 配对恢复（需用户从 DS918+ Container Manager 取 6 位配对码）：实测新版 **Agent 四步引导 → 复制 `show-config` → 6 格 OTP 输入 → 配对握手**，并核 `nastart-agent-spk-agent-1` 告警过滤。
2. **iPad A16 待补闭环**：
   - `Audio Station` 实际播放与宽屏封面+歌词双栏舞台验证。
   - `T06` 同日目标「延后 1 天」推进至明天同时间 + 日历 `.popover` 周日列宽度验证。

### 维度 D：数据安全、同步秩序与原生媒体库缺陷（原 `T07`–`T10` / `A-P0-02` / `A-P0-04` / `A-P1-01`–`06`）
1. **CloudKit 与 Plus 门控（`T07`：`A-P1-01` + `A-P1-02`）**：
   - 修复启动/回前台先跑 `runTaskAutoDetection()` 再 `syncNow()` 导致本地新建探测任务覆盖远端静音/已处理的倒置问题；补全所有写路径的 `scheduleSync`；部分失败不推进 `lastSuccessfulSyncAt`。
   - 补齐 `hasPlus` 到期/未开通对后台 iCloud 同步的拦截，以及 `.unlimitedCards`、`.multipleDevices`、`.moreReminders` 三项真实门控（可利用 Batch 0 的 Debug Plus 开关完成开关前后双态实测！）。
2. **网络会话泄漏与协议安全边界（`T08` + `A-P0-04`）**：
   - 修复 `AudioStationStore.makeSession` 每次新建 `URLSession` 不调 `finishTasksAndInvalidate()` 的泄漏与 GET query 明文密码暴露。
   - `WebDAV.swift` 接入 `NetworkMediaTLSAnchorRegistry`；收紧 `PlexStore` 默认 HTTP 与盲目允许自签证书；`SubsonicClient` 非 HTTPS 强提示；`Jellyfin` 登出清除 Keychain `fallbackEndpoints`。
   - **T08 SFTP + SMB 越根**：完善 `SFTPClient` / `NIOSSHSFTPTransport` 选中根目录越界约束、取消、并发首读、句柄释放与 FTPS 回归，并顺带解决 **SMB 越根 blocker**。
3. **媒体库防闪退与能力补齐（`T09` + `T10`：`A-P0-02` + `A-P1-06`）**：
   - **P0 崩溃风险 (`A-P0-02`)**：修复 `NavidromeLibraryView` 与 `TVNavidromeView` 恢复播放队列卡片未校验 `snapshot.songs.indices.contains(snapshot.currentIndex)` 导致的越界闪退。
   - **入口错乱**：`LaunchpadMediaShortcuts` / `LaunchpadMediaDestinations` 补入 Audio Station、消除 `sheet` 套 `fullScreenCover`、`ServiceDetailView` 移除失效的「打开外部应用」与冗余「输入媒体地址」。
   - **库能力断层**：Jellyfin `.musicAlbum` 改为可展开曲目列表（并排查同 Device ID 互踢）；Emby 补搜索/剧集切轨并解除 `isLoading == true` 禁止 `disconnect()` 死锁；Plex 补子级分页/选轨与 `resumeSeconds` 时间戳/观察刷新；Navidrome(`60`) / Audio Station(`100`) 放开列表硬上限、补歌手歌单封面与子目录 `.searchable`、打通 File Station 投射文件在 `LibraryPosterWall` 可播。

### 维度 E：音视频播放器内核与 Apple TV 全量对等（原 `T11` / `T12` / `B-02`）
1. **iOS / iPadOS 播放链（`T11`：`A-P1-07` + `A-P1-08`）**：
   - 修复 `AVPlayer` 暂停时 `controls.updateRate` 早退；补齐 `AVPlayer` 字幕样式/延时与 PiP 外挂字幕合成；修复 `pipDidClose` 误停整个文件夹队列。
   - 统一独立视频与 `SharedBuiltInPlayerView` 的 `MPNowPlayingInfoCenter` 所有权（退视频不误清后台音频锁屏），补全 `allowsExternalHandoff` 出错退出按钮，淘汰 `BuiltInMediaPlayerView` 死分支。
   - 音频与 tvOS 对等：切曲保留倍速、统一倍速菜单顺序、接入 `AVRoutePickerView`（AirPlay）、统一单曲/队列头部布局、`NowPlayingListView` `.disabled` 自洽、修复 `"audio.player.speed"` 误标无障碍 ID、逐步收口 `MiniPlayerBar` 至根级 `AppPlaybackHost`。
   - **字幕/交互真机实测（`B-02` & 附带发现）**：iPhone 13 同句录屏量化延时方向、SRT/ASS、竖屏/PiP、片尾 `1:39:26`「从头播放」、选字幕轨自动关面板、进度条拖动非线性排查。
2. **Apple TV 播放对等与稳定性（`T12`：`A-P1-09` + `B-05`）**：
   - 修复 `TVAudioPlayerView` 队列播完/清空置 `didFinishQueue = true` 后死屏无出路。
   - 电视音频元数据/封面改用信任锚安全 Session（解决自签名 HTTPS 失败）。
   - 修复无字幕/AVPlayer 时误展 HDR/字幕面板、Plex 结束态误报 `.paused` 且恢复已选音字幕轨、`TVEmbyDetailView` 接入本地断点。
   - 实体遥控真片验证 `B-05`：Jellyfin 收藏/标已看、DSM 同目录旁路外挂字幕、样式延时微调、真实 HDR/Dolby Vision 输出。

### 维度 F：文案准确性、410 条多语言本土化与长周期收尾（原 `T14` / `T15` / `B-06` / `B-07`）
1. **文案与本土化硬编码清理（`T14`：`A-P3-01`–`03`）**：
   - 修正 `MediaServiceViews.swift` 连接页把 Plex / Navidrome / Subsonic 标题统统误写为 `"添加 Emby 连接"` 的错误；清理 `NastartPlayerIntegrationRows` 过时文案；统一术语。
   - 补齐 `zh-Hans.lproj/Localizable.strings` 相比英文版缺失的 **`410` 个本地化 Key**（1360 vs 1770），清除 iOS 约 `117` 处与 tvOS 约 `246` 处硬编码中文，抽查中英文与 VoiceOver 读屏，并清理 `FilePreviewView` 不可达分享/写死 `"iso"` 等死代码。
2. **长周期收尾（待条件就位后再做，不提前卡住当前开发）**：
   - `iPhone 18` 归位或可用蜂窝窗口：`T05` 切网清 `lanAddress`、`code 119`、外网域名+端口、弱蜂窝/外网三入口 `PX-03`。
   - 开通 `$99/年` 付费开发者计划时（`T15` / `B-06`）：Sandbox 真机购买/恢复/到期、生产 CloudKit 容器、带完整 CloudKit entitlements 的签名 Release IPA、隐私问卷、KSPlayer GPL / MobileVLCKit LGPL 分发最终合规拍板与 TestFlight / App Store 提交。

---

## 三、分批指导性实施计划（执行顺序与分工建议）

### Phase 0（今日立即优先）：Debug Plus 调试解锁 + 三主题真机可验闭环（Batch U0）
- **目标**：让用户与调试端无需 Xcode 启动参数即可在真机一键切换「免费态 / 调试 Plus 态」，立刻解锁并全面检验 **清流 / 流光 / 栈列** 全部 3 套主题。
- **核心改动**：
  1. `EntitlementStore`（仅 `#if DEBUG`）：增加持久化调试开关 `@AppStorage("debug.plusOverride")`（默认 `false`），与 `-NastartDebugPlusActive` 共同驱动 `isDebugPlusActive`；**Release 编译完全剔除该分支**，守住真实付费底线。
  2. `MineView`（仅 `#if DEBUG`）与 `TVNASViews`（仅 `#if DEBUG`）：在「Nastart Plus」页及「外观 → 主题风格」页内增加显眼的「**调试 · 模拟 Plus 权益**」切换开关（iOS + tvOS），方便随时对比「未开通（回退 `.cleanGrid` + Plus 锁）」与「已开通（解锁流光/栈列 + 全权益）」。
  3. 同步顺手修复 `A-P1-01` 中的历史错位：`MineView.PlusView` 与 `NastartPlusPurchaseOptions` 改读 `hasPlus` 视角；`MineView` 过期主题统一回退 `.cleanGrid`（不再引用已淘汰 `.aurora`）。
  4. 按真实最新版 Claude UI 刷新 `LaunchpadThemePreviewArtwork` 预览图，并排查 **流光 (`.glassDeck`)** 与 **栈列 (`.commandCenter`)** 在新版页面（启动台/设备/事项/我的/媒体库）中的材质与文字对比度问题。
- **验收**：装上家内 **iPhone 13 + iPad A16 + Apple TV 4K**，三端分别切换 **清流 / 流光 / 栈列 × 深浅色** 截屏确认并开启功能校验。

### Phase 1（今日～明早）：吸收白天 UI 微调 + 在位三端遗留真机验完（Batch U1 + V1）
- **目标**：把用户对今日 UI 首版的微调意见与三台在家真机积压的功能复验一次性清空。
- **任务**：
  1. 根据用户白天 UI 评估反馈落盘第 2 轮视觉微调，并定夺 `P2 #7`（添加 NAS 高级选项是否按非默认配置自动展开）。
  2. 在 **iPhone 13** 上补齐：`MUSE-2026-12-02` 音频复播 + 15min 真实到点暂停 + `B-01` 睡眠定时手动点击 + `T06`（`Debug ·`/60 秒通知冷热跳转/日历周日）+（取得 6 位配对码后）`Agent` 四步引导实连。
  3. 在 **iPad A16** 上补齐：`Audio Station` 双栏实播 + `T06` 同日延后明天同时间与周日宽日历。
  4. 核实竖屏内联视频播放器顶部 X/暂停热区真实点击与 WDA 偏移原因。

### Phase 2（明日 Codex 额度恢复后，双工并行固本）：安全、同步、原生库与播放内核
建议明日 Codex 额度恢复后按文件域无冲突拆分，加速收敛 `T07`–`T14`：

| 并行波次 | Codex 主负责域 | Gemini 主负责域 | 阶段出口（家内三机实测） |
|---|---|---|---|
| **波次 1** | **Batch S1（`T07`）**：CloudKit 先拉再巡检、`scheduleSync` 补全、Plus 过期停同步 + 三项未门控真实拦截 | **Batch S2（`A-P0-04` + `T08` + SMB）**：`AudioStationStore` Session 泄漏、WebDAV 接入 TLS 锚、Plex/Subsonic/Jellyfin 安全修补、SFTP 越根与 SMB 越根 blocker | 单元测试全绿 + iPhone 13 / iPad 双机复验免费态 vs Debug Plus 态切换、SFTP/WebDAV/FTPS/SMB |
| **波次 2** | **Batch P1（`T11`）**：`AVPlayer` 倍速/字幕样式/PiP 会话、`MPNowPlayingInfoCenter` 所有权收敛、音频倍速保持 + AirPlay 入口 + `AppPlaybackHost` 根宿主 | **Batch S3（`T09` + `T10`）**：`Navidrome` 越界崩溃 (`A-P0-02`)、Jellyfin 音乐专辑展开与 Device ID 隔离、Emby/Plex 补分页与选轨、Launchpad 入口去重纠偏 | iPhone 13 / iPad 实机验证 `B-02` 字幕方向与 PiP、音频锁屏隔离、媒体库连续播放与防崩溃 |
| **波次 3** | 真机自动化 / WDA 回归与集成（含 `B-02`/`B-04`/`B-05` 跨端验证） | **Batch P2 + C1/C2（`T12` + `T13` 尾项 + `T14`）**：Apple TV 队列结束死屏、自签元数据 TLS、Plex/Emby 对等、高对比度色值修正、`添加 Emby 连接` 标题纠正、410 条多语言补齐与死代码清理 | **Apple TV 4K** 实体遥控 + 4K 实屏验收 `B-05`；iOS 中英文切换与 VoiceOver 抽检过关 |

### Phase 3（终局收敛）：iPhone 18 归位联调 & 商业上架预备（`T15`）
1. **iPhone 18 归位终验**：覆盖最新 UI + 全功能最终包（严格保持 `connect.remembered.host` 原域名+端口），跑通蜂窝/外网切网（`T05`）、`code 119` 恢复与全端一致基线。
2. **$99 开发者计划就位后一口气执行 `T15` / `B-06`**：开启真实生产 CloudKit 容器、创建 App Store Connect 商品并做真机 Sandbox 购买/恢复/到期回退（关闭 Debug Plus 开关后实测）、导出正式签名 Release IPA、完成开源许可确认与 TestFlight / App Store 提交。

---

## 四、立刻可动工的第一步建议
在您携带 **iPhone 18** 出门前后，只要您确认批准本计划，我即可先独立起手执行 **Phase 0（Batch U0：Debug Plus 调试切换开关 + 主题预览实时化 + 流光/栈列主题双态查验）**，编完直接覆盖家里留守的 **iPhone 13、iPad A16 与 Apple TV 4K** 并截图验证，做到真机上三套主题都能一键体验与验收，不耽误您白天的体验评估，也为明早 Codex 归位铺平路线。
