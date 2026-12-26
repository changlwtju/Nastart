# 2026-12-26 §26 自适应播放真机复测接续

接手工作树 HEAD `840cbbfa`，原有 218 项未提交修改。真机基线为 iOS `a5498bf4…`、电视代码 dylib `1d587a55…`，完整包身份见 §26。原始证据归属 `$HOME/Library/Application Support/Nastart/DebugEvidence/2026-12-26-adaptive-followup-device`，下列仅引用数值和脱敏事件。真机更新和复测由 Muse 接续。 [§26 真机矩阵](../../../testing/VIDEO-PLAYBACK-FULL-ENTRY-COMPETITOR-MATRIX-2026-12.md) · [上一轮源码交接](CODEX-2026-12-26-ADAPTIVE-PLAYBACK-FOLLOWUP.md)

## P1-2 候选预算和清单

- `04096D4B` 起播候选协商 1,269 ms、清单 3,811 ms，约 6.1 秒时 `supplyRecovered` 释放。17:02 正式降档才再协商，`speculativeToCommitMs=none`、`decisionToCommitMs=18,785`。原代码以一个 Bool 覆盖整条生命周期。新 `PlaybackSpeculativeDownshiftBudget` 允许起播因供给恢复取消后二十秒、实际进入稳态时再用一次预准备，稳态取消和所有权取消保留原预算。预准备和正式决策的定位、轨道、PiP、会话归属及冷却保护继续生效。
- `3414038C→3A3FE06B` 候选提前 2,036 ms 开始，协商 2,356 ms，首次预准备清单 32,707 ms，正式请求等待该结果 33,044 ms。随后同一候选又走了 11,504 ms 清单阶段，再约 3,003 ms 到首次解码、2,910 ms 对齐。候选第一合格段首字节 513 ms，正文约 4,974 ms。总等待 52,514 ms，requested→commit 50,478 ms，连续储备 1.301 秒，`likelyToKeepUp=false`。旧 `cachedVOD=true` 也可能只表示媒体子清单已缓存，旧导出没有保留两次清单的主／子请求和 TTFB，首个 32.7 秒的上游排队、服务端处理与正文耗时分摊 U。
- `AuthenticatedMediaStreamProxy` 用完整根清单或同路由主／媒体依赖判定缓存命中，已拥有完整 VOD 的候选直接复用。正式接管采用一次预准备结论，非缓存清单交给 AV 用常规单次打开。有错误的预准备释放其资源。清单本地及上游使用 responsiveData，上游 URLSession task 提高优先级。正式弱链路替换期间，原画解复用仅收敛多余读取储备，私网正常播放无这项限制。AV 暖身请求 2 秒储备，真实提交仍要求连续 0.8 秒、解码帧和时钟对齐。清单 root、media 的 elapsed/bytes 与候选阶段锚点分开留存。
- **待真机**。去掉第二个预准备阶段仍无法单独解释或消除 32.7 秒首轮耗时，50.5 秒样本能否降至显著低于 24 秒保持 U。原并发条件至少两窗，逐窗单列 speculative、requested、主／子清单、首段、decoded/aligned、完整两列等待、提交储备与 likelyToKeepUp/供给。保留放弃事件和原画实际推进。

源码：[PlaybackPlanningPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift) · [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) · [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) · [DiagnosticLogStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/DiagnosticLogStore.swift)。

## P1-2 影子测速

`3A3FE06B` 储备 11.38 秒且持续推进，8.51 分钟内已到探针 started，随后同秒返回 unknown。旧导出缺对应 `shadowOriginalCapacity` 明细，无法追溯这一次具体拒绝。源码存在一个确定的早退路径：探针在没有 TaskLocal 的播放器任务中读取 `playbackEndpoint`，可能落到库端点或当时的端点缓存，随后与创建 request 时捕获的认证端点比较失败。这条比较与媒体路径有效性无关。本批由原播放登录上下文固定探针端点，保留会话、凭据、路径代际和响应 origin 校验。8 MiB 使用网络读取并明确禁读缓存，完整大小、HTTP 200 和 URLSession 实际 networkLoad 通过才算正向证据。只有达到源码率 ×1.35 才请求恢复；恢复拿到的实际原画端点需再与探针匹配。

`shadow_capacity_finished.reason` 区分认证、冷却、路径或凭据变化、响应 origin、HTTP 状态、短正文、缺 metrics、非网络响应、超时和 `belowSourceHeadroom`。原画候选解析后若走不同端点，记录 `shadow_capacity_recovery_rejected`。任一未知项都不写入持久容量。正常活跃的 8.5 分钟窗复测四阶段和端点同窗证据，低于源码率门槛时保留原档。真实恢复仍为 U。

源码：[LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 的 measureOriginalHeadroom · [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift) 的 originalCapacityProbe · [PlaybackPlanningPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift) 的 PlaybackShadowCapacityResult。

## P1-4 电视退出与焦点

真机 R1 的日志明确记录一次 Menu 关字幕面板，之后探针以详情底层 `tv.play.exists` 为退出判据，下一次确认焦点时没有第二次 Menu 记录，R2/R3 延续同一播放会话。该窗能证实探针过早结束，真正完成退出后的旧包焦点状态 U。新增常驻播放器 AX 容器 `tv.player.presentation`，播放 cover 激活时详情底层 AX 隐藏。真正 onDismiss 后重置详情作用域的原生焦点并重新定位播放区，保留「从头播放」的原发起按钮。延迟更新有界，方向键主动移动即取消恢复请求。回环 UI 发两次 Menu，先核字幕触发按钮回焦且播放器仍在，再核容器消失和 `tv.play.hasFocus`。真机需三个独立会话逐次核该序列，并守住字幕、HUD 唤出、登录以及无长停滞的旧 P。

源码：[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) 的 TVDetailView · [TVUnifiedPlayback.swift](../../../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift) 的 TVUnifiedPlaybackView · [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift) 的回环退出守门。

## P1-1 / P1-3 精确续播

| 样本 | t0→首字节 ms | initial seek ms | 关键帧至接受帧（媒体秒） | demux 拉包 ms / 首帧前累计 MB | t3 / t4 ms |
|---|---:|---:|---:|---:|---:|
| 13 F-06 00:36 ① | 776 | 1,008 | 1.76 | 3,403 / 33.84 | 7,726 / 9,622 |
| 13 F-06 00:36 ② | 426 | 877 | 1.92 | 2,825 / 32.82 | 6,361 / 8,355 |
| 13 F-06 00:36 ③ | 732 | 987 | 0.29 | 947 / 12.74 | 4,572 / 6,497 |
| 13 F-06 02:05 ① | 819 | 1,224 | 6.51 | 10,659 / 102.37 | 15,225 / 17,121 |
| 13 F-06 02:05 ② | 530 | 1,099 | 0.83 | 1,601 / 21.35 | 5,149 / 8,844 |
| 13 F-06 02:05 ③ | 850 | 894 | 6.29 | 10,058 / 106.44 | 13,517 / 15,412 |
| iPad M-01 ① | 1,217 | 737 | 0.21 | 222 / 12.37 | 2,702 / 4,599 |
| iPad M-01 ② | 469 | 353 | 0.08 | 242 / 9.98 | 1,499 / 3,395 |
| iPad M-01 ③ | 412 | 631 | 0.84 | 803 / 18.04 | 2,342 / 4,349 |

- F-06 深段①③首帧前约 100 MB 的 GOP 正文是主因，首帧后约 1.9 秒到达 +2，说明上一轮改善的短回填有效。② 在两秒推进内另出现约 1.625 秒回填，90 秒窗有正式降档且推进 77 秒。该轮真实长 GOP 数据依赖和切换等待仍在。
- iPad①主要多出首字节等待，③主要多出精确定位和正文。三次内部 t4 均在对应 AX 括号内，内部采样 96／77／105 ms，压缩 AX 轮询无法降低真实内部时延。该轮 iPad 90 秒推进 93 秒、deep50 三次误差 0。
- `PlaybackKSOptionsPolicy` 对已声明 MKV 的 Wi-Fi Jellyfin 原画续播直接指定 Matroska；命名回源短前跳允许 128 KiB 内共用当前响应，LAN 继续用 1 MiB probe 和 256 KiB。确认是未受限的 LAN 续播时，在挂载 KS 之前允许已有的有限首响应接手机制并行开始，约两秒内未接手则撤销。初始解码使用 0.25 秒，命名 Wi-Fi 的短回填改为 0.5 秒，初段预读水位支持连续跨过 +2；后续仍基于真实推进和储备加回稳态。保留精确时间戳、已有 206 有限分窗和满足同请求身份时的响应接手。长 GOP 首帧前的依赖正文仍需按序到达。8 秒及 3.5 秒两列均列为新包 U。
- 真机沿用同断点和独占串行，登记冷／热、媒体回源、切换和任何初次 Range 接手。F-06 两段各三次两列 ≤8 秒、90 秒推进 ≥88，13 M-01、deep85、±15 和首行守门。iPad 三个 LAN 深点两列 ≤3.5 秒，deep50 三次误差 0 且各 ≤1.3 秒，90 秒稳态守门。

源码：[PlaybackKSOptionsPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackKSOptionsPolicy.swift) · [GreenfieldKSPlayerRenderer.swift](../../../../ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift) · [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) 的 prepareSession。

## 离线验证

Xcode 27.2，日志及结果包位于 `$HOME/Library/Application Support/Nastart/DebugEvidence/2026-12-26-codex-adaptive-section26`。日志首部含实际完整选择器。通用 Release 均以无签名配置编译，设备使用 Muse 新签名包。

| 范围 | 结果 |
|---|---|
| iOS Release，`ios-release-delivery.log` | 通过。113,609,200 字节，19:12:03 CST，arm64 UUID `7355C437-F56B-370B-84B4-57674F0F0212`，SHA-256 `7e26497acad513795fa90d0fde95f8deed5fa872543cbb857abf35fb3c41125d`。 |
| tvOS Release，`tvos-release-delivery.log` | 通过。43,045,208 字节，19:07:14 CST，arm64 UUID `68B1F2EB-C213-38B6-80B7-68C0A11C9137`，SHA-256 `ec6513dabd41fb31b1f661015c71a7438bfe1a43116739ba2fcf376248e45436`。 |
| iPhone 13，`ios13-unit`、`ios13-ui` | 587 项单测含 2 项模拟器 PiP 跳过，零失败。4 项 UI 通过，含准备转码、横竖屏 ±15、定位与字幕。起播重置预算、完整根／子清单复用、SDK 完整 8 MiB 单次网络响应与拒绝原因均通过。 |
| iPad A16，`ipad-delivery` | 6 项单测及 3 项 UI 全通过。含首响应接手、真实时钟 +2、精确定位与缓存轮转、时间轴和字幕。 |
| Apple TV，`tvos-delivery-tests` | 6 项单测／回环及 6 项 UI 全通过，含零供给后同断点恢复、转码字幕关闭后真退出、重进和换片、Menu 原生焦点及 DSM 两态。 |
| NetworkMedia，`network-tests.log` | 鉴权／HTTP 与会话所有权 35 项通过。 |
| 其他 | 本地链接检查零缺失，`git diff --check` 通过，双端 Release 二进制检查已有 DEBUG 夹具标识均未出现。 |

中间 iOS 构建发现 SDK 可选 HTTP 状态、Release 网络快照条件编译和增量链接旧签名问题，修正并重建，历史日志保留。收尾 HEAD `840cbbfa`，219 项 dirty，其中新增本交接 1 份。

~~~sh
batch="$HOME/Library/Application Support/Nastart/DebugEvidence/2026-12-26-codex-adaptive-section26"
derived="$HOME/Library/Developer/Xcode/DerivedData"
packages="$derived/Nastart-gkhgwmnbjjwztqefkovauifohula/SourcePackages"
phone="platform=iOS Simulator,id=F5062185-CDA3-421B-96A3-AD1A88033FB0"
pad="platform=iOS Simulator,id=0881F5B3-043D-4F7E-9980-836E0FC49837"
tv="platform=tvOS Simulator,id=03648080-C84B-4AC8-897D-6B31E47A6022"
tv_build="$derived/NastartTV-bwxeuboltzwurngdhttuhszukhdv"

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
  -only-testing:NastartTests/FileStationPlaybackURLTests test-without-building
xcodebuild -xctestrun "$ios_spec" -destination "$phone" -parallel-testing-enabled NO \
  -only-testing:NastartUITests/OfflineMediaUITests/testPreparingTranscodeKeepsModeAndAccessibleValue \
  -only-testing:NastartUITests/OfflineMediaUITests/testFolderVideoQueueShowsBothSeekStepsAlongsideQueueTransport \
  test-without-building
xcodebuild -xctestrun "$ios_spec" -destination "$pad" -parallel-testing-enabled NO \
  -only-testing:NastartTests/PlaybackNextCoreTests/testOriginalResumeBufferRampUsesNamedWiFiRangeAndKeepsPrivateIPSeparate \
  -only-testing:NastartTests/PlaybackNextCoreTests/testPreparedOriginalResponseUsesOneUpstreamGETBeforeAndAfterHeaders \
  -only-testing:NastartUITests/OfflineMediaUITests/testTimelineTapAndDragCommitToTheSamePercentage \
  test-without-building

xcodebuild -project tvos/NastartTV/NastartTV.xcodeproj -scheme NastartTV -destination "$tv" \
  -derivedDataPath "$tv_build" -disableAutomaticPackageResolution -jobs 3 \
  build-for-testing ARCHS=arm64 ONLY_ACTIVE_ARCH=YES
previous="$HOME/Library/Application Support/Nastart/DebugEvidence/2026-12-26-codex-adaptive-followup"
prior="$HOME/Library/Application Support/Nastart/DebugEvidence/2026-12-26-codex-adaptive-playback"
python3 "$previous/run-tv-loopback.py" \
  "$tv_build/Build/Products/NastartTV_appletvsimulator27.2-arm64.xctestrun" \
  "$prior/hls-fixture" "$batch/tvos-rerun-$(date +%H%M%S).xcresult" "$tv"
swift test --package-path ios/Nastart/Packages/NetworkMedia --skip-update -j 2 \
  --filter 'WebDAVMediaHTTPTests|PlaybackSessionLifetimeTests'
python3 scripts/check_documentation.py
git diff --check
~~~

## 可复制给 Muse

~~~text
请在 $HOME/workspace/Nastart 的 HEAD 840cbbfa 当前 dirty 源码签装。工作和离线结果见 docs/archive/handoffs/2026-12/CODEX-2026-12-26-ADAPTIVE-SECTION26.md。逐台 fresh 核设备／系统／UDID／连线、构建配置及时间、签名描述文件、实际 App 和电视代码 dylib 的 SHA-256/UUID，保数据覆盖，正常启动。13 DSM 域名＋端口、iPad DSM IP＋端口保持，Jellyfin 实际回源另列。一个正常受控鉴权窗，401/407/冷却立即停流采证。避开 video/downloads/interesting，保持原 NAS、路由器和 Tailscale 配置。
最高优先复测 13 起播预准备供给恢复取消后，稳态真实缺水是否再发一次。原并发条件至少两次，逐次记录 speculative start、requested、HLS warmup root/media、首段、解码、对齐、speculativeToCommit 与 decisionToCommit，要求两次显著低于 24 秒，提交储备 ≥0.8 秒并记 likelyToKeepUp 或同窗供给及 stalls/推进。取至少 8 分钟转码窗 shadow finished 的 reason、容量、恢复或原档结果，缺事件回传 gate 和同窗路径/储备。
电视 XCUITest 重新诱发三次独立转码。第一次 Menu 关字幕面板并验证 tv.player.presentation 仍在，第二次 Menu 后等 presentation 消失，再验证 tv.play.hasFocus 与后续 Select 确实开启新会话。逐轮登记 route generation、installed→rendition、推进与任何看门狗；守字幕显式关、同片记忆、两片转码换片隔离、HUD 唤出和登录焦点。
电视空闲时串行复测 13 F-06 两段各三次，两列各 ≤8 秒，90 秒推进 ≥88，另守 13 M-01、deep85、±15 和 59 pt。iPad M-01 三次 LAN 深点两列各 ≤3.5 秒，deep50 三次误差 0、上界 ≤1.3 秒，90 秒稳态与旧项目守门。失败提供同 trace 首包/Range/接手、精确前滚、t3/t4、缓冲与 AX 括号，电视提供原生焦点与停止会话证据，分享内容脱敏。18 USB、蜂窝、4G 原画、竞品和 13 缺入口保留 BLOCKED；DSM 自然过期待验。新真机结果追加在全入口矩阵 §26 后。
~~~
