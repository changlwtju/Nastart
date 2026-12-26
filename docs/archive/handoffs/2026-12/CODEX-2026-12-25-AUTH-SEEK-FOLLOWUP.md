# 12 月 25 日鉴权、目录与 seek 复测接续

工作区 `/Users/lagransun/workspace/Nastart`，基础版本 `840cbbfa`，进场时 195 项未提交修改。交付当前工作树，由 Muse 签装。Codex 本批运行离线夹具与模拟器，真机结果沿用各自旧包记录。文中的设备数值来自 `35a357db…` 的截图哈希与 AX 轮询，耗时为观察上界。签名包和原始证据留在本机。 [Muse 旧包报告](MUSE-2026-12-25-AUTH-SEEK-EVIDENCE-REVERIFICATION.md)

## P1-1 iPad DSM 目录与搜索

- 旧包导出缺目录操作 ID、分页和搜索事件。CTRL 搜索的截图与 AX 在约 10:32 落盘，早于导出所选的 11:12:41 启动。目录与播放原先共享 120 条持久留存，普通日志共 1,000 条。离线夹具复现两处都被播放事件挤出后，目录证据从「本次启动」消失。旧截图只能证明搜索结果为零和可见列表未定位两样本。服务端总条目、实际分页数、CTRL/F-07 是否在返回集、File Station／DS One 对照仍 **BLOCKED**。
- `DSMClient.swift` 在一次终止摘要汇总操作 ID、GET／POST 尝试数（含 GET 重试，API discovery 独立）、已加载/文件夹/文件条数、服务端总数、成功页数及偏移、最终 offset、截断、真空／失败／取消，保留 50 页/25,000 项和既有回退。 `AppStateStores.swift` 把 ID 随目录结果及缓存传到浏览器，`DevicesView.swift` 在提交时用同一 ID 记录已加载、规范化标题匹配及可见匹配数，搜索范围明确为当前已加载目录。 `DiagnosticLogStore.swift` 给目录摘要和搜索结果单独留存最近 128 条本次启动证据。字段只含随机操作 ID、路径摘要、计数及状态，搜索词不落日志。
- `NonPlaybackPolicyTests.swift` 覆盖共享留存复现、混合目录短页续取、offset 0→2、标题规范化和真实摘要。等新包的服务端证据后再决定是否改分页、搜索或排序定位。iPad 按顺序搜索 CTRL 与 F-07，导出同 ID 证据，在 File Station／DS One 用已有会话只读核条数/类型；两片须定位、进文件层并起播。F-03 真空保留，F-10 嵌套可达旧包首帧 3.72 秒，F-10 总长 1:50:43。F-03 真空与列举失败需能区分。

## P1-2 iPad SMB F-10

- 旧包首帧 5.75 秒，tap 50%/85% 各三次无 seek，drag 落 08:58/14:39，按对照总长计算差 −2,783/−4,767 秒。原截图控制栏已收起，拖动前 AX 读不到时钟，驱动按 0% 起拖并以 6,643 秒补算目标。F-10 操作早于导出所选 iPad 启动（11:12:41），诊断仅含之后 M-01 的 trace。实际时间轴是否命中、旧包显示总长及 Range 是否失败均未证实。失败原样保留。
- `GreenfieldKSPlayerRenderer.swift`、`GreenfieldVideoPlayerView.swift` 将原 DSM 的同计划长 TS 时长保护复用于字节寻址网络文件 Reader 路线（SMB 实际走共享 `.webDAVFile` + `.localRangeProxy` 计划）。有明确计划时长时优先使用。夹具中同计划由 6,643 秒缩为 1,050 秒时，旧代码将 50%/85% 提交为 525/892.5 秒。本批保留已建立时长，提交 3,321.5/5,646.55 秒。夹具验证了独立缺口，现场是否出现相同时长缩短仍待证。
- `LaunchpadView.swift` 以同一轨道全宽换算 tap 和 drag，合法触点结束即可提交一次。新增稳定的总时长 AX 标识 `playback.timeline.duration`，未知时显示「—」，等有效时长后提交。记录控制栏可用性、轨道几何、结束触点、算出的目标和可关联的 seek 事件。
- 真机先核截图控制栏、同窗 AX `playback.timeline.seek` 及总长并立刻触控；取不到时判采集未命中，保存证据后重新显示。SMB 50%/85% tap 各三次、drag 各至少一次，全部生效，误差 ≤5 秒、恢复 ≤8 秒，DSM 同项复核。无边界日志时把 HUD 可见、实际触点和同启动导出一起回传。有边界时追加目标/内核完成/实际落点、Range 和是否回退。

## P1-3 iPad DSM F-10 85%

- 实际轨道 x=73、w=674、长 6,643 秒。旧 WDA 脚本写入报告前保留小数，发送时 tap 和 drag 都取 `int(x)`。理论 x=645.9 对应 5,646.55 秒，实际发送 x=645 对应 5,637.68 秒，提前 8.87 秒。旧包落点 5,639 秒，距实际整数触点目标约 +1.32 秒。50% x=410 本来就是整数，落点相对理论值约 +1.5 秒，报告为 +2 秒。这个计算足以解释旧轮 −7 秒；同窗 F-10 内核提交、请求偏移与关键帧证据未保存，吸附仍未证实。
- `PlaybackNextCoreTests.swift` 复现 50%、85% 及两种整数取法，`GreenfieldKSPlayerRenderer.swift` 补请求代际、单调时间和完成时引擎时钟，完成时钟可能由目标初始化，呈现仍由截图／AX 核对。保持既有全宽映射、seek 策略和缓冲 gate。Muse 可使用支持小数的触控，或在这个 frame 发 646（按最近整数，理论偏差 +0.99 秒）。对新协定的 50%/85% 及实际提交目标分别计算误差并保留实际发出坐标。
- 旧包 tap50 ×3/drag50 +2 秒，恢复 2.25–4.00 秒；tap85 ×3/drag85 −7 秒，恢复 1.71–3.51 秒。新包 DSM 50% 与 85% tap/drag 各三次，误差 ≤5 秒、恢复 ≤8 秒，字幕一次 ≤5 秒。若相对真实提交仍偏离，回传本次 trace、Range、队列首帧 PTS 以及能取得的关键帧间隔，供进一步归因。

## P2-1 iPad M-01 原画定位

旧包同一个 `directPlay`／本地 Range trace，三次 deep50 目标 6,849.184 秒，实屏落点约 +1 秒。以下是三次报告数值与同 trace 单调计时，内部就绪和实屏为不同边界。

| 次数 | 实屏恢复上界（秒） | 请求至队列 flush（毫秒，差值） | flush 至首个接受帧（毫秒） | 首个接受帧至 playable（毫秒，差值） | playable 至恢复时钟（毫秒，差值） |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1 | 1.91 | 508 | 509 | 442 | 204 |
| 2 | 1.23 | 145 | 237 | 375 | 142 |
| 3 | 1.65 | 189 | 510 | 441 | 189 |

请求至 playable 原始值 1,459／757／1,140 ms；恢复时钟 1,663／899／1,329 ms。1 与 2 的内部差约 764 ms，其中 635 ms 出现在首个接受帧之前。Range 队列/读时没有可配对的完整区间，无法把前段细分为供给与解码。现有 0.5 秒 gate 和探测参数保持。定向单测覆盖队列容量与恢复边界。Muse 非并发深定位三次，全部 ≤1.3 秒，续播有断点才核 ≤3.5 秒（旧包本轮无断点 U），90 秒稳态卡顿 0、自动档/原画证据齐。若仍超，用同 trace 阶段耗时说明原因再讨论门槛。

## P2-2 iPhone 13 F-06 续播

旧包并发窗的两个旧断点为 01:22:02 → 13.36 秒、00:11:58 → 8.36 秒，首轮 WDA 续签影响从头那段；新断点 4.51 秒。从头 5.11 秒、±15 恢复 0.84/0.75 秒、deep85 −5 秒、deep50 +2 秒、90 秒稳态 0、无崩溃。两组续播录像和截图早于导出所选 11:07:53 启动，缺同次内部耗时。当前不能量化并发的影响，缓冲／探测策略保持。独占网络和 NAS，旧/新断点各三次，逐次保留首帧分布（每次 ≤8 秒）、冷/热准备、探测、首包/首帧、gate、Range、进程和章节证据。并发窗、从头和续播分列，deep85 ≤5 秒、90 秒稳态 0、无崩溃。F-01 本轮旧包从头 5.85 秒，真机门槛 ≤10 秒并保持 90 秒稳态 0。

## P2-3 同窗诊断

- 13 旧包文件为 11:07:53 启动，日志截止 11:08:05，播放均在之前的窗口。iPad 11:12:41 启动只覆盖 M-01；导出表里的 `w0=0` 同时 `windows=0`，不足以证明任何 Reader 窗口很健康。ISO 未进样本。
- `DiagnosticLogStore.swift` 与 `DevicesView.swift` 将实际 Reader 窗口记入计数，按 trace 锚定首尾窗口、路线、冷起播、Range 终态，把保留的 seek 事件放进各 trace 的有界留存。导出启动 ID，并在缺 Reader、ISO 或播放 trace 时给出范围原因。 `ISOPlaybackAdapter.swift` 将实际缓存命中和未完成原因绑定 trace。 `windowBytes` 来自真实窗口事件；取消和失败的终态分别保留。
- 离线模拟千条后续日志，检查 route/playMethod、windowBytes、Range、w0 和 ISO 命中仍可导出。另有文件 UTF-8 与脱敏夹具、代理实读队列夹具和缓存的 UDF 计划夹具。真机 13/iPad 每机在同一次启动内播完立刻导出，配 `launchID`、trace 和时间。Reader 样本取 `windows>0`、`windowBytes`、`w0=0`，ISO 第一次/第二次实际进入后核 `indexCacheHit`，优先核第二次 yes。Jellyfin 原画 HTTP Range 不一定生成 NetworkMedia Reader 窗口，按实际路线记该字段适用性。证书同类 ≤2、鉴权字段与脱敏逐项复核。

## P2-4 与不得回退清单

| 项目 | 本批离线核对与 Muse 门槛 |
| --- | --- |
| 1 纯自动 | 保留原规划与控件策略。旧包 iPad 为自动且 trace 为 directPlay；新包复核菜单和实际路线。 |
| 2 M-07 M2TS | 旧包 13 WebDAV 40 秒×2 卡顿 0；复测记录实际稳态窗，DSM/SMB seek 独立。 |
| 3 4G 原画 | **BLOCKED**，等独立授权窗口，结束先停流并双确认 Wi-Fi 恢复。 |
| 4 13 WebDAV Wi-Fi | 旧包 3/3，M-07 9.45/3.66 秒、M-08 3.56 秒，同机 iPad 并发影响未知。新包同口径核 3/3、无 401/407／冷却。 |
| 5 t0 断点 | 旧包《功夫》续播 2.53 秒，落点 +2 秒；新包保留原断点来源并复测同位置。 |
| 6 DSM 列举 | 混合页、offset、标题规范化、真空/错误、119/408、JSON 引号/方括号、重试上限均走现有夹具。现场 119/408 为 U，禁止注入。保留 F-03 真空、同级文件及 F-10 嵌套可达。 |
| 7 三入口队列与 ±15 | 离线队列与标识回归；两机用 `playback.seek.forward15/backward15` 复核真实时钟，13 SMB/FTP 队列两方向 **BLOCKED**，另核文件夹模式。 |
| 8 BD ISO UDF | 离线缓存命中与同 trace 导出，真机第二次进入 **BLOCKED**；核同源未改、`indexCacheHit=yes`。 |
| 共享鉴权预算 | 离线夹具覆盖任意半开五分钟最多两次凭据失败、终止拒绝后零新增请求、跨进程持久化、400/407/账户保护/会话失效区分；真机只做正常受控窗，遇 401/407 或冷却保存并立刻停。 |
| F-06 / M-01 / F-01 | 按上节门槛；13 M-01 三断点各 ≤8 秒且无长缓冲，iPad M-01 有断点续播 ≤3.5 秒，F-06 双端无崩溃且 deep85 ≤5 秒。缺样本维持 U／BLOCKED。 |
| F-02 / M-02 | 两样本本体 U；须补 F-02 PGS 约 1 秒无黑屏、M-02 切轨零缓冲。旧包 F-01 PGS 与 F-06 音轨约 1 秒。 |
| 59 pt 与字幕 | 旧包 13 三次 y=126 h=59，Jellyfin 行三次出现。横屏和大字号 **BLOCKED**。iPad 字幕末行竖/横屏 ≥50/42 pt，13 横屏字幕面板须可见、可滚且不触发 seek，保持真实待验；模拟器结果另记。 |
| 音量 | 手势夹具核仅右三分之一中部放行及单次 ≤10 个百分点。面板区内外真机待验，先取用户现设音量，单次检查并测后恢复回读。旧包 13 为 0%、原值未知；iPad U。 |
| 诊断 | 两机旧包文件出口可用，证书 2／0；新包按上节补同窗、字段齐、脱敏与取消/失败区分。 |
| 竞品与 iPhone 18 | Lenna／DS One 配对 **BLOCKED**；18 仍是 `49d725bf…` 已装未验，九项待 USB 授权窗口。 |

## 复跑与证据

本机私有证据目录 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-25-codex-auth-seek-followup/`。 `red.log`／`red.xcresult` 保留目录日志丢失和缩短时长的失败，`p1-green-p2-red.log`／`p1-green-p2-red.xcresult` 保留 P1 通过与 P2 导出缺字段的失败。旧包证据目录 `2026-12-25-auth-seek-evidence/` 按各自设备和阶段保留。

iOS 全量定向单测 821 项含 3 跳过、0 失败（`ios-units.log`／`ios-units.xcresult`）。随后复跑增强的 DSM 摘要和新增的 UDF 命中导出测试两项，均过（`iphone13-ui.log`／`iphone13-ui.xcresult`），同次 iPhone 13 UI 4/4。iPad A16 UI 5/5（`ipad-ui.log`／`ipad-ui.xcresult`），含时间轴、59 pt 首行、文件夹队列和两项字幕回归。NetworkMedia XCTest 480 项含 6 跳过、0 失败，另有 Swift Testing 4/4（`network-media.log`）。播放诊断汇总脚本 48/48。iOS 与 tvOS 无签名 Release 构建通过（`ios-release.log`、`tvos-release.log`）。

离线复跑命令：

```sh
swift test --package-path ios/Nastart/Packages/NetworkMedia --skip-update -j 4
xcodebuild -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart \
  -destination 'platform=iOS Simulator,id=E07B7BAA-D058-4BB9-91EC-43341A2C0E7F' \
  -derivedDataPath "$HOME/Library/Developer/Xcode/DerivedData/Nastart-Playback-1225" \
  -clonedSourcePackagesDirPath "$HOME/Library/Developer/Xcode/DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/SourcePackages" \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO -jobs 5 \
  -only-testing:NastartTests/NonPlaybackPolicyTests \
  -only-testing:NastartTests/CertificatePinStoreTests \
  -only-testing:NastartTests/PlaybackNextCoreTests \
  -only-testing:NastartTests/JellyfinResumeAndRecoveryTests \
  -only-testing:NastartTests/MediaPlaybackQueueTests \
  -only-testing:NastartTests/VideoPlayerGestureAndPictureTests CODE_SIGN_IDENTITY=- test
```

## 转发给 Muse

```text
请用 /Users/lagransun/workspace/Nastart 当前工作树重建签名正常包。源码及离线证据见 docs/archive/handoffs/2026-12/CODEX-2026-12-25-AUTH-SEEK-FOLLOWUP.md。逐台现场确认 iPad、iPhone 13 的型号、系统、UDID 与连接，核最新包构建时间、配置、代码签名与二进制 SHA-256，保数据覆盖并确认正常启动。保持 13 的 DSM 域名＋端口和 iPad 的 DSM IP＋端口。iPhone 18、4G 与竞品配对按各自授权窗口处理。
先做 P1。iPad 刷新 movie 目录，依序提交 CTRL/F-07 的原生搜索，各次保留同一 folderOperationID、GET/POST、页数/offset、总数、已加载与匹配计数。仅用已有 File Station/DS One 会话做同目录只读条数/类型对照。两样本进文件层起播，F-03 真空与 F-10 嵌套可达复核。
同机 F-10 DSM/SMB 用当前实屏与新 AX 的时间轴、总长确定命中，记录实际发送坐标和真实提交值。以小数触控或四舍五入到最近整数，若轨道 x=73/w=674，85% 发 x=646，勿截为 645。SMB 各档 tap 3 次、drag 至少 1 次，DSM 两档 tap/drag 各 3 次，落点误差 ≤5 秒、恢复 ≤8 秒，DSM 字幕一次 ≤5 秒。HUD 或总长未确认时先保留截图、AX 和控制可用证据，再重新取得控制。残差保存同 trace 的提交、引擎时钟、队列首帧 PTS 和 Range，能取时加关键帧间隔。
再串行做 P2。iPad M-01 原画 deep50 三次均 ≤1.3 秒，有断点续播 ≤3.5 秒，稳态 90 秒无卡顿。13 F-06 旧/新断点分别独占 3 次均 ≤8 秒，deep85 ≤5 秒、90 秒无卡顿和崩溃。保留原断点、非并发或并发标记和截图哈希/AX 轮询上界。同一次启动播放后立刻导出本次启动，取 launchID、trace、route/playMethod、gate、Range、队列、seek、elapsedMs；实际 Reader 窗口应含 windowBytes 和 w0=0，BD ISO 第二次进核 indexCacheHit=yes。其余按交接防回退清单逐项记录。
只做单次正常鉴权受控窗。401/407 或冷却立即停止，保留脱敏诊断和启动标识。禁止注入鉴权失败、重复真实登录和使用禁区样本。失败回传已验包身份、设备配置/入口、同窗截图与 AX、实际提交和序列、脱敏日志/trace、完成或卡住的步骤。BLOCKED/U 保持登记。
```
