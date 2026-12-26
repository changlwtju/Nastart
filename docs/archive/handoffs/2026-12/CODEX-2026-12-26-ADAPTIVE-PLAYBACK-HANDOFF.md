# 2026-12-26 蜂窝自动选路、转码供给与续播接续

工作区 /Users/lagransun/workspace/Nastart，HEAD 840cbbfa，接手时 214 项 dirty。旧包基线为 Muse 已测 iOS 65ce7754…，174,076,656 字节、UUID 594354AD…，以及 tvOS 实际代码 dylib acf9fa97…、UUID CEDABC0E…。旧包描述文件至 2027-01-01。新包由 Muse 重新签名、核包并保数据覆装。 [蜂窝复现](MUSE-2026-12-26-CELLULAR-TRANSCODE-STALL-REPRO.md) · [续播与四档复测](MUSE-2026-12-26-RESUME-WEAK-LINK-REVERIFICATION.md) · [旧包 §23](../../../testing/VIDEO-PLAYBACK-FULL-ENTRY-COMPETITOR-MATRIX-2026-12.md#23-2026-12-26-续播弱链路与电视证据复测登记包-65ce7754--tv-dylib-acf9fa97)

## P1-1 蜂窝转码粘性

- 1 MiB 蜂窝探针和转码段交付只提供容量下限。旧包的低读数能改变原画 verdict，转码的产出上限又限制了恢复证据。无证据 verdict 原已允许尝试原画，2 Mbps 是需要转码时的兜底预算。路线可用性、设备能力、音轨和字幕仍参与决策。18 两张图的实际路线和会话归属待诊断。
- PlaybackRouteDecisionPolicy.originalVerdict 对非受限公网蜂窝，把无证据、单侧下限和过期证据统一交给原画探索。新探针与原画路线准备并行，复用 originalRouteWarmup 的端点与网络校验。新鲜双边不足仍可直接转码。600 秒后旧原画估计退出决策，陈旧的低估也会移除。探索通过前的 Range 吞吐只给当次会话。
- PlaybackOriginalExploration 在渲染器阶段用 9 秒或正文计数 64 MiB 触发一次接管，已前进两秒且退出缓冲则验证成功。边界按约一秒轮询，限制的是探索决策。准备接管时可能继续运行旧流，64 MiB 不是这段时间的总流量硬上限。失败探索不写持久容量，后续回落受既有尝试预算约束。
- PlaybackShadowCapacityPolicy 在转码有至少 5 秒储备且实际推进时启用。当前档/下限达到 cap 的 80% 后持续健康 12 秒可测，否则 30 秒。相隔至少 45 秒，每个 rendition 最多三次。Wi-Fi 发夹也可走该分支。取同代际、同认证端点的 8 MiB Jellyfin 数据，5 秒截止，以总时间计首字节和慢启动，拒绝缓存、部分完成或换路径结果。达到源码率 ×1.35 的正向样本可开启一次原画恢复，不写持久估计。新探针走共享鉴权预算，401、407 或冷却令探针中止。

## P1-2 转码供给与标签

旧包 M-01 09:55 首段请求 8.25 秒，随后两段 2.52、2.85 秒。稳态每约 4 秒到一段，单段传输约 0.6–0.9 秒。瞬时速率会同时受服务端产出、网络和播放缓冲节奏影响。

- PlaybackTranscodeSupplyPolicy.reserveRendition 为公网原画缺水降档再预留一档，旧 Wi-Fi 12 Mbps 目标下到 10 Mbps。新鲜双边不足而直接转码的高档起播也预留一档。受网络 cap 限制。真实编码余量和储备改善待实测。
- AuthenticatedMediaProxyTransfer 在有效 HLS 段终态增加 hlsFirstSegmentWaitMs、hlsSegmentRequestToFirstByteMs、hlsSegmentArrivalIntervalMs 和连续需求下的 hlsAvailabilityToRealtimeRatio。实时比使用名义 4 秒媒体长度，涵盖服务端和传输。请求空闲或分段不连续时不估实时比，末尾短段不用于判断编码速度。
- PlaybackDownloadStatus.follow 用原 AX 状态带模式/请求档位上限，例如「转码 10 Mbps · 已缓冲」「直连 · 13.8 MB/s」。准备态用同一转码前缀。保留 1 秒实收采样以观察段间归零和突发。现有 AX 标识保留，比较完整文案的探针需容许前缀。

## P1-3 降档、F-06 02:05 和 iPad M-01

09:55 旧基线中的 9.729 秒在清单，清单后约 7.094 秒至候选首个解码帧，再约 6.975 秒对齐。媒体清单约 2.87 MB，重写 75 ms。候选解码时旧流仍领先约 5.34 媒体秒，到第三段才带约 1.27 秒可播储备提交。观察到 0 秒储备时，候选画面与实际可用范围仍不足以接管。

GreenfieldVideoPlayerView 以公网 Wi-Fi 原画低储备和新鲜供给差发起一次可撤销的候选协商和清单预准备，在正式降档确认之前开始。恢复、seek、换轨、PiP 及退出会按候选所有权取消或释放。清单/首段加载和计划准备并行，旧流已停等且储备 <0.3 秒时，将候选连续储备要求由 0.5 降到 0.2 秒，保留对时、解码帧和最终复核。观察 replacement_speculative_started、replacement_speculative_manifest、automatic_downshift_requested、候选首段、replacement_candidate_decoded/aligned 和 replacement_committed。提交包含 decisionToCommitMs、negotiationMs；另计预准备到提交，避免漏算用户等待。

| 旧包同 trace | t0→HTTP 首字节 ms | open / 流信息 / 初始 seek ms | 首视频包→接受帧 ms | 接受帧前 AVIO 累计 | t0→t3 / t0→t4 ms |
|---|---:|---:|---:|---:|---:|
| 13 F-06 00:36 ① | 870 | 677 / 241 / 504 | 1713 | 26.56 MB | 4839 / 6749 |
| 13 F-06 00:36 ② | 835 | 785 / 215 / 608 | 793 | 13.79 MB | 4126 / 6022 |
| 13 F-06 00:36 ③ | 642 | 598 / 182 / 560 | 1287 | 22.37 MB | 4074 / 5978 |
| 13 F-06 02:05 ① | 852 | 688 / 172 / 645 | 10256 | 102.37 MB | 13762 / 15657 |
| 13 F-06 02:05 ② | 746 | 881 / 273 / 611 | 3321 | 40.78 MB | 7037 / 10632 |
| 13 F-06 02:05 ③ | 666 | 658 / 164 / 555 | 9891 | 102.56 MB | 12930 / 14825 |
| iPad M-01 ① | 609 | 248 / 52 / 451 | 388 | 12.85 MB | 1999 / 3895 |
| iPad M-01 ② | 480 | 228 / 76 / 992 | 1171 | 11.56 MB | 3792 / 5653 |
| iPad M-01 ③ | 400 | 65 / 52 / 488 | 1182 | 14.78 MB | 2730 / 4627 |

- F-06 深段首关键帧距接受帧约 6.51、2.04、5.95 媒体秒。①③ demux 拉包约 10.51、9.99 秒，而解码调用总和约 41、45 ms。同窗连续 32 MiB 的 206 正文多窗约 3.2–4.1 秒，窗口交接额外几十毫秒。00:36 用同类原画路线，关键帧前滚量较少。02:05① 的正式降档请求发生在 t4 后，与退出同秒取消；造段候选在退出时取消，②③未见请求。三个正式样本均没有低档提交。
- 90 秒样本从最后一次后跳约 07:40:25 开始。内部缓冲约 07:40:21–30、07:40:31–39，与采样重叠约 13 秒，主要缺口有回填/再缓冲支持。哈希法 0 次与内部事件是不同计量，精确媒体秒损失 U。
- iPad ② 的初始 seek 0.99 秒、首包至接受帧 1.17 秒。一次深点 206 有约 0.35 秒首正文等待、2.43 秒正文传输，并有起播准备与 +2 秒推进。PlaybackKSOptionsPolicy 仅对私有 IP / Wi-Fi Jellyfin MKV 续播的本地 Range 应用 1 MiB probe 和 256 KiB 短前向跳读。KSMEPlayer 对初始显示时基保留亚秒精度。交互 seek、TS/ISO 和稳态不使用该 LAN 参数。
- 02:05 长 GOP 的精确定位依赖仍在。尚无实证达到 F-06 三次 ≤8 秒及 90 秒推进 ≥88、iPad 三次 ≤3.5 秒或降档快于 24–29 秒。新包全部待验。

## P2-1 转码字幕与 Menu

旧包仅证实 D 档探针快照未匹配 tv.player.subtitles，现有 TVPlaybackPresentation 在 HUD 展开时本就生成字幕按钮。离线回环前两轮截至开默认轨、关闭记忆、换片与 Menu 均成功，末项的无轨夹具却被 AV 推导成「隐藏式字幕」。失败轮 AX 附件确认了真实选项，因而在无轨媒体清单明确声明 CLOSED-CAPTIONS=NONE 后复测。转码路线现在会在代际切换时唤出 HUD，增加可访问的唤出控件以及无轨时的 tv.player.subtitles.unavailable。TVPlayerControlsModel 优先使用 PlaybackInfo 给出的可选源轨，缺源轨时读取 AV legible 轨。服务端切轨继续协商并保留弱链路转码的 12 Mbps 路线。TVPlaybackSourceAdapter.jellyfin 恢复此片有效的服务端显式关闭/轨道选择，按作品分开。真机 D 档实际字幕能力、原快照当时的 HUD 状态和转码回焦仍 U。

## P2-2 F-06 两次退出

私有采集目录及可用本机系统报告目录未找到匹配 PID 的 crash、Jetsam 或系统终止记录。09:28/09:42 起播后回桌面、WDA 短时失联和 pid 71797→72161→72375 有记录。崩溃、Jetsam 或探针操作均为 U。DiagnosticLogStore.recordProcessPhase 独立保存最近八次应用启动，记录 launchID、PID、时间及最近场景阶段，导出可跨 1000 行轮转回看。终止原因仍需系统记录。Muse 在可用的 iPhone 13 USB 窗口可用 idevicecrashreport --keep 从目标设备保留式复制，再核部署包 UUID 与 PID 时间窗。

## 源码映射

| 范围 | 文件与入口 |
|---|---|
| 选路、转码余量、影子测速和事件 | PlaybackRouteDecisionPolicy、PlaybackOriginalExploration、PlaybackShadowCapacityPolicy、PlaybackHLSSupplyObservation [PlaybackPlanningPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift)；JellyfinLibraryStore.makePlaybackRequest、adaptiveFallbackRequest、measureOriginalHeadroom [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) |
| 候选与播放器状态 | GreenfieldVideoPlayerView 的自动候选、GreenfieldAVPlayerWarmup.prepare [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)；AuthenticatedMediaProxyTransfer [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)；MediaPlaybackRequest [LaunchpadPlaybackCore.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadPlaybackCore.swift) |
| LAN 续播与进程证据 | PlaybackKSOptionsPolicy.apply [PlaybackKSOptionsPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackKSOptionsPolicy.swift)；KSMEPlayer.sourceDidOpened [KSMEPlayer.swift](../../../../ios/Nastart/Packages/KSPlayer/Sources/KSPlayer/MEPlayer/KSMEPlayer.swift)；recordProcessPhase [DiagnosticLogStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/DiagnosticLogStore.swift) |
| 电视字幕与回焦 | TVPlaybackSourceAdapter.jellyfin、TVUnifiedPlaybackSession [TVUnifiedPlayback.swift](../../../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift)；AV 轨清单 [TVPlaybackSession.swift](../../../../tvos/NastartTV/Sources/TVPlaybackSession.swift)；TVPlaybackPresentation [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift)；HLS XCUITest [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift) |

## 离线验证

私有证据位于 ~/Library/Application Support/Nastart/DebugEvidence/2026-12-26-codex-adaptive-playback/。各 Xcode 日志首部包含完整命令、选择器与目标。复跑时对 resultBundlePath 使用新路径。

| 证据 | 范围与结果 |
|---|---|
| ios13-final.log / xcresult | 618 项单测含 2 跳过，按用例计 616 通过；3 项 UI 通过，零失败。覆盖蜂窝无证据/低探针/过期/近 cap、正向恢复、段间隔、精确续播/替换、鉴权与证书、进程启动锚点、时间轴、±15、59 pt。 |
| ipad-final.log / xcresult | 5 项单测及 5 项 UI 全通过。含专用 LAN 初始 gate、精确 seek、Range 导出、进程锚点、时间轴隐藏/未知与字幕末行和选中。 |
| tv-hls-certified.log / xcresult | 1 项真 AVPlayer 合成 HLS 段供给测试与 1 项电视 UI 通过。UI 从隐藏 HUD 唤回，核默认 subtitle.16、关闭、同片记忆、换片隔离、显式无轨、面板返回和详情 tv.play 回焦。会话和轨选响应来自离线夹具。 |
| tv-regression.log / xcresult | 33 项单测及 6 项 UI 全通过。覆盖健康原画与弱链路触发、原生字幕和退出、详情复焦、DSM 过期夹具与登录焦点。 |
| network-auth.log、phase-report.log | WebDAV 鉴权和媒体 HTTP 29 项通过；播放阶段报告 48 项通过。 |
| ios-release.log | 通用 iOS Release 无签名构建通过。产物 113,489,176 字节，arm64 UUID 6CBB43B2-6A3A-3B7A-9B10-FC3B7D430E75，SHA-256 aab998261ce4dc49ea7809754b250d12758e48a92e84cdb36cb6210abc8249b4，10:35:10 CST。 |
| tvos-release.log | 通用 tvOS Release 无签名构建通过。产物 42,777,144 字节，arm64 UUID 98A2BEF9-EFCE-38C7-94D1-480D03AF91B8，SHA-256 5f8eb467b444d34ca58f7b3159922f0182f63bb746cc081cb56d519afbce36d2，10:36:54 CST。 |

直接复跑主要离线夹具，可在工作区执行以下命令。四类蜂窝判定在 testCellularExplorationIsStableAcrossMissingLowAndExpiredEvidence，贴 cap 的时间窗、正向升原画及段供给在 testTranscodeShadowHeadroomAndSegmentSupplyAreIndependent。首段、清单取消及连续缓冲对齐均在 PlaybackNextCoreTests 全套覆盖。进程锚点另有跨重启和导出范围测试。

~~~sh
batch="$HOME/Library/Application Support/Nastart/DebugEvidence/2026-12-26-codex-adaptive-playback"
derived="$HOME/Library/Developer/Xcode/DerivedData"
packages="$derived/Nastart-gkhgwmnbjjwztqefkovauifohula/SourcePackages"
mobile="platform=iOS Simulator,id=F5062185-CDA3-421B-96A3-AD1A88033FB0"
television="platform=tvOS Simulator,id=03648080-C84B-4AC8-897D-6B31E47A6022"
xcodebuild -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart \
  -destination "$mobile" -derivedDataPath "$derived/Nastart-Playback-1225" \
  -clonedSourcePackagesDirPath "$packages" -disableAutomaticPackageResolution \
  -parallel-testing-enabled NO -only-testing:NastartTests/PlaybackNextCoreTests test
xcodebuild -project tvos/NastartTV/NastartTV.xcodeproj -scheme NastartTV \
  -destination "$television" -derivedDataPath "$derived/NastartTV-bwxeuboltzwurngdhttuhszukhdv" \
  -disableAutomaticPackageResolution build-for-testing ARCHS=arm64 ONLY_ACTIVE_ARCH=YES
python3 "$batch/run-tv-loopback.py" \
  "$derived/NastartTV-bwxeuboltzwurngdhttuhszukhdv/Build/Products/NastartTV_appletvsimulator27.2-arm64.xctestrun" \
  "$batch/hls-fixture" "$batch/tv-hls-rerun.xcresult" "$television"
swift test --package-path ios/Nastart/Packages/NetworkMedia --skip-update -j 2 --filter WebDAVMediaHTTPTests
python3 scripts/check_documentation.py
git diff --check
~~~

两个通用 Release 使用 iOS 工作区的 Nastart scheme 和 tvOS 工程的 NastartTV scheme，以对应 generic/platform 和 CODE_SIGNING_ALLOWED=NO 构建。完整参数见各 Release 日志。Release 二进制未包含本批 tvOS HLS 离线入口和 iOS 测试降档参数。应用产物是本轮本机编译证据；Muse 核对新签名产物的 SHA-256、UUID 与设备安装归属。收尾 HEAD 仍为 840cbbfa，216 项 dirty，完整路径和只读摘要在私有证据目录。

## 可复制给 Muse

~~~text
请在 /Users/lagransun/workspace/Nastart 的 HEAD 840cbbfa 当前 dirty 源码重签 iOS/tvOS。离线命令和结果见 docs/archive/handoffs/2026-12/CODEX-2026-12-26-ADAPTIVE-PLAYBACK-HANDOFF.md。已通过 iOS/tvOS 无签名 Release、13 单测 618 项含 2 跳过及 3 项 UI、iPad 5 项单测与 5 项 UI、TV 34 项单测与 7 项 UI 含回环 HLS。逐台 fresh 核身份、系统、UDID、连接与包签名期限，记录源码/dirty、配置/时间、二进制及 TV dylib 的 SHA-256/UUID。保数据覆装，无参数正常启动。保留 13 域名＋端口和 iPad IP＋端口。单次正常受控鉴权窗，遇 401／407／冷却立即停流采证。避开 video/downloads/interesting，不改 NAS、Tailscale、路由器或凭据。
13 发夹 Wi-Fi 做 M-01 弱供给降档，记缺水、预准备、requested、协商、清单、首段、对齐和提交的同 trace 单调时钟，同时计预准备到提交。比较旧 24–29 秒、提交储备 0.8–1.3 秒、likelyToKeepUp=no、stalls 49–88。取新档、储备、likelyToKeepUp、stall、推进与段间隔，记录稳定后影子测速与恢复结果。用 AX/截图验证直连、转码速度、已缓冲及准备转码四态，现有标识保留、速率文案带前缀。13 发夹归 Wi-Fi。
电视空闲时独占串行测 13 F-06 两段各三次、13 M-01 三断点、iPad M-01 三断点及 deep50，记录冷/热、实际触点、首包/Range/前滚、t3/t4、AX 上界与降档终态。13 两列均 ≤8 秒且 90 秒推进 ≥88，iPad 两列均 ≤3.5 秒、deep50 误差 0 且每次 ≤1.3 秒，90 秒稳态保持。F-06 深段若退桌面，立即保存时间、旧/新 PID、launchID、场景锚点、同窗 crash/ips/Jetsam/退出原因和 WDA 输入/原返回，原件留私有区。
做电视 A/B/C/D 与同窗 ping、储备和实际协商。C/D 登记转码。D 的 HUD 隐藏后以方向键唤出，先核 tv.player.play 与 tv.player.subtitles，再验默认轨、关闭、同片重进和换片。无轨时核 tv.player.subtitles.unavailable 和清单轨道证据。一次 Menu 关面板，另一次回详情核 tv.play 原生焦点。失败分别回传工具原返回和 HUD 证据，取不到记 U。
守门 13 已 P 续播、iPad F-10 双入口 8/8（85% 实发 x=646）、13 deep85 x=626.4、D 档定位、三个入口 ±15、59pt 首行、字幕末行、证书两组/零组、登录及鉴权、纯自动、原有画面布局与 M2TS/ISO、DSM 列举、竖拖音量。13 WebDAV 缺入口、DSM 自然过期、4G 原画、竞品及 18 九项各自保留 BLOCKED/U。18 等 USB 取 mode/playMethod/maxBitrate/negotiatedVideoBitrate、launch/session 锚点、制式、信号和同窗供给判断两图。蜂窝结束停自有流量，核原 Wi-Fi 已恢复与状态栏图标。全入口矩阵只在 §23 后新增真机节，分享证据脱敏。
~~~
