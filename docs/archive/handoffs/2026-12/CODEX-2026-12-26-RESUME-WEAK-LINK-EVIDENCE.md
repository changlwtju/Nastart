# 12 月 26 日续播、弱链路与电视证据接续

工作区为 `/Users/lagransun/workspace/Nastart`，HEAD `840cbbfa`，开工状态 211 项，保留了现有未提交工作。分析使用 Muse 已签装的 iOS `eb626f03…` 与 tvOS 代码 dylib `57b01a8f…`。本轮 Codex 只使用本机、回环夹具与模拟器。真机覆装及验收由 Muse 执行。详见 [Muse 回执](MUSE-2026-12-26-MULTI-TERMINAL-TV-REVERIFICATION.md)、[前轮源码](CODEX-2026-12-25-MULTI-TERMINAL-AND-TV.md) 与 [真机矩阵 §21／§22](../../../testing/VIDEO-PLAYBACK-FULL-ENTRY-COMPETITOR-MATRIX-2026-12.md#21-2026-12-26-多终端与电视接续复测登记包-eb626f03--tv-57b01a8f)。

## P1-1 iPhone 13 独占续播根因

同一个 launchID 的正式 t0–t4、引擎摘要和逐 Range 按 trace 对齐。t2 是首个响应正文回调，视频包、输出和活动时钟各有独立取点。时间单位为秒。前滚体积是首个接受帧前已路由的视频压缩包，不含音轨、字幕或探测。正文窗取 t3 前未受代理背压的窗口，Mbps。末列 Range 计数为 **请求／主动取消请求／终态**，皆截到 t3。代理任务与本地请求并非一对一。

| 样本及 trace | 地址分类 | t1／t2 | 探测／初始定位 | 首视频包→接受 | 起始包距断点／丢弃帧／视频 MB | t3／t4 | 正文窗 Mbps | Range |
|---|---|---|---|---|---|---|---|---|
| F-06 00:36 ① `0AE21B33` | localDomain | .192／.481 | .310／1.329 | 11.488 | 7.89／189／47.17 | 16.238／37.733 | 25.2–61.6 | 7／3／6 |
| F-06 00:36 ② `179DD9D4` | localDomain | .249／.857 | .283／.742 | 1.042 | .26／6／7.26 | 6.077／20.573 | 47.1 | 6／3／5 |
| F-06 00:36 ③ `4EB6DF9E` | localDomain | .337／.801 | .251／.838 | 1.316 | .57／13／6.01 | 4.951／16.146 | 44.7 | 6／3／5 |
| F-06 02:05 ① `732496D9` | localDomain | .189／.486 | .248／1.112 | 16.759 | 6.51／156／82.63 | 21.863／40.570 | 29.1–57.4 | 9／3／8 |
| F-06 02:05 ② `7DF82429` | publicDomain | .403／.871 | .185／.942 | 1.684 | .42／10／8.42 | 6.193／13.682 | 44.9 | 6／3／5 |
| F-06 02:05 ③ `B0CC1124` | publicDomain | .380／.773 | .193／2.580 | 15.024 | 2.48／59／36.72 | 21.799／27.630 | 4.9–52.9 | 7／3／6 |
| M-01 ① `EF390F44` | localDomain | .192／.490 | .126／1.334 | 1.527 | .51／12／10.00 | 5.664／16.660 | 42.4 | 6／3／5 |
| M-01 ② `021B25B7` | localDomain | .356／.745 | .132／1.036 | .609 | .17／4／6.60 | 3.862／16.365 | U，首个完整窗在 t3 后 | 6／3／5 |
| M-01 ③ `A118D963` | localDomain | .378／.878 | .231／1.058 | 1.827 | .70／16／11.40 | 5.902／16.198 | 48.8 | 6／3／5 |

- 13 原画的 `probesize` 为 2 MiB，探测阶段 0.126–0.310 秒。首次响应均小于 0.88 秒。前三次极慢 F-06 读到断点前 2.48–7.89 媒体秒的关键帧后做精确前滚，首个视频包至接受帧耗去 11.5–16.8 秒。25.2–61.6 Mbps 等正文窗与解复用阻塞、远高于快轮的前滚包量共同解释首帧前超限。链路总上限、无线排队位置及同窗其他负载保持 U。
- 典型 Range 是片头、尾部索引、回读头段、断点前定位及连续原画片段。以 `0AE21B33` 为例，首个片头任务在收到约 3.37 MB 后有 `clientReadEnded`，随后发起取消，3 ms 后对应完成回调标记 cancelled，同窗还完成了约 9.5 KB 的尾端读。整份导出每个正式 trace 各见 4 个 cancelled 终态，iPad 也有同类先后次序。每个任务的取消和终态按传输 ID、上游任务序号配对，不能把两者相加，也不能将索引定位时正常取消一律归为重拉故障。
- 七个正式 trace 的上游记录为 `localDomain`。旧实现把启动缺水、0.5 秒门槛后的短回填和稳态预读整形都限于 `publicDomain`。例如 `0AE21B33` 活动时钟确认后立即升到 4 秒回填，约 1 秒后变成零水位。其余两个 `publicDomain` trace 均没有 `public_wifi_supply_stall` 事件。一个原画已先推进后再缺水，另一个普通停滞触发时水位约 0.25 秒且运行码率未知。旧早期判定需连续无推进、水位 ≤0.15 秒、有实际正文计数、停收 4 秒或低于轨道需求 6 秒。旧导出缺逐秒判定历史，无法按 trace 判定究竟是停收间断、门槛过低还是需求取空。45 秒冻结仅在请求弱链路候选后开始，没有证据表明冻结挡住上述首次候选。
- `bitrateFallback` 的 10 处是八条候选 t0 加上两条协商诊断，其中后两条都属于同一个 M-01 候选。正式六组 F-06 中，①两段与 02:05 ③记录 `sustainedRebuffering`，00:36 ②③记录 `depletingOriginalReserve`，02:05 ②无候选。M-01 仅 ②记录耗竭候选，warmup 在 manifest 阶段被取消。八次发起中仅一条可证实提交且为另一次附加播放的 `58A0AAB0→B36BE366`，约 27 秒才提交，提交时储备约 0.97 秒，活动时钟确实推进。正式九次均没有可证实的低档提交。与各自原画 t3 对比，四次候选在 t3 后 10.525／20.088／16.033／19.135 秒发起，两次在 t3 前 2.254／0.655 秒发起，但它们已分别消耗 19.608／21.144 秒。另两次属于造断点／附加窗。唯一已提交候选从自身 t0 到 HLS 首片正文约 12.776 秒，随后约 15.242 秒才完成活动时钟确认。
- 96 条 `stallActive=yes` 是采样行。95 条属于原画 trace，1 条属于上述已提交 HLS。旧流程在候选协商、完整 manifest 及预热期间仍让原画推进，旧 Range 与候选传输可同窗竞争。已提交低档的实际持续供给/编码码率，以及任何降档后仍用原画码率读包的说法，旧证据均不足。该启动导出未发现 `jellyfin_stall_reconnect_requested`，不能把本窗的取消归给按轨重开。代码上两个入口原来独立采样，现由带低档 loader 的命名 Wi-Fi 原画把自动恢复交给降档入口。
- 实施落点为 `PlaybackPlanningPolicy.swift` 的 `PlaybackEmptySupplyRecovery`、`PlaybackWeakRouteHold` 和 `conservativeWiFiRendition`，`GreenfieldVideoPlayerView.swift` 的两个自动入口及候选交接，`LaunchpadView.swift` 的原画回退协商。命名入口按实际供给判定，纳入 `localDomain`，IP 局域网不走此限流。冷起在低储备时可用原源元数据码率与有效正文窗口连续约 3 秒触发，逐次计数可用原先 4／6 秒的门槛。一次短停、定位重置和高水位会重置观测窗口。原画弱链路移交有 45 秒冻结；不具备降档能力的自动重开在同一页合并并设跨渲染器 45 秒退避，启动重开后 24 秒内不抢另一个自动替换。提交低档后继续禁自动升档和按轨重开。自动降档的初档上限为 12 Mbps，受实测容量 45% 和既有目标档双重约束，容量未知时最高 8 Mbps。
- `PlaybackKSOptionsPolicy.swift` 与 `GreenfieldKSPlayerRenderer.swift` 将首段准许储备设为约 2.5 秒、回读低水位 1.5 秒，先让精确前滚和解码达到起播水位，断点推进 2 秒后放开。短回填 0.75 秒持续到推进与常态储备同时具备。已形成有效储备后按已选轨需求安排预读间歇。低档 AVPlayer 稳态偏好 5 秒，实际按协商后的码流计量。前滚必需的关键帧及各轨、FFmpeg 探测和系统缓冲会影响实际读取字节；本轮没有人为限定绝对字节数或跳过所需关键帧。
- **Muse** 电视空闲时，13 F-06 00:36 与 02:05 各三次、M-01 三断点独占串行。每次 AX 与同启动内部 t4−t0 各 ≤8 秒，90 秒稳态媒体推进 ≥88 秒且无崩溃。F-06 deep85 轨道 x=130、w=584 实发 626.4，误差 ≤5 秒，检查 ±15。入口维持原域名与端口，单次正常受控鉴权窗，401／407／冷却立即停流。新门槛待真机，旧包 F 保留。

## P1-2 iPad M-01 局域网续播

| trace | t0→URL 就绪／引擎起点 | 开流／探测／轨道就绪 | 精确初始定位 | t0→首正文 | 引擎→视频包／接受／输出 | 输出→t3 | t3→t4 |
|---|---|---|---|---|---|---|---|
| `7433BD83` | .209／约 .508 | .199／.085／.041 | .551 | .565 | .950／1.352／1.379 | 约 .290 | 1.998 |
| `DE512D9B` | .163／约 .497 | .077／.173／.040 | .353 | .513 | .938／1.091／1.096 | 约 .235 | 1.998 |
| `0818270E` | .168／约 .394 | .099／.066／.009 | .554 | .412 | 1.054／1.282／1.305 | 约 .521 | 1.930 |
| `F80E9446` 附加 | .165／约 .394 | .069／.052／.005 | .439 | .407 | .648／.970／.997 | 约 .447 | 1.896 |

引擎起点由同一摘要的 uptime 减去开流、探测、就绪及就绪至时钟时间反推，故为约值。列中的绝对偏移和区间持续时间不可相加。四次首次可播比接受帧晚 0.102–0.346 秒，输出后仍约 0.24–0.52 秒才有正式活动时钟确认。旧 t3 轮询和 t4 使用同一时钟与推进判据。t4−t3 稳定接近实际 2 秒，主要可缩减段在 t3 以前。旧记录没有可信的冷／热缓存配对。

`PlaybackKSOptionsPolicy.usesLANResumeGate` 为 Wi-Fi 私有 IP、Jellyfin MKV 原画 Range 续播配置 0.25 秒的首次解码门槛。KSPlayer 的 `KSOptions.playable` 仍要求有效解码帧；普通 seek/refill 延用原门槛。已保留探测、精确向前解码和原初始定位。MKV seek 需要已识别轨和容器索引，本轮未并行操作同一个 FFmpeg 解复用上下文。`MEPlayerItem` 现在记录开流、探测、定位前后及最后一次接受前读包的 AVIO 字节，`GreenfieldKSPlayerRenderer` 记录引擎起点、各阶段绝对偏移与现有首包、输出和 clock 证据。AVIO 字节、压缩包字节与代理响应正文分别解释。精确定位时间及门槛收益待真机。

**Muse** iPad IP＋端口，上述三断点独占重复，AX 及内部各 ≤3.5 秒。分别登记冷／热缓存。deep50 实发 (410,1021)，三次误差 0，各 ≤1.3 秒，90 秒稳态无卡顿。沿用旧包 90 秒推进 92 秒与定位误差 0 的防退化基线。

## P1-3／P1-4 电视先降档与跨渲染器采样

- 已测 A 档 21.9 ms、0 转换、水位中位 11.47 秒。B 档 TV／13 ping 中位 433.2／603.6 ms，13 丢包 1.1%，111 秒推进 72 媒体秒。B 的 15 次转换跨约 35 秒，储备上限此前从 16 扩到 30／60 秒，随后才请求转码。C/D 的 22.2／19.2 ms 属降档后观察窗，旧包没有足以验收两档电视实际码率与水位的日志；短卡顿记 U。
- `PlaybackTVWeakLink` 在已推进后观测水位 ≤1.25 秒及实际不足的正文窗口，至少连续低储备观察 3 秒，有效供给不足累计 ≥1.5 秒，且缓冲转换累计 ≥2、处于缓冲的有效连续采样累计 ≥2.5 秒，或累计 buffering 达 7.5 秒时协商。健康储备连续 3 秒、定位、暂停和采样长间隙清空判断。TV Jellyfin 原画保留基础 16 秒上限和已形成储备后的整形，连续缺水时不扩抢 30／60 秒。每个条目只发一次弱链路协商，维持默认原画优先。请求上限仍 12 Mbps，实际流另取码率。13 侧复用 P1-1 机制。
- 直接重放 Muse 旧电视沙盒的数值样本到同一 Swift 判定，首个 buffering 前的 264 个样本零触发。旧 B 首次 buffering 后 3.002 秒触发，累计采样 buffering 2.501 秒，含初次进入在内排到第 3 次转换附近。此项验证触发边界；改变储备策略后真实网络反馈仍需新包。独立单测覆盖 A 水位、短抖动、采样中断、反复进入和持续 buffering。
- `TVUnifiedPlaybackControls` 使用同一个会话短 ID、递增路线代际与单调时间记录 KSPlayer 和 AVPlayer。前者采 selected-track demand、输入字节及储备，后者采 AVAccessLog 已报告的传输增量、声明码率、平均视频码率、实际 presentationSize、加载范围及等待转换。AVAccessLog 按系统刷新，单窗增量为 0 或未知时按原值登记，不能当成真实 TCP 正文停收。请求／协商／安装／观测到协商流／失败为独立事件，12 Mbps 请求值和实际码率分别记录。沙盒最多 480 行，普通样本约 2 秒一条，优先保留转换、协商和退出事件，无新监听端口。
- iOS `PlaybackDiagnostics`、`DiagnosticLogStore` 保留 AV 与 KS 缓冲转换、uptime 及候选准备/提交，导出保留原 schema。若原始正式续播尚未达到 t4，同条目降档后的活动时钟可携子渲染器 ID 完成原 t0 的 t3／t4。主动 seek 取消该续播关联。子 trace 自己也保留首段正文、活动时钟和续播达成。
- **Muse** 按同计时窗重跑 TV 单机 A、TV＋13 B、三机 C、TV＋13 定位 D，XCUITest 起播，无需实体遥控。每档 0.5 秒 ping、90 秒，与位置推进、截图耗时及哈希同窗。B 转换及降档前累计 buffering 明显低于旧值，约 10 秒内或第 3 次转换前发请求。A 复核没有误触发，并取原画码率。C/D 以路线事件、实际码率及储备标注原画或转码；证据抓不到记录具体工具返回。建议直接拉配对 App 数据容器中的 `Library/Caches/NastartPlaybackEvidence.log`，移动端同时导出同启动诊断和缓冲转换，不在设备间直接相减 uptime。配对分别保留单调时间和 wall-clock 锚点。

## P2 DSM 离线三态

`TVNASViews.swift` 的现有 DEBUG 离线根夹具新增仅 simulator 识别的 `--offline-tv-launchpad-dsm-expired`。该夹具用合成 `DSM-119` 进入正式仪表板的过期分支。在线用既有连通仪表板合成数据，未连接用既有空账号 `launchpad-root`。离线根注入独立状态和临时偏好域。UI 检查在线无动作、两个降级态各一个入口、未连接从服务器字段开始、过期预填场景从密码字段开始、OTP 折叠、Menu 返回原入口和再次下移到继续观看。另有 Jellyfin 快速连接及 Menu 返回。真实 DSM 过期仍为 U/BLOCKED，等自然出现，勿制造过期。

## 真机守门与登记

- 已测包 13 冷启证书为同类 2 组，132 次、4 日志行、0 未分类，iPad 为 0／0／0。Muse 重验同一原文件 SHA-256、schema=2、同 launchID 尾标、组行及 Range 覆盖 observed。保护鉴权预算任意半开五分钟失败 ≤2、跨重启冷却、命中零请求及四类提示。真实失败不注入。
- TV 复核默认字幕 `subtitle.16`、显式关闭同片记忆、换片不继承，Menu 在原画和转码均回 `tv.play`，teardown 有序；登录入口验证 DSM server/OTP 与 Jellyfin 快速连接。短卡顿证据不足时保留 U。
- F-10 SMB 与 DSM 各 8/8，85% 送 646，误差 ≤5 秒、上界 ≤8 秒；隐藏轨只唤 HUD、总长 AX 可读。13 WebDAV Wi-Fi 3/3，三入口 ±15，59 pt 首行、字幕末行无遮挡，面板竖拖音量稳定。M2TS 稳态 0 卡顿，ISO 二次 indexCacheHit=yes、Reader w0=0 且有 windowBytes。DSM 列举独立区分 JSON 引号路径、119、408、方括号真空。保留纯自动画质。
- iPhone 18 USB 九项、4G 原画直连和竞品保持 BLOCKED。13/iPad 原入口、Tailscale/NAS 设置不动，避开禁止样本。真机历史矩阵 §22 及之前照原样，Muse 在新节写新包证据。

## 离线验证及复跑

证据路径为 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-26-codex-resume-and-tv`。各 Xcode 日志第二行保留完整命令，复跑时给 `-resultBundlePath` 使用新路径。

| 工具或结果包 | 最终结果 |
|---|---|
| `ios13-final.log/.xcresult` | iPhone 13 模拟器单测 615 项、2 跳过、0 失败，UI 3/3。覆盖原画证书归并与导出、Range 终态、HLS、鉴权防退化、精确起点与 seek、时间轴、±15 和存储首行。 |
| `ipad.log/.xcresult` | iPad A16 模拟器 4 项单测、5 项 UI 通过。含精确 seek 帧、私有 IP 首次 gate、Range 覆盖、隐藏／未知时间轴及字幕选中和末行。 |
| `tvos-final.log/.xcresult` | TV 模拟器 33 项单测、9 项 UI 通过。含健康／短抖动与缺水夹具、Jellyfin 协商、默认和显式关闭字幕策略、真实合成媒体退出、DSM 三态及登录焦点。首轮过期测试把预填表单的焦点写成空表单的服务器字段，改按现有预填路径检查密码字段后复跑。 |
| `tv-supply-replay.log` | 从实际源码提取 Swift policy 直接回放脱敏电视样本。首个缓冲前 264 样本零触发，B 首个卡顿后 3.002 秒命中，累计有效 buffering 2.501 秒。 |
| `tvos-hls-fixture-final.log/.xcresult` | 回环合成 HLS 经正常 AVPlayer 连接、启动和转码证据路径，1/1。沙盒同代际见缓冲 1→0、350 kbps 声明码率、实际平均视频码率约 248 kbps、320×180、储备约 5.43 秒且时钟已推进。日志包含已传输 186,308 字节，两个样本间 AVAccessLog 没有继续增长时保留 0。验证的是采样与写盘，未接真实编码器。 |
| `networkmedia.log` | XCTest 480 项，6 跳过、0 失败，另 4 项 Swift Testing 通过。 |
| `ios-release.log`／`tvos-release-retry.log` | iOS/tvOS 通用无签名 Release 均通过，iOS SHA-256 前缀 `b965672c`，TV `d947cc14`。完整 UUID、时间和哈希见 `unsigned-release-artifacts.txt`。Release TV 二进制查无过期夹具参数。TV 首轮旧 DerivedData 的 FFmpeg 显式模块解析误入 Windows 头文件，切已验证的独立构建目录成功，SourcePackages 保留。 |
| 脱敏源与文档 | Mac 两份原字节哈希与 Muse 回执一致。阶段报告 48 项通过，文档链接检查、`git diff --check` 通过。 |

以下命令在工作区运行。完整定向 Xcode 选择器可从各日志取得。

```sh
evidence="$HOME/Library/Application Support/Nastart/DebugEvidence/2026-12-26-codex-resume-and-tv"
muse="$HOME/Library/Application Support/Nastart/DebugEvidence"
for log in ios13-final ipad tvos-final tvos-hls-build-final ios-release tvos-release-retry; do
  sed -n '2p' "$evidence/$log.log"
done
python3 "$evidence/summarize-resumes.py" "$muse/2026-12-26-multi-terminal-tv-reverify"
swift "$evidence/tv-supply-replay.swift" "$muse/2026-12-26-tv-fourtier/NastartPlaybackEvidence-fourtier.log"
swift test --package-path ios/Nastart/Packages/NetworkMedia --skip-update -j 4
PYTHONPATH=scripts python3 -m unittest discover -s scripts -p test_playback_phase_report.py
python3 scripts/check_documentation.py
git diff --check
```

合成 HLS 使用私有目录的 `hls-fixture/{master.m3u8,media.m3u8,segment-*.ts}` 与 `run-tv-hls-fixture-final.py`。合成视频为 20 秒、320×180、24 fps 测试图并带 AAC 静音。脚本在回环临时端口提供这些合成数据，测试结束后关闭。为复跑把脚本中的结果包名改成新名称，运行以下命令。实际产品诊断只有沙盒写盘和既有统一日志。

```sh
tv_products="$HOME/Library/Developer/Xcode/DerivedData/NastartTV-bwxeuboltzwurngdhttuhszukhdv/Build/Products"
python3 "$evidence/run-tv-hls-fixture-final.py" \
  "$tv_products/NastartTV_appletvsimulator27.2-arm64.xctestrun" \
  'platform=tvOS Simulator,id=03648080-C84B-4AC8-897D-6B31E47A6022'
```

## 可复制给 Muse

```text
在 /Users/lagransun/workspace/Nastart 的 HEAD 840cbbfa 当前 dirty 源码重签 iOS/tvOS，并按 docs/archive/handoffs/2026-12/CODEX-2026-12-26-RESUME-WEAK-LINK-EVIDENCE.md 验收。本轮双端无签名 Release、13 单测 615 项（2 跳过）和 UI 3 项、iPad 单测 4 项和 UI 5 项、TV 单测 33 项和 UI 9 项及独立 AV HLS 沙盒夹具均已验证。保留数据覆装，逐台 fresh 核设备身份和连接、源码／dirty 摘要、配置／构建时间、签名与描述文件、SHA-256／UUID 以及无测试参数冷启动。13 域名＋端口、iPad IP＋端口保持，不用 video/downloads/interesting。遇 401／407 或冷却立即停流。
电视空闲时分别独占串行测 13 F-06 00:36 与 02:05 每段三次、13 M-01 三断点及 iPad M-01 三断点。各记 AX 与内部 t4−t0（13 两列各 ≤8 秒、iPad 各 ≤3.5 秒），13 90 秒推进 ≥88 秒，iPad 90 秒无卡顿。带计划与实际断点、冷/热缓存、Range 响应和终态、首包/接受帧/输出/时钟及低档提交证据。验证 13 deep85 x=626.4 误差 ≤5 秒、iPad deep50 三次误差 0 各 ≤1.3 秒及 ±15。
另用 XCUITest 起播电视《碟中谍4》，按 A 单机、B 加 13、C 加 iPad、D 电视与 13 定位复测，每档 90 秒、0.5 秒 ping。A 需原画且无误降档。B 核转码请求前转换及累计 buffering 优于 15 次／约 35 秒。C/D 记录实际原画或转码，而非用截图体积推断。每档记电视／13 ping、位置推进、截图耗时哈希及 TV appDataContainer 中 Library/Caches/NastartPlaybackEvidence.log。移动端同时取缓冲转换及证书原导出，按同窗 wall-clock、uptime 锚点和短 trace 对拍。
按交接内守门复验 F-10、字幕关闭记忆和 Menu 焦点、登录呈现、证书原文件哈希及其他已 P 项。真实 DSM 过期等自然发生，18 等 USB，4G 原画及竞品继续 BLOCKED。失败或取不到数据时回传构建与设备归属、同窗 AX／Range／缓冲／协商事件、缺项及工具原返回。详证留本机私有区，矩阵 §22 以前保留，在新节登记复测。
```
