# 12 月 25 日播放接续 · 鉴权预算、定位坐标与同窗诊断

源码工作区为 `/Users/lagransun/workspace/Nastart`，基础版本 `840cbbfa`，含进场前未提交修改及本批源码。旧真机基线为 `3ae93140…` 与 `49d725bf…`。所有真机数字均出自 Muse 两轮报告的截图哈希／AX 轮询，报告耗时为上界。按各自断点和触点比较。此次只用模拟器、请求夹具和本机现有证据。 [12-25 报告及解封复测](MUSE-2026-12-25-LARGE-FILE-FOLLOWUP-REVERIFICATION.md) · [12-24 原修复复测](MUSE-2026-12-24-CODEX-FIXES-REVERIFICATION.md) · [12-24 大体积聚焦](MUSE-2026-12-24-LARGE-FILE-FOCUSED-VALIDATION.md)

## 本批逐项

| 优先级 | 根因、源码和离线取证 | 旧包真机观察与新包复测门槛 |
| --- | --- | --- |
| P0-1 鉴权 | 原 WebDAV 熔断在播放 Reader 内，键含来源与凭据、仅进程存活，首次拒绝还能复核。目录、NFO、封面、照片独立进入 HTTP 层。ServiceHealthProbe 的普通 HEAD 原不查共享冷却，AppDataStore 的健康探针失败表仅在内存，按 URL 去重。DSM 的旧共享键只含 DSM 已知来源、仅处理 API 407 且允许手动提前探针。Keychain 按既有服务来源读取，DSM File Station 与主会话保留各自代际。本批合并预算，沿用原有会话和路由隔离。夹具六次扫描＋六次播放原有 24 个 HTTP 请求，事后每路再发 2 个。新 `AuthenticationRequestBudget.swift` 上限为同时 2 个尚未确认鉴权结果的请求，首次终止拒绝后排队与后续请求归零，5/10/20/30 分钟封顶，持久化跨重启并纳入升级前活跃 DSM 407。客户端在任意半开 5 分钟窗最多 2 次已判定凭据失败，比 DSM 10 次门槛低 8 次。首次匿名 Basic/Digest 质询可接一次凭据，服务器拒绝凭据后不再确认。最多 2 个已发请求可能各有一轮匿名质询，夹具也检查总 HTTP 上界 4。DSM 400、407、账户保护和会话失效文案分开。源码含 `DSMClient.swift`、`AppStateStores.swift`、`ServiceHealthProbe.swift`、`WebDAV.swift`、`WebDAVMediaResource.swift`、`PhotoNetworkSourceHelper.swift`。 | 03:04 前五分钟具体路径和 NAS 计数对应仍 **BLOCKED**，旧包同窗 trace 缺失。13 解封后 WebDAV 3/3 为 1.42/1.24/3.67 秒，dsmFile 列目录 5.7 秒。新包仅进行一次受控正常窗，冷启动检查无异常横幅、dsmFile 列举、WebDAV 成功起播。使用正常已保存地址。出现拒绝立即保存证据并停止本窗。 |
| P1-1 dsmFile 标题段 | iPad 旧 AX 在两目标段采样中均无可见目标匹配，F-07 起止节点计数一致。AX 只覆盖采样时的界面，服务端全体条目与滚动实际达段待取证。保留原 File Station 回退顺序、119/408 语义及 50 页/25,000 项上限。`DSMClient.swift` 增加单次目录操作 ID、每次 GET（含重试）／POST 尝试数、已加载条目/总数/offset。API discovery 另计。 `DevicesView.swift` 原目录搜索兼容标点分隔，并在提交后只记录结果计数。混合目录夹具核两页、offset=2、两类条目、规范化标题匹配。 | 先在 iPad 电影目录使用原生搜索依序输入 CTRL、F-07 的已知中文或英文标题，提交搜索并按次序导出。再做 File Station／DS One 同目录只读数与类型对照。记录能否进入文件层并起播。F-03 真空、同级 40GB MKV 和 F-10 可达需保留。NAS 返回集目前 **BLOCKED**。 |
| P1-2 时间轴 | `LaunchpadView.swift` 原时间轴 AX 和命中框占全宽，换算却扣除左右各 8pt。按旧 iPad 410.0／645.9pt 反推宽约 674pt、总长 6643 秒，旧公式 50% 误差 0，85% 多提交约 56.54 秒。改 `VideoPlayerInteractionPolicy.swift` 及时间轴绘制，共用完整轨道宽度，tap/drag 都提交终点，保留 RTL、边界与 ±15。加触摸类型、轨道实宽与实际提交记录。内核时间戳和 M2TS 索引归因仍待同窗。SMB 旧触点是否进入 App 未知。 | iPad dsmFile F-10 50% 旧包 +3 秒×3、2.17–3.47 秒。85% +51 秒×3、2.56–4.18 秒。新包 50%／85% 各 3 次，tap、drag 分列，显示总长 1:50:43、误差 ≤5 秒、恢复 ≤8 秒。SMB 同口径且 tap 必须生效、误差 ≤5 秒。13 量级保持，字幕 ≤5 秒。 |
| P2-1 iPad M-01 | 未取得同窗原流或转码证据。保留缓冲策略。`GreenfieldKSPlayerRenderer.swift` 携带实际计划、seek gate、关联代际和有界的队列容量观测。App 记录的时钟与渲染证据各自显示。 | 旧包续播断点 00:01:08 约 2.0 秒，新断点 2.02 秒。deep50 为 3.79 秒落 1:54:10。新包同口径 deep50 三次均 ≤1.3 秒，逐次核实际回源与恢复组成。若路线不同，提供证据由用户决定门槛。续播 ≤3.5 秒、90 秒稳态 0。 |
| P2-2 13 F-06/F-01 | 暂无同窗供给、探测和章节证据，未调整播放门槛。与 P1-2 共用时间轴修正和 P2-3 同 trace 的起播／seek／Reader 信号。不能据 iPad 坐标夹具解释 13 F-06 的全部偏差。 | 旧包 F-06 续播 3.42/13.02/16.37 秒，deep85 目标 2:05:17，两轮均落 2:06:39。新包旧断点和新断点各 3 次、均 ≤8 秒，deep85 误差 ≤5 秒并对照章节表。旧包 F-01 新断点续播 2.98 秒，60 秒内卡顿 1 次 5.4 秒。新包同窗稳态卡顿 0。 |
| P2-3 诊断出口 | `MineView.swift` 的「我的 → 诊断日志 → 导出」保存 UTF-8 文本到系统文件选择器，默认本次启动，另可选择全部。 `DiagnosticLogStore.swift` 输出启动告警及证书计数、按播放 trace 计数、独立鉴权事件、取消/失败、Reader 窗口及 w0。 `PlaybackDiagnostics.swift`、`GreenfieldKSPlayerRenderer.swift`、`ISOPlaybackAdapter.swift` 保留 route/playMethod、恢复点、队列证据与 indexCacheHit。应用诊断遮蔽地址／凭据／文件路径字段。 | 首次冷启动后操作一轮再保存文件到本机，通过文件提供器取回，核字段和证书同类 ≤2 条。无事件的字段按样本适用性记 U／N/A，原画直接以实际响应路线及同 trace 对照。旧包 WDA 剪贴板返回 404，旧批字段仍 **BLOCKED**。 |
| P2-4 布局与手势 | 存储页已保存 Jellyfin 行需可用服务清单、匹配登录与可创建的原生目的页，清单代际未就绪会退出候选集。 `LibraryViews.swift` 在未生成该行时提供原有影音媒体库入口，显示清单状态，置于稳定文件／已保存媒体行下方。离线运行首行布局、长字号、字幕末行、手势限幅与队列步骤。 | 13 上包首行 y=126、h=59，三次位移 0，Jellyfin 第一次出现、后两次及约 95 秒未见。新包核连续三次冷启、横屏和大字号。13 竖屏字幕可见可滚、iPad 竖/横末行留隙分别至少 50/42pt。关闭面板测试右三分之一中部与边区，以用户音量为基线、每次 ≤10 个百分点，测后恢复回读。13 SMB/FTP 队列 ±15 补真机。 |

说明：网络无响应而服务端结果未知、其他客户端流量以及 NAS 对匿名挑战的计数规则须由对应现场证据确认。未构造真实 NAS 鉴权失败。未使用禁区视频。诊断中的引擎时钟、缓冲 gate 和队列都是独立取证，真机呈现仍按截图哈希／AX 口径测量。

## 离线复现与回归

- WebDAV 的原路径夹具复现 24 次 HTTP 请求及冷却后继续发包。修复后并发扫描与读取夹具断言有凭据失败最多 2 次、HTTP 总量最多 4 次、终止拒绝后新增 0。NetworkMedia 全量执行 480 项，474 通过、6 跳过、0 失败。
- 时间轴用同一触点比例夹具复现旧公式 50% 误差 0、85% 误差 56.54 秒，完整宽度映射后两处均为 0。iPhone 13 模拟器四项 UI 通过，核 tap/drag、目录首页首行、大字号字幕及队列 ±15。iPad 首轮三项相同 UI 通过。字幕末行一次选中失败，失败快照中横屏末行底缘 605pt、时间轴顶部 647pt，间隙 42pt，合成 tap 后选中状态未变，失败保留。复跑用 ScrollView 实际可见区域计算点击点，保留点选后关闭和重新打开选中校验。iPad 字幕两项复跑 2/2 通过，包含横竖屏和大字号。
- 签名模拟器的 DSM／目录策略套件 217 项含 1 跳过，证书 4/4、起播恢复 4/4、队列 22/22 通过。跨扫描／预检的合成 401 持久化后，冷启动 DSM restore 发出 0 次登录。407 冷却跨重启、手动按钮与健康检查均验证零请求并保持文案分类。最终 iOS 定向单测合计 817 项，814 通过、3 跳过、0 失败。无签名首轮暴露钥匙串缺权限、夹具共用持久状态及导出和导航的兼容回归。已改用 ad hoc 签名模拟器与隔离夹具，并保留原有通用数据导出的端口显示规则和内联导航样式。
- Xcode 27.2 (27B52)，离线使用合成样本、回环 HTTP 和 URLProtocol。详细日志与 xcresult 位于本机证据目录 `2026-12-25-codex-playback-optimization`。文档链接检查与 `git diff --check` 通过。
- iOS、tvOS 通用 arm64 无签名 Release 编译均通过。iOS 本机产物相对 DerivedData 路径 `Nastart-iOS-Install/Build/Products/Release-iphoneos/Nastart.app/Nastart`，10:07:37 +0800，112,782,864 字节，SHA-256 `d3b7c194e7f414c086e749f6ab251af6a73505c33de195b8a6c49154cfd72cff`，UUID `81D36869-82DF-3CB6-9365-AA643F654AA4`。tvOS 产物相对路径 `NastartTV-Install/Build/Products/Release-appletvos/NastartTV.app/NastartTV`，10:00:28 +0800，42,364,440 字节，SHA-256 `d1075dcdc13bcc5394de6531cdfc850ad97e2f36dc380856de3f627940689b07`。签装使用 Muse 新构建独立验签和实装回执。

## 不得回退清单

以下均以新签名包复验，旧包结果保留其原归属。

| 项目 | 复核 |
| --- | --- |
| 1 自动画质 | 用户菜单继续纯自动，12-25 未见选择器。新包核菜单及实际自动路线。 |
| 2 M-07 31.61GB M2TS | 两轮稳态卡顿 0，新包核实际画面、90 秒稳态及 seek。 |
| 3 4G 原画直连 | 两轮 **BLOCKED**，另开已授权窗口后以实际请求及同窗证据验收。 |
| 4 13 WebDAV Wi-Fi 3/3 | 解封后首帧 1.42/1.24/3.67 秒，稳态 40 秒 0。新包仅正常鉴权，另复核三次起播。 |
| 5 t0 断点 | 《功夫》29:27 历史内部 2414 ms。12-25 00:30:14 续播 3.01 秒落 0:30:16。分别保留内外口径。 |
| 6 DSM 列举 | JSON 引号、119/408、空文件夹提示与可重试失败分别核对，验证 F-03 同级文件及 F-10。 |
| 7 seek 标识与队列 | 保留 `playback.seek.forward15`／`backward15`，复验 Jellyfin/WebDAV/SMB 及文件夹模式，补 13 SMB/FTP。 |
| 8 BD ISO | 13 旧复进 3.62 秒，历史 cache hit。iPad 旧首次未命中、重建 954 ms。新包第二次核 `indexCacheHit=yes`。 |
| F-06 / M-01 / F-01 | F-06 两机各两轮完整序列无退出、90 秒卡顿 0。13 M-01 三断点 03:19:01、01:59:10、02:07:12 续播 3.14/3.07/2.94 秒、80 秒卡顿 0。iPad 续播 ≤3.5 秒。13 F-01 从头 6.67/6.63/7.14 秒均 ≤10 秒。 |
| F-02 与 M-02 | PGS 约 0.97–1.10 秒，无黑屏退出。iPad M-02 切轨零缓冲。 |
| 59pt、字幕、音量 | 首行位移 0。13 横屏小幅竖拖滚列表且不 seek。iPad 50/42pt 间隙。音量面板开时不变，面板关闭按手势区和 ≤10 个百分点核验。 |
| 鉴权与诊断 | 测冷却结束前零请求、重启持久化、分类文案、Reader w0 全 0、windowBytes 可读、取消与失败分开。故障注入只在夹具。 |
| 竞品和 iPhone 18 | 竞品聚焦轮配对自动化 **BLOCKED**，13 Lenna F-01 的 1.57 秒仅为指示值。18 在 `49d725bf…` 已装未验，九项继续等待 USB 窗口。 |

## Muse 可复制指令

```text
工作区 /Users/lagransun/workspace/Nastart。以当前工作树包含未提交源码构建，交接 docs/archive/handoffs/2026-12/CODEX-2026-12-25-PLAYBACK-AUTH-SEEK-EVIDENCE.md。该文档列有本批离线验证与所有门槛。逐台 fresh 核 13/iPad 的设备、构建配置/时间/路径、二进制 SHA-256 和 codesign strict，保数据覆装并记录正常无参数启动。iPhone 18 只在已授权 USB 窗口接续。保持 13 域名+端口和 iPad IP+端口，不更改 NAS、账号或 Tailscale。禁止使用 video/downloads/interesting。
先做 iPhone 13 唯一一次 P0 正常受控窗，无异常横幅、dsmFile 列举、WebDAV 起播。出现 401/407 或冷却则立即停止本窗，保全脱敏文件与时间，绝不注入鉴权失败或为复现连续登录。再核正常 Wi-Fi WebDAV 3/3。
iPad 先对 CTRL/F-07 提交本地目录搜索，配对独立只读列举和 counts/offset/请求数，验证 F-03 真空及 F-10 同级。按表完成 iPad F-10 50/85% 各三次，DSM 与 SMB 的 tap/drag 分列，及 iPad M-01、13 F-06/F-01 和不得回退表。截图哈希/AX 轮询沿用既有边界，记录触点、宽度、总长、提交目标、落点、恢复以及完整稳态卡顿观察。断点不同分列。
「我的 → 诊断日志」选择「本次启动」，点导出保存 txt，通过文件提供器转存本机。失败请回传脱敏包身份、设备/样本/入口、断点、同窗截图/AX/哈希轮询与诊断文件或导出失败页，标出 trace、route/playMethod、buffer gate、Range 偏移、水位、首帧/恢复、w0/windowBytes、鉴权路径和失败数。诊断暂缺、4G、竞品和 18 按实际维持 BLOCKED，不用旧包数据填新包。
```
