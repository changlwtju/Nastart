# 2026-12-26 自适应播放复测接续

接手源码为 Nastart HEAD `840cbbfa` 及工作树原有 217 项未提交修改。基线是 iOS `7d4651dd…`（175,258,704 字节，UUID `8C4DD81A…`）和 TV 代码 dylib `b8f66a13…`（77,426,800 字节，UUID `98C9F98E…`），旧描述文件至 2027-01-01。真机原件仍在本机私有证据区。本文的 iPhone、iPad 和电视旧包结论来自 Muse。新源码运行证据来自离线与模拟器。 [Muse 复测及电视续跑](MUSE-2026-12-26-ADAPTIVE-PLAYBACK-REVERIFICATION.md) · [上一轮交接](CODEX-2026-12-26-ADAPTIVE-PLAYBACK-HANDOFF.md) · [全入口矩阵 §24、§25](../../../testing/VIDEO-PLAYBACK-FULL-ENTRY-COMPETITOR-MATRIX-2026-12.md)

## P1-1 iPhone 13 F-06

同 `playbackTraceID` 对齐公开前已脱敏的数值。AVIO 是截至接受帧的累计读取量，包含元数据和前滚，单位是十进制 MB。每次续播后的保存点略向前移动，同一个造段标签下的三个 GOP 位置不同。

| 造段／次 | t0→首字节 ms | open / 流信息 / 初始 seek ms | 首视频包→接受帧 ms | 首关键帧距接受帧（媒体秒） | demux 拉包 ms / AVIO MB | t3 / t4 ms |
|---|---:|---:|---:|---:|---:|---:|
| 00:36 ① | 856 | 814 / 139 / 456 | 2,931 | 2.335 | 3,040 / 40.02 | 5,724 / 14,716 |
| 00:36 ② | 898 | 462 / 73 / 788 | 614 | 0.417 | 691 / 13.13 | 3,267 / 5,261 |
| 00:36 ③ | 701 | 790 / 183 / 632 | 3,290 | 2.711 | 3,386 / 33.31 | 6,176 / 8,169 |
| 02:05 ① | 899 | 669 / 83 / 298 | 9,988 | 8.633 | 10,220 / 127.26 | 12,606 / 21,802 |
| 02:05 ② | 797 | 710 / 164 / 498 | 1,169 | 1.585 | 1,244 / 18.38 | 3,734 / 5,658 |
| 02:05 ③ | 729 | 733 / 162 / 389 | 823 | 0.375 | 894 / 14.07 | 3,528 / 5,423 |

- **前滚是 t3 差异的主因。** 02:05① 视频解码调用合计 50.5 ms，前置 32 MiB 正文窗约 3.263／2.895／2.699 秒，窗交接从旧任务结束到新 206 约 12–17 ms。00:36① 完成一个 32 MiB 窗，用约 3.147 秒。t0→首字节的差都在约 0.2 秒内，流信息探测为 1 MiB 配置，耗时 73–183 ms。深段首样本和旧包 102 MB、约 10 秒拉包同形态。各样本服务器和客户端冷缓存状态 U，首样本到后续样本还发生了关键帧距离变化，证据支持前滚差异。
- **t3 后还有一次串行补水。** 两段①实际都选中私网 IP 原画 Range。各自首帧后立即把补水门槛恢复到 4 秒，随后再缓冲 6.888／7.200 秒。F-06 90 秒窗以 11:32:34 的定位后读数为起点，11:34:06 汇总，屏上 02:05:39→02:07:03，推进 84。定位补水 11:32:29–32、2.534 秒已结束于窗口开始前。约 11:33:47–55 的 7.100 秒内部再缓冲完整落在采样窗，首尾 AX 取值另有工具开销。截图法 `hash_samples=0`，该列缺有效哈希样本。可归因的精确媒体秒损失 U。11:33:59 有正式降档请求，窗口收尾时未提交；与另一场从头独占 11 分钟无请求分开。上述六次正式续播首帧前均无候选接管。
- **源码。** `PlaybackKSOptionsPolicy.usesEarlyResumeRefill`、`GreenfieldKSPlayerRenderer.advanceSteadyBuffer` 对私网 MKV 续播保留 0.25 秒初始解码门槛与 0.5 秒短回填，待真实推进 ≥2 秒且达到稳态储备才升到常规门槛。受支持的 Wi-Fi Jellyfin 交互定位复用该时序，旧回调仍须先通过本次 seek 的落点校验。短回填与公网预读限速分开，私网按原可用速度读。长 GOP 第一帧仍按 Matroska 关键帧精确前滚，保留有限、起点匹配的 206 窗和现有 probe／短跳读边界。三次深段交接总开销只有数十毫秒，扩大 Range 无法省掉必须取得的 GOP 正文。供给确实不足时，P1-2 的一次预准备与正式降档允许进入实测命中的私网 IP 路线。
- **真机 U。** 02:05① 单 t3 已超过 8 秒。短回填能处理 t3 后的等待，长 GOP 冷样本能否过整窗门槛仍需实测。13 电视空闲独占串行，两段各 3 次分别登记 AX、t4−t0 均 ≤8 秒，首样本同门槛。90 秒推进 ≥88，deep85 x=626.4 的误差 ≤5 秒，±15、59 pt 首行及无退桌面守门。另核 13 M-01 深浅各 3/3。

## P1-2 iPhone 13 降档和影子测速

两次请求前分别为 2.0／2.958 秒储备。两条实际播放计划的 `connectionAddressKind` 均为 `privateIP`，原画是 `localRangeProxy`，候选是 `localHLS`。保存的连接入口与当次媒体回源分类是两种证据。旧预准备先要求公网或命名路线，再要求储备 <1 秒、预测宽限及供给差；本轮在路线门槛已被挡住。旧影子测速也排除了私网候选。第二次降档后约 12:27:30，转码运行采样显示播放中、时钟有推进、储备 52.08 秒、已通过预测宽限与冷却、最近交付约 52.52 Mbps。按 20 Mbps cap 的 80% 计算，此样本接近 cap，若其他输入持续成立，健康计时为 12 秒。对 10 Mbps 档单独计算则走 30 秒。整个 12／30 秒连续健康、历史间隔计数和实际探针资格无法从旧包空事件反推，单个样本可确认储备及推进。12:25:54–12:26:16 有再缓冲和恢复，后续健康计时应重新累计。

| 次 | 请求至提交 | 协商 | 清单 | 清单后至解码 | 解码后对齐 | 提交储备／状态 |
|---|---:|---:|---:|---:|---:|---|
| ① | 23,030 ms | 1,778 ms | 17,033 ms | 3,801 ms | 337 ms | 0.667 s／likelyToKeepUp=false，稳态转 yes，stalls 0→1 |
| ② | 34,581 ms | 468 ms | 8,637 ms | 13,204 ms | 12,212 ms | 0.917 s／likelyToKeepUp=false，stalls 累计 74 |

①主要耗在清单。②首次解码时候选 780.17、原画 788.00，落后 7.83 媒体秒，候选当前连续储备 0，等后续段与追齐。旧代码已用 structured concurrency 并行准备播放计划与 HLS 热身，清单和候选真解码仍是同一消费者的先后阶段。新源码把有界协商及清单提前发起，清单可用后才能选目标段。候选保留同代际、同定位、真实帧与实际连续段约束。对齐采用现有一次缓冲内精确重定位和有界追赶逻辑，当前诊断足以区分前置清单、renderer 和对齐。两次均显著低于 24 秒的目标 U。

- `PlaybackSpeculativeDownshiftPolicy` 纳入实测私网回源，使用储备 ≤4.5 秒、5 秒内供给低于需求且储备正在下降或缓冲，也允许储备 ≤3 秒且下降中真实再缓冲。五秒内的短补水脉冲保留候选，储备 >6 秒、播放意图、用户定位、选轨、PiP、授权或代际变化取消。每条原画路线一次。正式提交仍用已有确认和尝试预算。记录 `replacement_speculative_started/negotiated/manifest/cancelled`、requested、`candidateAcquisitionMs`、`decisionToCommitMs` 和 `speculativeToCommitMs`。清单中途转正时 acquisition 是正式请求开始后的剩余等待，完整协商耗时由 speculative negotiated 单列。弱链路候选接管要求 0.8 秒连续储备并复核解码帧与时间轴，提交同时记录 likelyToKeepUp。
- `makePlaybackRequest` 给 Wi-Fi 带宽驱动的私网降档保留同一认证端点的原画探针。只有自动且原音轨、字幕、设备可走原画才建立探针。低储备立即禁止启动探针，健康计时容许 5 秒目标的段间起伏，在实际储备 ≥5 秒、时钟真推进、无暂停/定位/PiP/鉴权冷却时才发请求。cap 80% 的 12／30 秒、相隔 ≥45 秒、每 rendition ≤3 次保留。8 MiB 完整网络响应、5 秒总时限、同路径与登录上下文、HTTP 200，容量 ≥源码率 ×1.35 才请求一次原画恢复。探针结果本身只作本会话证据。观察 `shadow_capacity_route/eligibility/started/finished`、探针拒绝原因，以及恢复 requested/提交或取消。
- `AuthenticatedMediaProxyTransfer` 给首次合格段写 `hlsFirstSegmentWaitMs`。它要求网络加载、HTTP 200、收到正文、可解析序号、完整 URLSession 请求/首字节/终态时间，且不是可选 primer、代理背压 <100 ms。首次合格段事件原和一般 transfer 共用同一个摘要锚点，会被后续段覆盖，主环也会轮转。旧导出 0 条无法分辨首段没满足条件还是被覆盖。本批 `DiagnosticLogStore` 保留首段专用锚点。旧到达间隔中位 3,818 ms、TTFB 147 ms，持续需求下名义段与实时间比中位 2.67。这是供给证据，不能填成单次提交时 AV 状态。
- **真机 U。** 13 发夹按原并发负载复测至少两次，要求 speculative 先于 requested、两次 decisionToCommit 都显著低于 24 秒、提交连续储备 ≥0.8 秒且 likelyToKeepUp=yes 或提供同窗编码/交付证据，逐次登记 stall 与媒体推进。至少 8 分钟转码窗验证实际探针、鉴权、是否恢复原画。18 蜂窝保持 BLOCKED。

## P1-3 iPad M-01

AX 读取整媒体秒、单次相邻轮询间隔约 0.45–0.57 秒。内部使用亚秒实际断点，KS 时钟回调约 100 ms 一次。首个 AX 达标读数夹在 (2.93, 3.50]、(3.01, 3.53]、(3.31, 3.83] 秒，内部 t4 为 3.428／3.251／3.467 秒，三个值都处于对应 AX 括号。AX−内部约 0.07／0.28／0.36 秒，AX 上界的采样已足以解释该量级。内部 t3→t4 为 1.958／1.893／1.998 秒，t4 超过实际断点＋2 的媒体量为 0.080／0.037／0.058 秒。现有证据没有独立的同步帧/AX 时标来分配具体毫秒给读屏传递与活动时钟。

iPad 保留 1 MiB probe、256 KiB 短前向跳读、精确 seek 和原亚秒时基。私网续播压缩的是首帧后可能出现的串行长回填，保留自然恢复速度。 `PlaybackColdStartTracer.recordResumeProgress` 增加上一采样间隔、媒体推进与阈值越过量。同窗 t3/t4 与 AX 首个达到阈值及其上一读数都保留。**真机 U**，LAN 深断点独占三轮 AX 与内部各自 ≤3.5 秒，deep50 三轮误差 0、各 ≤1.3 秒，90 秒无卡顿，冷/热另记。基线内部全 P、deep50 上界 ≤0.65、90 秒推进 93 秒和两态标签继续守门。

## P1-4 电视首转码

MI4 首轮 +37.8 秒安装 gen2，约 181 秒无 rendition/推进，字幕关闭在 +219.1 秒发起下一代协商。两轮对照的安装到 rendition 为 5.4／7.1 秒，四档 B 是约 23.2 秒。旧包 AV 先等 ready 才做精确起点 seek，也没有 installed 后无供给截止。可用旧沙盒摘要没有 gen2 的网络/首段请求证据。服务端没产出、AV 未发请求或恢复意图、供给接续及字幕渲染等待各自 U。离线阻断清单夹具复现零供给，首轮 AV 在约 20 秒直接失败，早于 26 秒看门狗。

`TVUnifiedPlaybackSession.install` 对弱链路 HLS 入代即排入精确 seek，按当前代际和用户 seek 所有权接收回调，保存播放意图。记录 mounted→queued→completed、首个 AV 供给、实际段请求计数、loaded range、状态及协商触发源。AV 提前失败和 26 秒无供给均在同一保护内，持续有数据但仍不能开始的保护上限为 45 秒。播放意图为暂停时，监测重新计时。保护触发即撤下停滞 item，使用同一片当前断点与有效音轨/字幕，最多一次重协商，协商 12 秒截止；失败结束并显示错误。AV 已观察 401／407 时停止当前转码且不重协商。字幕换轨与自动重试的协商事件分别标注。既有 A 原画以及 B/C/D 弱链路码率和字幕/UI 验收边界保留。

**真机 U。** XCUITest 用同样的 13 发夹并发诱发 ≥3 轮，记录 installed→rendition 及真实推进，>30 秒无供给须有截止及恢复/终止证据。若仍失败，保留沙盒、相邻 AV status/seek/access log/error status 与服务端同窗可分享数值。字幕默认、关闭、同片重进、换片、恢复、HUD 隐藏后方向键唤回、Menu 关面板及回详情焦点逐项守门。

## P2-1 呈现与状态

- 新 DEBUG 模拟器场景以合成时钟调用现有 `PlaybackDownloadStatus.follow` 和 `PlaybackDownloadSpeed`，验证 AX `playback.buffering.downloadSpeed` 的中文值「转码 10 Mbps · 正在准备转码流…」。真机弱供给时在首段到达前采该 AX 值。其余三态仍用原标识与模式前缀。
- 复用 TV 合成回环 HLS XCUITest，两个具有独立作品键的转码会话分别核默认轨与显式关闭。同片重进保持关闭，另一作品恢复默认，覆盖 Menu 和显式无轨。两部真实媒体都进入稳定转码后才可填写该真机格位。
- 复用电视现有 DEBUG DSM 过期/未连接的离线入口，覆盖单一重连入口与回焦、未连接登录焦点。Release 无测试入口。真机在线与正常登录为旧包 P，自然过期待验，当前保持 U/BLOCKED。

## 源码位置

| 范围 | 文件及符号 |
|---|---|
| P1-1、P1-3 | [PlaybackKSOptionsPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackKSOptionsPolicy.swift) 的 usesEarlyResumeRefill；[GreenfieldKSPlayerRenderer.swift](../../../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift) 的 advanceSteadyBuffer、refillAnchor；[PlaybackDiagnostics.swift](../../../../ios/Nastart/Nastart/Playback/Diagnostics/PlaybackDiagnostics.swift) 的 recordResumeProgress |
| P1-2 | [PlaybackPlanningPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift) 的 PlaybackSpeculativeDownshiftPolicy、PlaybackShadowCapacityPolicy、PlaybackHandoffReadinessPolicy；[GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 的采样及 GreenfieldAVPlayerWarmup.prepare；[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 的 makePlaybackRequest、adaptiveFallbackRequest、measureOriginalHeadroom；[DiagnosticLogStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/DiagnosticLogStore.swift) 的首段锚点与有界事件保留 |
| P1-4 | [TVUnifiedPlayback.swift](../../../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift) 的 TVTranscodeStartupDeadline、install、monitorTranscodeStartup、recoverTranscodeStartup 及播放意图快照；[TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift) 的零供给回环 |
| P2-1 | [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 的 DEBUG OfflineVideoAccessoryScene；[OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift) 的准备态 AX；[TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift) 的两片转码、DSM 过期及未连接回焦 |

## 验证与复跑

使用 Xcode 27.2。私有日志和 xcresult 在 `$HOME/Library/Application Support/Nastart/DebugEvidence/2026-12-26-codex-adaptive-followup`，日志首部包含完整选择器。编译验收的通用 Release 产物是无签名 App 主二进制，Muse 另签并核现场安装包身份。收尾为 HEAD `840cbbfa`、218 项 dirty，其中本轮新增 1 份交接。

| 终端／证据 | 离线结果 |
|---|---|
| iOS Release，`ios-release-verified.log` | 通过。113,551,328 字节，15:08:23 CST，UUID `7048B003-F4F0-347C-B9AA-F050A9E50B51`，SHA-256 `3baba971b07b82fe90eec547d9990df7a4b2f9eac93ebdc87581e1dfcb3dd3ed`。 |
| tvOS Release，`tvos-release-final.log` | 通过。42,833,336 字节，15:02:43 CST，UUID `0B0565C3-59A2-3FEF-90A1-9ACBE4E937F3`，SHA-256 `01305ee77e0a9610686e03eb16dcee9cf4ad9e4a58e92a48307f1cc0b0b86074`。 |
| iPhone 13 模拟器，`ios13-tests-final` | 584 项单测含 2 项 PiP 跳过，零失败。准备转码 AX、时间轴和字幕 3 项 UI 通过。±15/队列横屏并行跑有一次 AX 未更新，同一二进制隔离复跑 `ios13-queue-rerun` 通过横竖屏。 |
| iPad A16 模拟器，`ipad-tests-final` | 6 项单测、4 项 UI 全过。含 LAN 门槛、原起点与交互定位、轮转后的 Range 和首段锚点、全宽时间轴、隐藏/未知时间轴与字幕选择。 |
| Apple TV 模拟器，`tvos-tests-final`、`tvos-subtitles-final` | 6 项单测／回环和 7 项 UI 全过。阻断首会话在安装后 20.025 秒由 AV 失败触发一次重协商，零段请求、零字节。gen2 沿用 6 秒断点，约 0.466 秒见 rendition，位置 6.350 秒，连续储备约 5.53 秒。另有正常供给、字幕隔离/无轨、DSM 状态和 Menu 焦点测试。 |
| NetworkMedia，`network-tests.log` | WebDAV HTTP 与会话所有权合计 35/35。 |
| 文档和 Release 隔离 | 本地链接校验零缺失，`git diff --check` 通过。两端 Release 二进制扫描本轮 DEBUG 标签和 TV HLS/DSM 注入标识均为 0。 |

首轮电视回环揭示 20 秒 AV 失败早于无供给截止，已统一进入启动自愈并复跑成功。首轮 iOS 捕获旧 seek 回调可提早触发稳态门槛的回归，以及 UI 未从离线入口启动的问题。终版保留原 seek 落点校验，短回填由 seek 代际识别，UI 使用现有离线入口并以未就绪状态稳定复跑。失败日志保留在私有区。

~~~sh
evidence="$HOME/Library/Application Support/Nastart/DebugEvidence/2026-12-26-codex-adaptive-followup"
derived="$HOME/Library/Developer/Xcode/DerivedData"
packages="$derived/Nastart-gkhgwmnbjjwztqefkovauifohula/SourcePackages"
phone="platform=iOS Simulator,id=F5062185-CDA3-421B-96A3-AD1A88033FB0"
pad="platform=iOS Simulator,id=0881F5B3-043D-4F7E-9980-836E0FC49837"
television="platform=tvOS Simulator,id=03648080-C84B-4AC8-897D-6B31E47A6022"

xcodebuild -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -configuration Release \
  -destination generic/platform=iOS -derivedDataPath "$derived/Nastart-iOS-Install" \
  -clonedSourcePackagesDirPath "$packages" -disableAutomaticPackageResolution -jobs 3 \
  build CODE_SIGNING_ALLOWED=NO
xcodebuild -project tvos/NastartTV/NastartTV.xcodeproj -scheme NastartTV -configuration Release \
  -destination generic/platform=tvOS -derivedDataPath "$derived/NastartTV-Install" \
  -disableAutomaticPackageResolution -jobs 3 build CODE_SIGNING_ALLOWED=NO

xcodebuild -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -destination "$phone" \
  -derivedDataPath "$derived/Nastart-Playback-1225" -clonedSourcePackagesDirPath "$packages" \
  -disableAutomaticPackageResolution -jobs 3 build-for-testing ARCHS=arm64 ONLY_ACTIVE_ARCH=YES
ios_spec="$derived/Nastart-Playback-1225/Build/Products/Nastart_Nastart_iphonesimulator27.2-arm64.xctestrun"
xcodebuild -xctestrun "$ios_spec" -destination "$phone" -parallel-testing-enabled NO \
  -only-testing:NastartTests/PlaybackNextCoreTests -only-testing:NastartTests/CertificatePinStoreTests \
  -only-testing:NastartTests/FileStationPlaybackURLTests \
  -only-testing:NastartUITests/OfflineMediaUITests/testPreparingTranscodeKeepsModeAndAccessibleValue \
  test-without-building
xcodebuild -xctestrun "$ios_spec" -destination "$pad" -parallel-testing-enabled NO \
  -only-testing:NastartTests/PlaybackNextCoreTests/testOriginalResumeBufferRampUsesNamedWiFiRangeAndKeepsPrivateIPSeparate \
  -only-testing:NastartTests/PlaybackNextCoreTests/testFirstHLSSegmentWaitSurvivesSubsequentSegmentsAndLogRotation \
  -only-testing:NastartUITests/OfflineMediaUITests/testTimelineTapAndDragCommitToTheSamePercentage \
  test-without-building

tv_derived="$derived/NastartTV-bwxeuboltzwurngdhttuhszukhdv"
prior="$HOME/Library/Application Support/Nastart/DebugEvidence/2026-12-26-codex-adaptive-playback"
xcodebuild -project tvos/NastartTV/NastartTV.xcodeproj -scheme NastartTV -destination "$television" \
  -derivedDataPath "$tv_derived" -disableAutomaticPackageResolution -jobs 3 \
  build-for-testing ARCHS=arm64 ONLY_ACTIVE_ARCH=YES
python3 "$evidence/run-tv-loopback.py" \
  "$tv_derived/Build/Products/NastartTV_appletvsimulator27.2-arm64.xctestrun" \
  "$prior/hls-fixture" "$evidence/tvos-rerun-$(date +%H%M%S).xcresult" "$television"
swift test --package-path ios/Nastart/Packages/NetworkMedia --skip-update -j 2 \
  --filter 'WebDAVMediaHTTPTests|PlaybackSessionLifetimeTests|AuthenticationRequestBudgetTests'
python3 scripts/check_documentation.py
git diff --check
~~~

## 给 Muse 的可复制指令

~~~text
在 $HOME/workspace/Nastart 的 HEAD 840cbbfa 当前 dirty 工作树上，使用本轮交接 docs/archive/handoffs/2026-12/CODEX-2026-12-26-ADAPTIVE-PLAYBACK-FOLLOWUP.md 的源码签装。逐台 fresh 核设备/系统/UDID/连接，记录配置、源码/dirty、构建时刻、App 和实际 tvOS 代码 dylib 的 SHA-256、UUID 与签名有效期。保留数据覆盖更新，无测试参数正常启动。13 保存的域名＋端口、iPad 保存的 IP＋端口保持，媒体实际回源单列。全轮一个正常受控鉴权窗，401/407/冷却立即停流采证。避开 video/downloads/interesting，不改 NAS、路由器或 Tailscale，分享证据脱敏。
电视空闲时独占串行。13 F-06 00:36 和 02:05 每段各三次，首轮同门槛，登记精确断点、冷/热缓存证据、实际 206 窗及前滚/补水、t3/t4 和两侧 AX 上界。AX、t4−t0 分别 ≤8 秒，90 秒推进 ≥88；记录采样首尾时钟及缓冲是否重叠。deep85 实发 x=626.4，误差 ≤5 秒，±15、59 pt、无退桌面。13 M-01 深浅各三次守门。iPad M-01 LAN 深断点三次两列各 ≤3.5 秒，保存达标 AX 及上一读数、t4 采样间隔与阈值越过量。deep50 三次误差 0、上界各 ≤1.3 秒，90 秒稳态及原标签守门。
13 发夹并发弱供给取两次正式降档，核 speculative started 先于 requested，带协商、清单、首段、decoded、aligned、decisionToCommit 和 speculativeToCommit。两次显著低于 24 秒，提交储备 ≥0.8 秒，登记 likelyToKeepUp 或同窗供给证据、stalls 和实际推进。至少 8 分钟转码稳态采 shadow route/eligibility/started/finished 和原画恢复结果，另采首段等待与其余 HLS 字段、四态 AX 值。若缺事件，导出同启动同 trace 的路线和 gate、实际储备、clock advance、cap、鉴权/冷却及候选取消。
电视 XCUITest 同样用 13 并发诱发 ≥3 轮，A/B/C/D 独立记 ping、路线、实际水位、码率与推进，C/D 记转码。逐轮核 installed、initialSeekQueued/completed、首供给/实际段请求、renditionObserved。无 >30 秒无供给，或有看门狗/AV 提前失败、一次重协商和终态的同代际证据。若失败，返回沙盒数值、工具原返回和 UI 状态。保持 D 定位、默认 subtitle.16、关闭、同片重进、两片均转码下换片不继承、恢复字幕、HUD 唤出、两次 Menu 及 tv.play 原生回焦。守门电视 DSM 在线呈现、表单/OTP/Quick Connect/返回焦点，DSM 自然过期 U。
其余既有 P 逐项守门，包括 13 两类证书/iPad 零类、iPad F-10 SMB/DSM 各 8/8 且 85% 实发 x=646、纯自动 QualityID=auto、鉴权零请求、M2TS/ISO、DSM 列举与面板竖拖音量。18 等 USB，4G 原画、竞品、13 缺失的 WebDAV 入口及蜂窝真机保持 BLOCKED。若进蜂窝窗，收尾停流并核原 Wi-Fi 与状态栏图标。真机结果在全入口矩阵 §25 之后建新节，历史保留。
~~~
