# Nastart 视频播放全维度校验报告（2026-12-24）

> 子任务 G 文档产出：汇总 2026-12-24 各子任务真机实测与代码侦察，登记矩阵结果并产出 Codex 修复指令。本文件只记录，不改代码。
> 矩阵登记：`docs/testing/VIDEO-PLAYBACK-FULL-ENTRY-COMPETITOR-MATRIX-2026-12.md` §7。
> 脱敏：不含域名、IP、凭据、`sid`、完整 URL；入口只写「域名+端口 / IP+端口」。数值只用本轮实测；测不到记 `U`，条件未备记 `BLOCKED`，竞品不支持记 `N/A`。

## 1. 结论先行

用户判断「近几轮调试优化后视频表现反倒不如之前」**部分证实**：

- **证实变差**：iPhone 13 Wi-Fi 下 WebDAV 与 dsmFile 不可用（WebDAV 0/3 起播、历史 3/3；dsmFile DSM IP 封锁 login 407），且客户端熔断/冷却设计把真实原因掩盖成 30s 空转与反复登录风险；Jellyfin 续播与 Seek 恢复系统性慢于竞品（iPad 续播首帧 8.4s vs Lenna 5.5s、DS One 4.6s；深 Seek 8.5s vs Lenna 4.4s）。
- **持平/改善**：SMB、FTP、Jellyfin 从头起播；断点精确落点；外部打开列表 ≤1.16s；字幕/音轨连切无卡死；蜂窝 Jellyfin 与 WebDAV 可用；13+iPad 双流并发无系统性退化。
- **未判定**：Apple TV 全部（熄屏无遥控）、弱蜂窝、iPhone 18（unavailable）、PiP 系统窗操作与 2x 倍速（待手指）、AirPlay 直投（路线不支持）、声音听感（全程 `U`）。

Layer 1 门槛**未通过**（L1-P0-01 为 `F`，另有多项 `BLOCKED`/`U`）；本轮其余维度为探索性全维度校验，不构成 Layer 2 通过结论。

## 2. 方法与基准限制

- **实测包**：当前已装包 `06c9b574`。矩阵基准包 `38383764` 无本地产物可供同机 A/B 降级重装，故本轮为**当前包绝对值 + 历史记录对照**，非严格同条件 A/B；条件不同处注明，不拼比。矩阵基准是否切换至 `06c9b574` 待用户定夺（§9）。
- **计时口径**：iPhone 13 为 AX 轮询 + 截图时间戳 + 诊断 `t3-t0`（轮询含约 1–2.5s 开销，墙钟值含点按耗时处已注明量级）；iPad 为截图哈希轮询，**实际恢复 ≤ 报告值**；并发为 AX 轮询 `pos` 首推进，实际首帧 ≤ 报告值；竞品精确首帧测不到时如实记测不到，不估算。
- **竞品口径**：同机、同网、同片源并列；竞品未配置记 `BLOCKED`、不支持记 `N/A`；DS One 在 13 上为 Emby 等价入口（非 Jellyfin 同入口），吞吐只作量级参考。听感无采集证据一律 `U`，不以菜单选中态代替实声。
- **红线执行**：未使用 `video/downloads/interesting` 样本；蜂窝测后 Wi-Fi 恢复双确认；DSM 已知封锁不重试登录以免加重封锁；TV 熄屏不强行唤醒。

## 3. 环境

| 项 | 实测 |
| --- | --- |
| iPhone 13 | iOS 16.3.1，WDA 8168，入口域名+端口，当前包 `06c9b574` |
| iPad | iPadOS 27.2.1，入口 IP+端口，Wi-Fi WDA，当前包 `06c9b574` |
| Apple TV | tvOS 27.2，熄屏、无实体遥控在本轮可用；Lenna 1.0.17 与 DS One 2.4 (6) 已装；描述文件 2026-12-26 09:58 到期 |
| iPhone 18 | unavailable，本轮未测 |
| NAS Agent | 掉线：8787 连接拒绝、8788 返回 502；相关项 `BLOCKED` |
| 竞品版本 | Lenna 1.0.17；DS One：13 为 2.4.7、iPad 为 2.4.8、TV 为 2.4 (6) |

样本编号沿用矩阵 §1：M-01《指环王1》128.8GB、M-02《碟中谍5》55.09GB、M-07《杀死比尔》31.61GB M2TS、M-08《百变星君》5.63GB、M-09《玻璃樽》6.26GB、M-10《功夫》。

## 4. 逐项数值

### 4.1 iPhone 13 Wi-Fi（Nastart）

| 入口/样本 | 首帧/起播 | Seek/操作 | 判定 |
| --- | --- | --- | --- |
| WebDAV M-07 续播/从头 | 均 30s 无法播放、0KB/s（历史 3/3 起播） | 起播失败未执行 | **F** |
| WebDAV M-08 从头 | 30s 无法播放、0KB/s | — | **F**（入口级） |
| WebDAV M-01 | 样本不在库 | — | BLOCKED |
| SMB M-07 | 首帧约 7.5s 墙钟、7.8MB/s | 取消后重开正常；±15、拖 70% 恢复 | P |
| SMB M-01 | 样本不在库 | — | BLOCKED |
| dsmFile 全部 | DSM IP 封锁、login 407 | — | BLOCKED（同机 DS One 的 DSM 可用） |
| Jellyfin M-02 续播 39:30 | 首帧约 12s | 切音轨缓冲约 4–6s 再缓冲后恢复 | P（切轨再缓冲偏长） |
| Jellyfin M-10《功夫》断点 29:50 | 冷启动续播精确落点，`t3-t0=1449ms` | — | P |
| FTP M-09《玻璃樽》 | 首帧 3.3s、9.5MB/s | ±15、拖 50% 即时恢复 | P |
| Jellyfin M-01 续播/从头 | 续播 10.8s（转码）/ 从头 <4.1s | 拖 70% 约 2 轮询恢复 | P（续播慢） |

### 4.2 iPad Wi-Fi（Nastart，截图哈希轮询，实际 ≤ 报告值）

| 入口/样本 | 首帧 | ±15 / 深 Seek | 卡顿/备注 | 判定 |
| --- | --- | --- | --- | --- |
| Jellyfin M-01 从头/续播 | 11.2s / 8.4s | 6.6s / 6.5s；深 Seek 8.5s | 60s 卡顿 0 | P（慢于竞品） |
| dsmFile M-07 | 8.6s | 深 Seek 5.7s；无 ±15 按钮 | 1 次约 5s 卡顿；方括号列目录正常 | P（部分，见诊断） |
| WebDAV M-07 | 8.5s，再进 4.4s | 深 Seek 5.2s | 60s 卡顿 0 | P |
| SMB M-07 | 5.8s | 深 Seek 5.5s | 60s 卡顿 0 | P |
| FTP M-08 | 4.5s | 深 Seek 6.0s | — | P |

iPad 诊断（dsmFile M-07）：`hwFramesActive=true`、`hwDeviceActive=false`、`seekRecovery=2061ms`、`audioVideoSyncDiff` max 0.441、`stallCount=1`。帧级硬解有证据，但 `hwDeviceActive=false` 与之并存，字段语义待实现方解释（Codex 指令 P2-1 一并核对）。

iPad 功能：PiP 弹出正常（当时字幕关）；PiP 系统窗 WDA 点按未生效，暂停/展开 `U` 待手指。倍速 1.5x/2x 各 30s 卡顿 0，声音 `U`。字幕弹层竖屏末行被时间轴遮挡（**F**）。

### 4.3 iPhone 13 功能（Wi-Fi）

| 项 | 结果 | 判定 |
| --- | --- | --- |
| 外部打开列表 | ≤1.16s 出现 | P |
| 字幕连切 5 次 / 音轨连切 4 次 | 无卡死 | P |
| 倍速 1.25x / 1.5x | 比率准 | P |
| 倍速 2x | 比率不准，WDA 点按可能未生效 | F/U 待手指 |
| 手势快进快退 / 音量 | 正常 | P |
| 手势亮度 | 无 HUD/AX 值 | U |
| PiP 弹出 / 恢复 | 弹出 ≤1s、恢复正常 | P；暂停/字幕 U |
| AirPlay 直投 | 路线不支持 | BLOCKED |
| 59pt / 详情布局 | 目检无重叠截断 | P |
| 缓冲文案 | 「已缓冲」可见；《功夫》直连、M-01 转码准备文案可见 | P |

### 4.4 iPhone 13 蜂窝（满格，测后 Wi-Fi 恢复双确认）

| 项 | 结果 | 判定 |
| --- | --- | --- |
| Jellyfin《功夫》续播 | 首帧 ≤7s，±15 即时，深 Seek 正常，60s 无卡顿 | P |
| WebDAV M-08 从头 | t7 出画、4.6MB/s | P |
| SMB / FTP | 内网源 | N/A |
| dsmFile | 已知封锁未试 | BLOCKED |
| 弱蜂窝 | 无法人为制造 | BLOCKED |

蜂窝 WebDAV 可用而 Wi-Fi 失败、iPad（IP+端口）WebDAV 正常、13（域名+端口）dsmFile 407 封锁而同机 DS One 的 DSM 可用——三组对照共同支持**来源封锁**假设：失败与 13 当前来源路径绑定，非样本或入口整体故障。封锁名单核对在用户侧（§9）。

### 4.5 并发（iPhone 13 + iPad）

双流无系统性退化，iPad 不受影响；13 Jellyfin 冻结单机即有，非并发引入；13 SMB 并发起播重置、首推进 12.33s，单机复测 7.44s 未复现（n=1 对 n=1，记可能方差，不下并发退化结论）。

### 4.6 Apple TV

竞品已装（Lenna 1.0.17、DS One 2.4 (6)）；熄屏截图失败；启动、页内导航、方括号列目录（杀死比尔 BDMV 进 STREAM、碟中谍3 空文件夹空态）、竞品播放全部 **BLOCKED**，待遥控窗口：清单约 38 分钟、核心（唤醒截图、启动、方括号、空态、Jellyfin 播放）约 20 分钟；描述文件 2026-12-26 09:58 到期，窗口宜在此前或续签后。

## 5. 竞品差距

iPad Jellyfin M-01（同机同网同片，截图哈希轮询同口径，实际 ≤ 报告值）：

| 指标 | Nastart | Lenna 1.0.17 | DS One 2.4.8 |
| --- | --- | --- | --- |
| 续播首帧 | 8.4s | 5.5s | 4.6s |
| ±15 恢复 | 6.6s / 6.5s | 5.4s / 5.3s | U |
| 深 Seek 恢复 | 8.5s | 4.4s | U（原已在约 50% 处，不作同条件比） |
| 60s 卡顿 | 0 | 0 | 0 |

iPhone 13 Wi-Fi：Lenna Jellyfin M-01 6.3MB/s、精确首帧测不到，WebDAV/SMB 未配置 BLOCKED、FTP N/A；DS One 2.4.7 Emby 等价 M-01 11.0MB/s、M-02 10.8MB/s（非同入口，量级参考），dsmFile 等价 M-07 疑短片不作同片对照，WebDAV/SMB/FTP N/A；iPad Lenna WebDAV/SMB/FTP 未配置 BLOCKED，DS One dsmFile 等价卡片无响应 BLOCKED。

差距定性：Nastart 稳态供给不输竞品（卡顿同为 0），差距集中在**续播起播与定位恢复**；WebDAV/dsmFile 在 13 Wi-Fi 的不可用无竞品同入口对照（竞品未配置/N/A），但 iPad 同入口正常、蜂窝正常，指向来源封锁 + 客户端掩盖，而非协议实现整体失效。

## 6. 回归判定

| 类别 | 项 |
| --- | --- |
| 证实变差 | 13 Wi-Fi WebDAV 不可用（0/3，历史 3/3）；13 dsmFile 不可用（407 封锁）；熔断/冷却掩盖真实原因（30s 空转、冷却可绕过）；Jellyfin 续播/Seek 慢于竞品 |
| 持平/改善 | SMB M-07（约 7.5s 墙钟，与历史同量级）、FTP M-09（3.3s）、Jellyfin 从头（<4.1s）、断点精确落点（`t3-t0=1449ms`）、外部打开列表（≤1.16s）、字幕/音轨连切、蜂窝 Jellyfin/WebDAV、双机并发、iPad 五入口起播 |
| 未判定 | TV 全部、弱蜂窝、iPhone 18、PiP 系统窗与 2x（待手指）、AirPlay 直投（路线不支持）、听感（U）、L1-P1-01/P1-02 按样本蜂窝长稳态（U） |

不得回退项本轮核对：纯自动画质保持（未见手动清晰度入口）；M-07 掉帧修复在 SMB/iPad 路径出画正常、WebDAV 路径因封锁无法核对；4G 原画直连保持（蜂窝《功夫》直连、WebDAV 出画）；WebDAV 连续起播**本轮失败**（封锁期，待解封后复验 3/3）；t0 断点精确；DSM 回退链 iPad 方括号正常、13 封锁测不到；`playback.seek.forward15/backward15` 标识存在且触发正常；BD ISO UDF 缓存路径本轮未覆盖（U，不冒充通过）。

## 7. 根因（代码侦察结论）

1. **P0 WebDAV 熔断掩盖**：单次 401 触发 60s 熔断，纯内存不持久化，熔断键不含账号；本地 401 致播放器空转 30s。持续失败推断上游持续 401、与 DSM 407 同源，蜂窝可用佐证。符号：`WebDAVMediaResource.swift` 的 `WebDAVAuthCircuitBreaker`。
2. **P0/P1 DSM 冷却可绕过**：冷却只查前台路径，`restoreDSMConnection` 绕过且清记录，纯内存；文件夹链方括号最坏约 16 次请求。符号：`AppStateStores.swift` 的 `restoreDSMConnection(using:)`、`DSMClient.swift` 407 处理。
3. **P1 Jellyfin 续播/Seek 慢**：续播精确 seek + `probesize=5MiB`、`nobuffer=false`；稳态 `preferredForwardBufferDuration` 4s gate seek playable；转码续播无首段预热。符号：`PlaybackKSOptionsPolicy.swift`、`GreenfieldKSPlayerRenderer.swift`。
4. **P2 诊断噪音**：合并发送 ≤25ms 非慢因（已排除）；`-999/clientFailed` 与 preload 假信号污染诊断，关键鉴权事件可被滚出窗口；`windowBytes/w0` 字段本轮未见。
5. **P2 队列模式控件互斥**：文件夹/队列模式无 ±15。符号：`LaunchpadView.swift` 的 `playbackControls`、`NowPlayingListView.swift` 的 `FolderTransportRow`。
6. **P2 字幕弹层遮挡**：iPad 竖屏字幕弹层末行被时间轴遮挡。

## 8. BLOCKED / U 清单与断点副作用

BLOCKED：13 dsmFile 全部（DSM 封锁）；WebDAV M-01、SMB M-01 样本不在库；Lenna WebDAV/SMB（13/iPad）未配置；DS One iPad dsmFile 等价卡片无响应；AirPlay 直投路线不支持；弱蜂窝；dsmFile 蜂窝（封锁未试）；TV 启动/页内/方括号/竞品播放（熄屏无遥控）；NAS Agent 相关项（掉线）；iPhone 18（unavailable）。

U：听感全程；PiP 系统窗暂停/展开与 PiP 字幕（待手指）；2x 倍速（F/U 待手指）；亮度手势；L1-P1-01/P1-02 按样本蜂窝长稳态；BD ISO UDF 缓存路径本轮未覆盖；竞品多项精确首帧测不到。

断点推进（未恢复，如实登记）：《功夫》→00:29:27；M-01→13 缓存 01:09:56 / iPad 01:06:31；M-02 约 43:13+；M-08 约 01:09；《玻璃樽》约 60min；SMB M-07 约 00:03:13+。iPad 字幕轨与方向锁定未确认恢复；音量 3%（原 5%）。恢复与否由用户决定，助手不擅自改断点。

证据路径：Mac `~/Library/Application Support/Nastart/DebugEvidence/2026-12-24-video-validation/` 下 `iphone13/`（417 项）、`ipad/`（337 项）、`appletv/`（README）、`iphone13-functional/`（331 项）、`concurrent/`，各含 README。

## 9. 待用户事项

1. **DSM 解封**：在 DSM 核对封锁名单（自动封锁/允许名单），确认 13 当前来源是否被封；解封后通知复验 WebDAV 3/3 起播与 dsmFile 列目录/起播。在此之前不要反复点 dsmFile 登录，以免延长封锁。
2. **TV 遥控窗口**：约 38 分钟清单（核心约 20 分钟），宜在 2026-12-26 09:58 描述文件到期前或续签后；需实体遥控并指定中性样本。
3. **弱蜂窝**：需弱信号环境（或限速条件）再测，本轮满格结果不代表弱网。
4. **手指复核**：PiP 系统窗暂停/展开与字幕、2x 倍速是否生效（WDA 点按未生效/比率不准）。
5. **矩阵基准切换定夺**：基准 `38383764`（无本地产物、无法 A/B）是否切换至现装 `06c9b574`；切换后 Layer 1 需按新基准重跑判定。
6. **续签源码口径**：2026-12-25 续签用现装源码还是回退基准；若回退将失去 12-22 四轮修复，须明确拍板。
7. **断点/设置恢复**：§8 断点推进与 iPad 字幕轨/方向锁定、音量 3% 是否需要恢复。

## 10. Codex 指令（可直接转发）

```text
【Nastart 视频播放修复指令 · 2026-12-24 全维度校验产出】
背景：2026-12-24 真机校验（当前包 06c9b574，iPhone 13 iOS 16.3.1 / iPad iPadOS 27.2.1；矩阵基准 38383764 无本地产物，未做同机 A/B）。完整报告见 docs/archive/handoffs/2026-12/MUSE-2026-12-24-VIDEO-PLAYBACK-FULL-VALIDATION.md，矩阵登记见 docs/testing/VIDEO-PLAYBACK-FULL-ENTRY-COMPETITOR-MATRIX-2026-12.md §7。按下列 P0→P1→P2 顺序修复；每条先写失败单测/复现再改，改后跑相关单测并报告。严禁 git reset/clean/revert/commit/push/stash，保留全部未提交修改；不输真实凭据、不写域名/IP/sid 进代码与日志。

【不得回退清单（全部条目共同约束）】
1. 纯自动画质模式：不新增手动清晰度切换入口。
2. M-07《杀死比尔》31.61GB M2TS 掉帧修复不回退。
3. 4G 原画直连不回退（蜂窝 Jellyfin《功夫》续播首帧 ≤7s、WebDAV M-08 t7 出画 4.6MB/s 为本轮基线）。
4. WebDAV Wi-Fi 连续起播能力（历史 3/3 起播）须恢复，不得以熔断掩盖失败冒充修复。
5. t0 断点上报：冷启动续播精确落点（本轮《功夫》29:50 落点、t3-t0=1449ms）不回退。
6. DSM 列目录回退链（JSON 引号路径恢复、119/408 不静默变空）不回退；iPad 方括号列目录本轮正常。
7. seek 标识 playback.seek.forward15 / backward15 保持可定位、触发准确。
8. Jellyfin BD ISO UDF 缓存命中路径不回退。

【P0-1 WebDAV 鉴权熔断掩盖真实失败，播放器空转 30s】
现象：iPhone 13 Wi-Fi（域名+端口）WebDAV M-07 续播/从头、M-08 从头均 30s「无法播放」、0KB/s（0/3，历史 3/3 起播）；同一入口蜂窝下 M-08 t7 出画、4.6MB/s；iPad（IP+端口）WebDAV M-07 首帧 8.5s/再进 4.4s 正常。持续失败推断为上游持续 401，与 DSM 407 封锁同源（来源封锁），蜂窝可用为佐证；但客户端把真实原因掩盖成 30s 空转，用户无从判断是封锁、凭据还是网络。
复现：构造 WebDAV 端点持续返回 401（或本地熔断已触发）后点播任意 WebDAV 样本，观察起播等待与报错文案；再切换账号/连接重试，观察是否仍被旧熔断拦截。
根因（代码侦察）：单次 401 即触发 60s 熔断；熔断状态纯内存、不持久化；熔断键不含账号（换账号/改密码后仍被旧状态拦截）；本地熔断命中时仍以 401 抛给播放器，播放器空转约 30s 才报无法播放。
文件/符号：ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/WebDAVMediaResource.swift 的 WebDAVAuthCircuitBreaker（shared、defaultCooldownSeconds=60、recordUnauthorized、scopeKey(for:) 及调用处 isBlocked/clear）；Models.swift 的 401 错误文案。
要求：(a) 熔断键必须包含账号维度（同一端点不同账号互不影响，更新密码后立即解除该账号熔断）；(b) 本地熔断命中时立即返回明确错误（区分「本地冷却中，约 Xs 后可重试」与「服务器返回 401」），不得让播放器空转 30s；(c) 单次 401 不得直接长熔断：先做一次带凭据的受控重试/探活，确认持续 401 后再进入冷却，冷却时长与退避要有上限并可被用户手动重试打断；(d) 报错文案能区分疑似来源封锁/凭据错误/网络不可达，给出可执行下一步；(e) 熔断状态是否持久化需明确取舍并写注释：若持久化须含过期与账号维度，若不持久化须保证冷启动后首次失败能快速给出真实原因而非再次空转。
验收：单测覆盖——单次 401 后重试成功不熔断；持续 401 进入冷却且本地命中立即报错（<2s 给出文案，不进播放器 30s 空转）；换账号/改密码不被旧熔断拦截；冷却到期自动恢复。真机验收（封锁解除后）：13 Wi-Fi WebDAV M-07/M-08 连续起播 3/3，首帧与深 Seek 恢复出画；封锁未解除时点播 <2s 给出可区分文案。不得回退清单 3、4、7 重点复核。

【P0-2 DSM 登录冷却被恢复路径绕过，封锁期反复打登录】
现象：iPhone 13 dsmFile 全部 BLOCKED，DSM 提示 IP 封锁、诊断 login 407；同机 DS One 的 DSM 可用。封锁期内若客户端多路径反复尝试登录，会延长/加重封锁，且用户只看到失败、无冷却提示。
复现：模拟 DSM login 返回 407 后，依次走前台进入、冷启动恢复、文件夹链列目录（含方括号目录）三条路径，统计 login 请求次数与间隔。
根因（代码侦察）：DSM 冷却只查前台路径；restoreDSMConnection 绕过冷却且会清掉冷却记录；冷却状态纯内存，冷启动即忘；文件夹链在最坏情况下约 16 次请求。
文件/符号：ios/Nastart/Nastart/Core/Stores/AppStateStores.swift 的 restoreDSMConnection(using:) 及其调用点；ios/Nastart/Nastart/Core/Stores/DSMClient.swift 的 407 处理（apiFailed 407、login.blocked_ip 文案）。
要求：(a) 所有 DSM 登录入口（前台、restoreDSMConnection、文件夹链、后台恢复）统一走同一冷却闸门，任何路径不得绕过、不得在失败时清除冷却记录；(b) 407 后进入明确冷却（时长有上限、退避递增），冷却期内零 login 请求，界面显示冷却剩余与原因；(c) 冷却状态持久化（带过期），冷启动不重置；(d) 文件夹链列目录在封锁/冷却态下快速失败并给出空态与真实原因的区分，不得连环重试放大请求数；(e) 用户手动重试可打断冷却但须有频率下限，避免连点打爆登录。
验收：单测覆盖——407 后三条路径 login 请求总数为 0（冷却期内）；冷启动后冷却仍在；文件夹链最坏请求数有明确上限并断言；手动重试频率受限。真机验收（封锁解除后）：13 dsmFile 列目录与 M-07 起播恢复，方括号目录列目录正常。不得回退清单 6 重点复核。

【P1-1 Jellyfin 续播与 Seek 恢复系统性慢于竞品】
现象：iPad Jellyfin M-01 续播首帧 Nastart 8.4s vs Lenna 5.5s、DS One 4.6s；深 Seek 8.5s vs Lenna 4.4s；±15 约 6.5s vs Lenna 约 5.3–5.4s（截图哈希轮询，实际 ≤ 报告值，三方同口径）。13 Jellyfin M-01 续播首帧 10.8s（转码）、从头 <4.1s；M-02 续播首帧约 12s、切音轨再缓冲约 4–6s。稳态三方 60s 卡顿均为 0，慢在起播/定位恢复而非稳态供给。13 并发下 Jellyfin 冻结单机即有，非并发引入。
复现：iPad Jellyfin M-01 续播起播、±15、深 Seek 50% 各测首帧/恢复出画；13 Jellyfin M-01 续播与从头对照、M-02 切音轨。
根因（代码侦察）：续播走精确 seek 且 probesize=5MiB、nobuffer=false，首段探测成本高；稳态 preferredForwardBufferDuration 4s 参与 gate seek playable，定位后须攒够缓冲才判可播；转码续播无首段预热，续播点首段现拉现转。合并发送 ≤25ms 已排除为慢因，不要往合并发送方向改。
文件/符号：ios/Nastart/Nastart/Playback/Core/PlaybackKSOptionsPolicy.swift（probesize、nobuffer、preferredForwardBufferDuration 赋值）；ios/Nastart/Nastart/Playback/Engines/GreenfieldKSPlayerRenderer.swift（bufferTargetSeconds 与 playable 判定）；ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift 的 preferredForwardBufferDuration 设置处。
要求：(a) 区分续播/Seek 恢复与稳态两套策略：恢复期降低 probesize 或改快速探测、评估 nobuffer 取舍，稳态再恢复大缓冲；(b) seek playable 的 gate 不得被稳态 4s 缓冲目标拖住，恢复出画判定与稳态缓冲目标解耦；(c) 转码续播做首段预热（详情页/点播意图时预取续播点首段），预热失败不阻塞起播；(d) 切音轨再缓冲单独优化或给出供给侧证据，不得以降低画质冒充提速（纯自动画质约束不变）；(e) 所有改动带诊断埋点：续播首帧、seek 恢复、切轨恢复各有可读耗时字段，便于真机复测对齐竞品口径。
验收：单测覆盖策略选择（续播/从头/Seek/切轨四场景的 probesize、nobuffer、缓冲 gate 取值）。真机同条件复测：iPad Jellyfin M-01 续播首帧、±15、深 Seek 均不劣于 Lenna 同轮值（或差距收窄至轮询误差内并给出数值）；13 M-01 续播首帧明显优于 10.8s 且从头不劣于 <4.1s 基线；M-02 切音轨再缓冲明显短于 4–6s；60s 稳态卡顿仍为 0。不得回退清单 1、3、5、7、8 重点复核。

【P2-1 诊断噪音与假信号清理】
现象：诊断中 -999/clientFailed 在切轨/Seek/退出期多条出现，preload_cancelled（bytesNotMaterialized）多次，preload 存在假信号；w0/windowBytes 空读字段本轮窗口未见，无法核对空读窗口关闭事件。噪音掩盖真实失败（如 P0-1 的 401 链路在诊断窗口中滚出）。
复现：切音轨、深 Seek、退出播放各一次后导出诊断，统计 -999/clientFailed 与 preload_cancelled 条数；WebDAV 失败后立即导出诊断，核对 401/熔断事件是否在窗内可读。
文件/符号：播放诊断导出与 proxy_transfer_finished、preload 相关埋点（GreenfieldKSPlayerRenderer.swift 及代理传输层）。
要求：(a) 主动取消（切轨/Seek/退出）与真实失败分开记账，-999 不再与失败混排；(b) preload 只在字节真实物化时报成功信号，取消原因可区分；(c) 鉴权失败/熔断/407 等关键事件保证在诊断窗口内可读（独立保留或置顶摘要），不被高频遥测滚出；(d) windowBytes/w0 空读事件字段恢复可观测，Layer 1 的 w0=0 判定要有字段可核。
验收：单测或日志样本断言上述分类；真机导出诊断能直接读出最近一次鉴权失败原因与 w0 事件计数。不得回退清单 4、6 重点复核。

【P2-2 文件夹/队列模式缺 ±15 控件】
现象：iPad dsmFile/WebDAV/SMB M-07 播放时无 ±15 按钮（队列模式控件互斥），双击亦无 seek；Jellyfin 模式 ±15 正常。13 SMB/FTP ±15 正常。
复现：iPad 以 dsmFile/WebDAV/SMB 打开 M-07，唤出控制栏核对 ±15 是否存在并可点。
根因（代码侦察）：LaunchpadView playbackControls 在队列/文件夹模式下走 FolderTransportRow，与 ±15 控件互斥。
文件/符号：ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift 的 playbackControls(isLandscape:)；ios/Nastart/Nastart/Playback/NowPlayingListView.swift 的 FolderTransportRow。
要求：文件夹/队列模式下补齐 ±15（标识仍为 playback.seek.forward15/backward15），与上一曲/下一曲等队列控件共存不重叠；iPhone/iPad 横竖屏均核对布局，59pt 下移与详情布局不回退。
验收：真机 iPad 三入口 M-07 ±15 可见可点、恢复出画；13 SMB/FTP ±15 不回退。不得回退清单 7 重点复核。

【P2-3 iPad 竖屏字幕弹层末行被时间轴遮挡】
现象：iPad 竖屏字幕弹层末行被时间轴遮挡；横屏未见此问题。13 字幕菜单末行完整。
复现：iPad 竖屏播放 Jellyfin M-01，打开字幕弹层，核对末行是否被时间轴遮挡、能否点选。
文件/符号：字幕弹层布局（播放器控制层，LaunchpadView/GreenfieldVideoPlayerView 相关弹层）。
要求：弹层高度/底部安全距避开时间轴，末行完整可见可点；横竖屏、大小字号均核对。
验收：真机 iPad 竖屏字幕末行完整可点，横屏不回退。

【交付要求】
每条修复单独说明：改动文件、单测结果、真机复测数值（同条件口径）、不得回退清单逐项核对结果。P0 两条在 DSM 封锁解除前以单测 + 模拟 401/407 验收，封锁解除后补真机 3/3 起播与 dsmFile 恢复证据；不得把 BLOCKED 项写成已通过。
```
