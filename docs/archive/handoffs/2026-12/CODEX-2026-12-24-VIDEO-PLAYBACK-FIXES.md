# 2026-12-24 视频播放修复交接

基于工作树 `840cbbfa` 及其未提交修改。Muse 现场基线为 iPhone 13 iOS 16.3.1 和 iPad iPadOS 27.2.1 的 `06c9b574`。矩阵旧基准 `38383764` 的构建产物缺失，同机 A/B 仍待取得可用产物。本批交付当前工作树源码，真机安装和复测由 Muse 接续。 [现场基线](MUSE-2026-12-24-VIDEO-PLAYBACK-FULL-VALIDATION.md) · [离线数据与构建身份](../../../testing/results/2026-12/2026-12-24-video-playback-offline.md)

## 各项修复与验收

| 项目 | 产品文件与实现 | 修复前复现和修复后离线证据 | 本批真机状态与同条件复测 |
| --- | --- | --- | --- |
| P0-1 WebDAV 401 | `WebDAVMediaResource.swift`、`NetworkLibraryPlaybackView.swift` 在播放器呈现前用同一连接池验证 1 字节带版本的 Range。终止 401 触发一次受控复核，连续 401 后冷却 15→30→60 秒，手动复试间隔至少 5 秒。进程内的键包含账号和密码版本。界面区分服务器 401、本地冷却和网络不可达，疑似来源封锁提示用户核实。播放器可取 Reader 的鉴权故障。KS 到应用本地 Range 桥走直接连接，避免系统 HTTP 代理误接管应用内请求。相关错误映射在 `Models.swift`、`NetworkMediaPlaybackSource.swift`、`WebDAVPlaybackSession.swift`、`DevicesView.swift`。 | 原版单次 401 未复核、旧键误拦 2 项失败。回环 HTTP 通过瞬态、持续、账号与密码隔离，首次及冷却提示均满足夹具内 2 秒断言，冷却命中零请求，手动频率与自动到期通过。 | 13 Wi-Fi `06c9b574` 为 0/3，历史 3/3。持续 401 的真机响应待测。解封后须 3/3、两样本首帧及深 Seek 出画，补 iPad 和蜂窝对照。WebDAV 与 DSM 共用来源封锁原因仍需服务端确认。 |
| P0-2 DSM 407 | `DSMClient.swift` 的登录闸门覆盖手动登录、自动恢复及 File Station 认证。已配置别名按同一 DSM 来源处理，持久化不透明标识和截止时间。冷却从 5 分钟逐次加倍，上限 30 分钟，手动复试间隔至少 60 秒。方括号首页最多 16 个兼容请求变体（2 版 × 4 组参数 × 2 种方法），每个 GET 最多同请求重试一次，计入重试后最多 24 个列表请求，另有最多两次 API 元数据读取。119/407 停止当前回退，408 可走兼容路径，最终 408 作为错误呈现。`AppStateStores.swift`、`LaunchpadConnectionViews.swift` 及 `NetworkErrorClassification.swift` 接入冷却原因与剩余时间。 | 原版模拟 407 后又发一笔登录，文件夹返回空态，权限失败跑满 16 个变体。修复后冷却期内三路合计 0 笔额外登录，独立实例重建闸门仍冷却，手动频率及到期通过。既有方括号 JSON 引号、GET 408→POST 成功、119/最终 408 透传通过。 | iPhone 13 dsmFile 封锁期 BLOCKED。解封后复测方括号列目录、M-07 起播和深 Seek，iPad 补成功对照。 |
| P1-1 Jellyfin 恢复 | `PlaybackKSOptionsPolicy.swift`、`GreenfieldKSPlayerRenderer.swift` 以 Jellyfin MKV/MP4 系列为范围。续播探测 2 MiB/1 秒，精确 seek 保留。续播与 Seek 门槛上限 0.5 秒，原生切音轨门槛上限 0.65 秒，仍校验切轨后的解码队列。稳态恢复规划缓冲，FFmpeg 的 `nobuffer` 继续关闭。`LaunchpadView.swift`、`DevicesView.swift`、`PlaybackPlanningPolicy.swift` 让完整 HLS VOD 清单交付时按 EXTINF 选择续播段，后台预热 1 字节，启动路径可以独立继续。 | 原版策略测试红在 5 MiB 和 1 秒门槛。修复后策略、原生 Seek/切轨、启动首字节和 HLS 首段回环覆盖。夹具 5.25 秒仅预热第二段，清单在片段响应被扣留时照常交付。 | iPad M-01 同口径当前包 8.4 秒续播、8.5 秒深 Seek、约 6.5 秒 ±15，Lenna 同轮为 5.5、4.4、5.3–5.4 秒。13 M-01 转码续播 10.8 秒、从头 <4.1 秒，M-02 切轨等待约 4–6 秒。新源码还未生成真机速度值，补同轮对照和 60 秒卡顿计数。 |
| P2-1 诊断 | `DevicesView.swift` 登记主动取消、真实失败及每个 Reader 窗口的 `windowBytes`、`w0`。已知客户端断开和随之退出的 URLSession 回调使用取消事件。纯消费者背压断开单列，导出按 trace 汇总 `windows`、`w0`。`PlaybackIOContext.swift`、`PlaybackSessionCoordinator.swift` 和 `PlaybackDiagnostics.swift` 区分跳过、取消、失败和确认物化。`DiagnosticLogStore.swift` 单独保留 DSM 407 与本机冷却，导出顶部也展示本次进程的 WebDAV 401 与冷却证据。`scripts/playback_phase_report.py` 识别取消事件及窗口字段。 | 原版导出关键事件滚出窗口、`w0` 缺字段、观测 IO 发出开始预加载信号。修复后诊断留存、空窗口字段、取消分类、只读观测无假预加载通过。 | 待 Muse 导出鉴权错误，以及切轨、深 Seek、退出后的取消事件、`w0` 计数和匹配 trace。 |
| P2-2 队列 ±15 | `LaunchpadView.swift`、`NowPlayingListView.swift` 把同一套 ±15 按钮放入文件夹运输控件，窄宽分两行。原 accessibility ID 和步长保留。 | 原版离线文件夹播放器缺少 ±15。模拟器可按，且队列按钮与前后跳热区不重叠，合成播放时间 00:12→00:27→00:12。设备文件详情返回及 WebDAV 海报墙和影片详情图补测通过。 | iPad dsmFile／WebDAV／SMB 三入口及 13 SMB／FTP 复测真实片源，检查两个方向出画、点击、双击和工具栏布局。 |
| P2-3 字幕层 | `LaunchpadView.swift` 以同坐标系实测的底栏高度加 8 pt 为字幕面板底部空间，列表可滚至末项。 | 原版末行可触控框越过时间轴顶沿。模拟器用 10 条字幕，以普通及辅助 XL 字号滚到末行、选中关闭、重开验证选择。 | 新源码待 iPad 横竖屏、大小字号复测，13 对照。 |

`resumeFirstFrameMs` 使用 `t3-t0` 的内部推进边界。`seekRecoveryMs` 和 `audioTrackRecoveryMs` 是引擎完成后时钟推进的耗时，`audioTrackRoutePreparationMs` 记录换流准备与提交。三项与实屏哈希轮询分别登记。

## 断点与宽回归发现

宽回归查到工作树已有的断点缓存可能把被拒绝的保存误记为读回成功。`LocalPlaybackResumeStore.swift` 在显式观察写入时重新读取 UserDefaults，保留普通保存的内存缓存。iPhone 与 iPad 的拒绝写入夹具回归通过。宽回归也在系统代理条件下重现 KS 到本地桥访问失败，按单个输入关闭回环 URL 的 FFmpeg HTTP 代理后，三项原画桥解码用例复跑通过。外部回源仍按已有代理策略处理。

离线验收主要用例位于 `WebDAVMediaHTTPTests.swift`、`NonPlaybackPolicyTests.swift`、`PlaybackNextCoreTests.swift`、`TaskNotificationTests.swift` 和 `OfflineMediaUITests.swift`。红测报告包括 401 复核、账号隔离、407 重复登录、文件夹空态与额外回退、续播探测和门槛、事件滚出、假预读、`w0` 缺失、队列 ±15 缺失和字幕末行越界。后续调试在实际窗口方向断言下发现 iPhone 离线夹具未开启播放方向控制，已让夹具采用正常播放方向激活流程。

## 不得回退核对

| 项 | 已独立核对的边界 | Muse 需补证 |
| --- | --- | --- |
| 1 纯自动画质 | 共用界面仍通过现有自动选流，改动集中在恢复缓冲、预热、播放传输与布局。 | 核对新包实际自动徽章、菜单与原画/转码路线。 |
| 2 M-07 M2TS | 快速探测仅用于 Jellyfin MKV/MP4 系列，TS/M2TS 的硬解保留及探测参数走既有路径。 | 31.61 GB M-07 同路径实际帧时间、掉帧、音轨及字幕。 |
| 3 4G 原画直连 | 仍走原路由选择。WebDAV 正常 206 校验和 Range 流式递增覆盖。 | 《功夫》原画续播 ≤7 秒，M-08 在 t7 出画并对照 4.6 MB/s。 |
| 4 WebDAV Wi-Fi 3/3 | 回环成功路径和错误判定分别覆盖。 | 13 Wi-Fi 解封后三次全部出画且深 Seek 恢复。 |
| 5 t0 断点 | 精确定位及 t0 上报链路保留，附加续播专用耗时。 | 《功夫》29:50 与 1449 ms 内部基线在同条件核对，并保存实际首画。 |
| 6 DSM 回退 | 方括号 JSON、119、GET/POST 408 回归覆盖。 | 13 解封后恢复目录/播放，iPad 方括号真实列表。 |
| 7 ±15 | 复用 ID `playback.seek.forward15`、`playback.seek.backward15`，模拟器断言两次精确步进。 | iPad 三文件入口、13 SMB/FTP、Jellyfin ±15 实际目标位置及出画。 |
| 8 BD ISO UDF | ISO 路线未纳入快速探测，索引和缓存代码沿用。 | M-05 需真机采集首次与复进缓存命中、实际出画和深 Seek。 |

## Muse 接续

在 `/Users/lagransun/workspace/Nastart` 用当前工作树构建。按每台设备重新记实际型号、系统、连接、源码身份、配置、构建时间与实际二进制 SHA-256，签名验证后保数据覆装，以普通启动完成安装身份确认。先验收封锁期的提示与冷却，解封后按上表完成 13 Wi-Fi WebDAV M-07/M-08 3/3 与 dsmFile 方括号及 M-07。避免通过反复真实登录制造 407。

再做 13/iPad 同文件、同起点、同路线、同网络和同轮竞品口径的首帧、±15、深 Seek、M-02 切轨与 60 秒稳态，随后测控制布局、字幕末行和八条防回退项。复查 13 蜂窝冷打开「存储与媒体」后 Jellyfin 行出现时的下方入口位移，沿用原 59 pt 失败窗口及详情页布局口径。记录截图哈希轮询间隔与实屏取证。蜂窝任务结束时停止测试流量并核对 Wi-Fi 恢复。失败或阻塞回传包哈希、设备与网络类别、样本、入口、同窗时间、实屏/录屏、脱敏诊断与请求计数。外部基准不足、未测和封锁项继续按矩阵独立登记。原始证据保存在本机私有区。 [全入口矩阵](../../../testing/VIDEO-PLAYBACK-FULL-ENTRY-COMPETITOR-MATRIX-2026-12.md)
