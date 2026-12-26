# 12 月 25 日鉴权、定位与诊断跟进复核

源码在 `/Users/lagransun/workspace/Nastart` 当前工作树，基底 `840cbbfa`，保留进场未提交修改。Codex 使用本机证据、离线夹具和模拟器。下文真机数值均属于 Muse 测过的 `0644ef06…` 包，新源码由 Muse 重建签包后获取独立结果。旧包证据位于本机私有目录 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-25-auth-seek-followup-reverify/`，树内只记录脱敏字段。 [Muse 原报告](MUSE-2026-12-25-AUTH-SEEK-FOLLOWUP-REVERIFICATION.md)

## P1-1 iPad F-10 SMB 定位

- **取证。** SMB trace `241BFB3F` 为 `sourceScheme=smb / route=sharedReader`，计划短 ID `C4402A8B`。15:03:18 控件得到 6,643.648 秒，15:03:25 已 `canSeek=true`，操作始于约 15:06:57。原始 `smb-hud.xml` 的 seek 和 duration 节点均已挂载，时长 label/value 均为 `1:50:43`，当时两者 `visible=false`。采集脚本 `ensure_hud` 在无总长时仍可凭可读位置与旧 frame 返回，结果里的 `hud_visible` 为常量。八张触控前 SMB 原图在旧轨道带内均为纯黑（像素区 x=146…1493、y=1968…2077，2×），同位置的 DSM 可见控件图有轨道与滑块。JSON 的 AX 查询和截图跨了显示边界，六次 tap 无 slider/engine 提交且位置自然推进。
- **提交路径。** SMB 拖动前两张截图的控件已消失，同 trace 无 slider 回调。两个 engine 提交 748.28994 和 1,098.06899 秒，对提交前时钟分别增加 264.757 和 298.507 秒，符合画面相对拖动（按总长折算点数，上限 300 秒）。拖动过程中 HUD 重新显示，之后 engine 完成分别 3.618/1.455 秒，时钟恢复分别 4.603/2.360 秒。落点在 748/1,098 秒，符合各自 engine 提交，但相对 50%/85% 错约 −2,573/−4,549 秒。旧轨道 x=73、w=674、y=999、h=44，实发终点 (410,1021)/(646,1021)，脚本的起点约 (121,1021)/(153,1021)。完整时长一直可见于诊断，现有证据解释为隐藏状态下进入相对手势。
- **失败夹具与修改。** iPad 模拟器先显示 120 秒片的时间轴，记录坐标后收起 HUD，再在原处拖动，旧实现把 00:12 变成 01:59。 `LaunchpadView.swift` 用同一个播放器坐标空间记录真实时间轴 frame。隐藏后在该区域起始的横拖只显示控件，并记录 `hiddenTimelineRevealed`。画面其他区域的相对拖动、显示状态下的全宽绝对 tap/drag 路径继续共用。手动显示 HUD 和时间轴交互后的可操作时间从 4.5 延至 8 秒，已开始拖动时暂停收起，手势取消时结束编辑。HUD 可见时以独立静态文本 AX 提供总长，未知时可读「—」、时间轴禁用。引擎同计划 TS 时长保护沿用。正常滑条和画面拖动分别打事件，engine 提交仍按代际对照。
- **Muse 门槛。** iPad SMB F-10 总长约 1:50:43 可见且 AX 可读，50/85 两档各 tap 三次、drag 各一次全部生效，误差 ≤5 秒且恢复上界 ≤8 秒。DSM 同档各 tap/drag 三次，旧包误差 −0.5/+1.45 秒，恢复 0.47–0.61 秒（tap）和 1.90–1.96 秒（drag 含动作），字幕恢复约 1.3 秒。使用同一张 AX 树核时间轴和 duration 的可见性、可用性及 frame，成功确认后立即发触控。截图与 AX 轮询放在同一时间轴上。保留每次尝试，按发送坐标、阶段和手势分类。若 track x=73、w=674，iPad 85% 的整数触控发 646。触点已确认而提交缺失、拖动结束回调与命令期望点不一致、发动后落点偏离，分别报证据。

## P1-2 iPhone 13 F-06 续播

同启动 `9A49DB73`，单机串行 Wi-Fi，六次为公网域名经本地 HTTP Range、`directPlay`。AX 口径为点按至位置 ≥ 屏上断点 +2 秒的轮询上界，约 1.1 秒出现的预置断点值不计入。旧断点 00:36:31 起步，其中正式三次为 00:36:56/59、00:37:02。新断点由 deep85 生成。要求按各自窗口比较，旧包并发的 13.36/8.36 秒与新断点 4.51 秒保留原口径。

| 断点 / trace | AX 上界 s | T0→URL / URL→首字节 ms | open / probe / 初始精确 seek ms | 首视频包→接受帧 ms | 接受帧→playable ms | T0→首帧时钟 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 00:36:56 / `1919D855` | 6.24 | 201 / 220 | 997 / 71 / 884 | 1,426 | 495 | 4,590 |
| 00:36:59 / `4845573F` | 10.07 | 216 / 225 | 1,542 / 159 / 1,244 | 3,874 | 430 | 8,050 |
| 00:37:02 / `338B88E9` | 7.29 | 209 / 226 | 1,020 / 130 / 753 | 2,459 | 333 | 5,491 |
| 02:05:15 / `01F91BED` | 13.59 | 311 / 382 | 1,274 / 85 / 922 | 7,610 | 762 | 11,662 |
| 02:05:17 / `17DAD283` | 13.42 | 205 / 221 | 984 / 152 / 876 | 8,318 | 474 | 11,480 |
| 02:05:20 / `E73DAFAB` | 15.36 | 202 / 230 | 1,198 / 75 / 837 | 1,156 | 504 | 4,510 |

- **首段读包。** 相同 2 MiB probe、0.5 秒启动 gate、精确 seek。新断点前两次从 PTS 7510.67 的关键包开始，需推进 4.60/6.84 个媒体秒，分别丢弃 110/164 帧。接受帧前的音视频路由字节约 60.75/86.58 MB，按关键包到请求断点的媒体时距折合约 106/101 Mb/s，demux 读调用的墙钟 7.68/8.37 秒折合约 63/83 Mb/s。调用区间互有重叠，净 NAS 吞吐与逐 Range 队列分布仍需同窗明确实测。视频解码调用累计仅 28/39 ms，probe 和初始 seek 耗时也远小于读包阶段。第三次赶上下一关键包 PTS 7519.595，首包至接受帧仅 1.16 秒。
- **首帧后再缓冲。** 第三次首帧时钟 4.510 秒，AX 到目标 15.36 秒。其同 trace 以渲染器相对时间 5.555→14.055 秒记录缓冲开始/结束，跨度 8.50 秒，播放卡在 7521.779 秒。缓冲目标当时已升到 4 秒。首次缓冲前引擎读约 11.44 MB/s（91.5 Mb/s），一次完成传输估计 57.1 Mb/s。再缓冲时累计读增加约 72.0 MB，约 67.8 Mb/s，其间仅建立约 4.17 秒可播储备。引擎字节包含读前的数据，分开记录路由字节需求、播放器读速与代理估计。
- **策略。** `PlaybackKSOptionsPolicy.swift` 和 `GreenfieldKSPlayerRenderer.swift` 为 Wi-Fi 下公网域名 Jellyfin 原画本地 Range 的续播增加短期再缓冲门槛。真实时钟开始推进后用 1 秒门槛，最多允许一次短回填。至少前进 2 秒且储备达到正常门槛才提前退出。若连续前进满 8 个媒体秒，或出现第二次再缓冲，恢复正常 4 秒门槛和既有 16 秒容量，进入稳态后不降回 1 秒。手动定位／切轨继续走已有恢复策略。从头、蜂窝、DSM/SMB、原画选路、0.5 秒首次 gate、2 MiB probe 和精确 seek 均按各自原策略处理。此改动针对第三次首帧后的长回填。前两次关键帧前滚的数据量依然可能超过 ≤8 秒门槛。未启用预热，未跳过精确起播位置。
- **诊断与复测。** `PlaybackDiagnostics.swift`、`GreenfieldVideoPlayerView.swift` 将首帧后未被用户 seek 干预、真正推进到计划断点 +2 秒的 KS 时钟标记为 `t4_resume_plus_two`。保留 T0/T3 差值，与屏上整数断点轮询同时报告。`DiagnosticLogStore.swift` 按 trace 保留原有 `bufferTransition` 和门槛记录。旧/新断点各独占三次均须 AX 上界 ≤8 秒，先同一段正常播放后记录实际断点、冷/热准备，另采从头与同一段定位对照。每次留 open/probe、首字节、关键帧/接受帧、gate、供给/消费、首帧后再缓冲与 90 秒连续时钟／屏幕证据。稳态 90 秒从首帧推进且脱离定位后的起点开始，按同 trace 的 buffering 进入/退出单调时钟逐次计数，区间内无操作，保存实际视频推进或画面证据。无完整证据保持 U。F-06 无崩溃。本轮旧包 F-06 deep85 实发 (626,243)，轨道 x=130/w=584、总长内部 8844.928，绝对提交 7512.131，AX 7512。目标触点 626.4 的理论值按 AX 总长为 7517.4 秒。按实发提交约 −0.13 秒，理论档位对比为 −5.4 秒。新包验收 ≤5 秒时优先使用已验证可保留 626.4 的小数坐标，设备/布局变动时重算。若驱动只能发整数，分别报告对实际提交和理论档位的差，保留原门槛。13 M-01 三断点续播各 ≤8 秒且无长缓冲，F-01 从头 ≤10 秒，均补本轮独立证据。

## P2-1 iPad Reader 窗口

旧包同一 SMB trace `241BFB3F` 有 209 窗／w0=2。导出仅保存此 trace 两个正字节窗口（250,000 和 14,680,064）以及最后一条成功、最后一条取消的终态，各有独立 transfer ID。两个 w0 的 window event 已滚出，无法把终态同它们关联，无法判断与两次失败定位的时间关系。iPhone 13 对照 14 窗、w0=0、windowBytes 85–8,912,896。Jellyfin/DSM direct 的缺项保留 notObserved。
- **复现和修正。** `PlaybackNextCoreTests.swift` 模拟日志滚动，旧代码丢失中间的取消窗口与终态。 `DevicesView.swift` 在 Reader 结束队列以同一终态写入窗口和 transfer 结果，带上 ID、单调时间、读／队列／消费者等待与错误归类。无数据且仍在等 Reader 的取消终态独立计数，真正 Reader 失败/超时的零字节仍计 w0。 `DiagnosticLogStore.swift` 每条 trace 保留最多 16 条零字节异常／取消窗口及省略量。保留首尾正常窗口的既有证据。无仪表窗口写 notObserved。idleTimeout 继续算失败。
- **Muse 门槛。** 同一次启动导出 iPad 和 13 的实际 SMB trace。要求 windows>0、windowBytes 有值、w0=0，证书同类 ≤2、取消／失败分开、脱敏正常。若仍有 w0，回传每个窗口的 transfer ID、终态、读／队列／消费者等待、范围、状态、seek 时间边界与错误类型，保留失败供后续修正。BD ISO 二次进入核 indexCacheHit=yes。iPad 旧包 miss 1,647 ms 后 hit 0 ms，13 本轮 ISO 未跑。

## P2-2 DSM 搜索决策

movie 目录同 ID `E79646F1` 一次 GET 分页完整 91/91，搜索范围当前加载目录，CTRL 藏在合集子目录，F-07 是英文标题。两片文件层都能起播，F-03 是真空目录且样本入口无文件。File Station／DS One 对照 BLOCKED。
- **范围明示，建议先选。** 当前 `DevicesView.swift` 的搜索框只写「搜索文件」，空态只写「没有符合搜索条件的文件」或提示清除筛选。因此用户无法从界面区别「本目录无匹配」和「整个库无文件」。建议改搜索框为「搜索当前文件夹」，零结果提示「当前文件夹无匹配，子文件夹未搜索。请尝试文件原名。」以及保留筛选、部分列表、真空和失败的现有状态。仅改双语文案与现有状态分支，0 次新增 NAS 请求。验收需覆盖原生搜索 AX、无匹配、当前层命中、筛选和截断。
- **手动扩为子目录搜索。** 建议独立动作「搜索子文件夹」，递归深度先限两层，串行列举，试点总预算建议 16 个子目录、32 次 GET/POST 实际尝试（重试／回退都算）、≤24 个成功页、≤12,000 项，需在发出每次请求前核总预算。现有每目录 50 页/25,000 条是外部上限。聚合再由整次任务上限控制。目录数组可能只扫到部分，显示实际已查目录及总数可知性、截断及失败。离开、改词、账号或目录切换应取消，迟到结果不更新 UI。用父搜索 ID 关联子目录的操作 ID 和无重复计数。movie 有 91 个下级文件夹，试点上限无法覆盖全部，用户可先定位合集再搜索。读请求可能由当前 0 增至 32，需实现可中断的请求预算、分页、局部状态与集成夹具。
- **标题别名。** 大小写、重音、宽窄与部分标点规范化能帮助拼写变体。跨语言要使用已授权的本地媒体库元数据及同源媒体 ID（标题、原名、原年份），或用户维护的小规模别名。无元数据继续用原始文件名。需维护错误匹配、版本／年份冲突、索引失效、本地存储和无元数据状态。文件浏览器级自动抓取会新增数据依赖与访问量，应单独决定。本批仅评估，现有搜索范围、排序和匹配语义保留。

## P2-3 防回退与复测清单

| 项目 | 离线守门与真机复测 |
| --- | --- |
| 1 纯自动画质 | 选择器与选路无本批改动。M-01 旧包诊断 directPlay，Muse 复核实际 route/playMethod 及无手动选择器。 |
| 2 M-07 31.61 GB M2TS | 离线 TS/Reader 路由、时长及定位策略。真机稳态须 0 次卡顿，本轮旧包未跑 BLOCKED。 |
| 3 4G 原画直连 | BLOCKED，按独立授权窗口。结束先停自有流量，再核原 Wi-Fi 连接和状态栏图标。 |
| 4 13 WebDAV Wi-Fi | 鉴权、队列/Range 走本地夹具。旧窗口 1.42/1.24/3.67 和 9.45/3.66/3.56 秒单列，当前真机 3/3 BLOCKED。 |
| 5 t0 精确落点 | 播放时间域和断点边界夹具，真机精确恢复 BLOCKED。 |
| 6 DSM 列举回退 | 119/408、JSON 引号、页偏移、真空／失败、目录 ID/搜索计数夹具。旧真机 F-03 真空、同级/嵌套可达、CTRL/F-07 目录证据齐。119/408 仅夹具。F-03 起播 BLOCKED。 |
| 7 ±15 与队列 | 模拟器文件夹队列与两个 AX 按钮，真机两台核实际时钟。13 SMB/FTP 双向队列待测。 |
| 8 BD ISO UDF | 离线索引与数据通路，旧 iPad 二次命中 yes。新包实进两次复核。 |
| 鉴权预算 | 半开五分钟最多两次、终止拒绝后零新增请求、重启持久化、400/407/账户保护/会话失效区分，仅夹具注入。两台真机单次正常窗口，401/407 或冷却立刻停。 |
| F-10 与间歇触控 | 见 P1-1。DSM 上轮两次间歇，M-01 预备 seek 一次间歇。目标零间歇，记录所有尝试，区分 HUD 已隐藏、收到 tap/drag 和引擎处理。 |
| M-01、F-06、F-01 | iPad M-01 deep50 上界 0.57/0.49/0.52 秒、误差 0，目标三次 ≤1.3。续播需同启动内部耗时与屏幕推进，≤3.5 秒和 90 秒 0 卡顿仍 U。F-06 旧/新断点与 90 秒按 P1-2。F-01 13 从头 ≤10 秒，90 秒 0 卡顿，保持待验。 |
| 59 pt、横屏、大字号 | 13 旧包 y=126/h=59、位移 0。模拟器存储首行与横屏字幕分别验证，横屏/大字号真机 BLOCKED。 |
| 音量 | 竖拖只在右三分之一中部、单次 ≤10 个百分点，面板竖拖不推高音量。以用户已设音量为基线，测后恢复并回读。iPad 回读 U，13 旧包 0%/亮度 4%，原值未知。 |
| 诊断 | Reader 窗口终态、ISO、证书计数 ≤2、脱敏、t4 及同启动导出。 |
| 外部覆盖 | File Station／DS One、Lenna／DS One 配对 BLOCKED。iPhone 18 不装不验，九项待 USB。禁区样本不得使用。 |

## 验证结果

- `ios-ipad-regression.log/.xcresult` 的 825 项单测中 824 通过、1 跳过、0 失败，含 DSM 目录及鉴权、seek 恢复、Reader、ISO、证书、队列和音量手势。存储首行、文件夹队列和字幕两项均通过。同次界面测试发现总长未知时 AX 的轨道仍报告可用，调整禁用修饰的位置后以最终包复跑。
- `ios-ipad-final.log/.xcresult` 三项时间轴 UI 与三项策略单测均通过，包括隐藏误触、正常 tap/drag、未知总长、DSM/SMB 长时长保护和公网 Wi-Fi 原画续播门槛的路径隔离。
- `ios-iphone13-final.log/.xcresult` 四项 UI 和五项单测全部通过，覆盖存储首行、队列／±15、共用时间轴和未知总长，以及续播门槛、断点＋2 秒和 Reader 零窗口证据。
- `network-media.log` 480 项 XCTest 中 474 通过、6 跳过、0 失败，另有 Swift Testing 4/4。 `phase-report.log` 48/48。签名禁用的 iOS Release 与 tvOS Release 编译通过，日志为 `ios-release-final.log` 和 `tvos-release.log`。

## 离线复跑

本机日志及结果文件目录 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-25-codex-auth-seek-reverify/`。失败证据为 `p1-gesture-red.log/.xcresult` 与 `p1-p2-reader-red.log/.xcresult`。工作树身份与文件摘要见 `source-status.txt` 和 `source-manifest.txt`。使用先前依赖缓存和已配模拟器。以下按前一批命令复跑，测试资源只来自本地夹具。

```sh
swift test --package-path ios/Nastart/Packages/NetworkMedia --skip-update -j 4
PYTHONPATH=scripts python3 -m unittest discover -s scripts -p test_playback_phase_report.py
xcodebuild -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart \
  -destination 'platform=iOS Simulator,id=0881F5B3-043D-4F7E-9980-836E0FC49837' \
  -derivedDataPath "$HOME/Library/Developer/Xcode/DerivedData/Nastart-Playback-1225" \
  -clonedSourcePackagesDirPath "$HOME/Library/Developer/Xcode/DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/SourcePackages" \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO -jobs 5 \
  -only-testing:NastartTests/PlaybackNextCoreTests \
  -only-testing:NastartTests/JellyfinResumeAndRecoveryTests \
  -only-testing:NastartTests/NonPlaybackPolicyTests \
  -only-testing:NastartTests/CertificatePinStoreTests \
  -only-testing:NastartTests/MediaPlaybackQueueTests \
  -only-testing:NastartTests/VideoPlayerGestureAndPictureTests \
  -only-testing:NastartUITests/OfflineMediaUITests/testTimelineTapAndDragCommitToTheSamePercentage \
  -only-testing:NastartUITests/OfflineMediaUITests/testDragOnHiddenTimelineDoesNotSeekOnVideoSurface \
  -only-testing:NastartUITests/OfflineMediaUITests/testVisibleUnknownTimelineExposesPlaceholderAndRejectsSeek \
  -only-testing:NastartUITests/OfflineMediaUITests/testStorageFirstEntryFrameSurvivesLocalReadCompletion \
  -only-testing:NastartUITests/OfflineMediaUITests/testFolderVideoQueueShowsBothSeekStepsAlongsideQueueTransport \
  -only-testing:NastartUITests/OfflineMediaUITests/testVideoSubtitleLastRowClearsTimelineAndCanBeSelected \
  -only-testing:NastartUITests/OfflineMediaUITests/testVideoSubtitleSelectionAutoDismissesPanelAndReopensCleanly \
  CODE_SIGN_IDENTITY=- test
```

## 转发给 Muse

```text
请用 /Users/lagransun/workspace/Nastart 当前工作树重建签名正常包。源码、旧包定性、离线结果及逐项门槛见 docs/archive/handoffs/2026-12/CODEX-2026-12-25-AUTH-SEEK-REVERIFICATION-FOLLOWUP.md。逐台现场确认 iPad A16、iPhone 13 的设备名、型号、系统、UDID 与连接。记录源码版本及未提交状态、构建配置/时间、签名/有效期、包路径、二进制 SHA-256、保数据覆装及正常启动证据。保持 13 的 DSM 域名＋端口、iPad 的 DSM IP＋端口。iPhone 18 不安装、不验收。
先测 iPad F-10 的 SMB、DSM。每次从同一份新 AX 同时核时间轴和独立总长都可见且可操作，随即发送触控。不可见先重新显示，保留失败/间歇计数并区分其类别。SMB 50%/85% tap 各 3、drag 各 1。DSM 两档 tap/drag 各 3，字幕一次。落点误差 ≤5 秒、恢复上界 ≤8 秒，DSM 字幕恢复 ≤5 秒。若 x=73/w=674，85% 发 646。保存实际 start/end 坐标、HUD 状态、时间轴与总长、时间戳、绝对/相对输入事件、提交值、引擎完成、屏幕位置推进。iPad M-01 同口径复核 deep50 3 次 ≤1.3 秒、误差 0。有断点续播 ≤3.5 秒、稳态 90 秒 0 卡顿，标清内部与屏幕证据。
再串行独占做 13 F-06 00:36 和 02:05 两段各 3 次，AX 至断点＋2 秒上界均 ≤8 秒。记录实际断点、从头/同段对照、冷/热准备、t0/t3/t4、关键包、读包/码率、Range、gate 与缓冲转换。deep85 误差 ≤5 秒、无崩溃，x=130/w=584 时优先使用可确证的 x=626.4 小数触点。任何整数触控均如实报告，并分别计算对实际提交和理论档位的差。补 F-06 90 秒稳态 0 卡顿、13 M-01 三断点各 ≤8 秒无长缓冲、F-01 从头 ≤10 秒，逐项按交接复核其余守门。
每机导出同启动脱敏诊断，记录 launchID、trace。实际 SMB Reader 窗口应 windows>0、有 windowBytes、w0=0，取消另计。若有 w0，请回传每个窗口的 transferID、终态、时段、等待归因、错误/Range 与 seek 边界。iPad ISO 二次 indexCacheHit=yes。证书同类警告 ≤2。既有 BLOCKED/U 各守原授权，未测按原状态登记。
鉴权只进行单次正常受控窗口，401/407 或冷却立即停测并保存证据。禁止注入鉴权失败、重复真实登录及使用 video/downloads/interesting 样本。失败回传本轮包身份、设备/入口、断点和网络并发条件、动作顺序、实发坐标、截图、AX、脱敏 trace/时序和有无复现。
```
