# Nastart 多终端同时播放卡顿排查（2026-12-25 20:03 简报）

- 证据：Mac `~/Library/Application Support/Nastart/DebugEvidence/2026-12-25-multi-terminal-concurrency/`（ping/tv/iphone13/ipad/tv-freeze/build，timeline.log 逐档时间戳）。
- 协调：19:22 复测证据活动至 20:40、报告 20:41 落盘后才接管 13/iPad；等待期仅电视只读截图/ping 与代码阅读。偏差：服务重启一次（20:10 恢复）；电视在 20:40 前后被用户操作（返回退出、见下），20:45 由 devicectl 重新启动 App 后恢复播放碟中谍4，矩阵以该播放为电视稳态源；样本 13/iPad 均 Jellyfin M-01《指环王1》128.8GB 续播（13 域名+端口公网发夹、iPad IP+端口局域网，均保持用户定夺入口未改）。
- 计时/卡顿口径：电视 screen-record 不支持（CoreDevice 1001）；卡顿以同窗 ping（电视/NAS/iPad 三机并行，0.5s 间隔）+ 电视截图哈希/耗时（4K PNG 约 20–26MB，本身抢带宽，观察者效应披露）判定，截图间隔 20–25s 只能检出长冻结，短卡顿计数记 U，不假装精确。bufferTransition/电视诊断导出需遥控，登记 BLOCKED（最小步骤见末）。
- 红线：无 git 写操作（HEAD 840cbbfa，未提交约 200 项保留）、未删 SourcePackages、未动 Tailscale、未用禁区样本、无 401/407/冷却（两机 auth_bad 全 []）、未输凭据、报告脱敏（入口只写域名+端口/IP+端口）。

## 各档数值（ping 同窗，电视 avg/median/max ms，丢包）

| 档 | 形态 | 电视 avg | median | max | 丢包 | NAS median | iPad median | 电视截图 |
|---|---|---|---|---|---|---|---|---|
| 等待基线 20:10 | 电视播+iPad 复测导航 | 289 | 298 | 550 | 0% | 3.5 | 6.0 | — |
| 等待基线 20:21 | 电视播+iPad ISO 起播 | 206 | 249 | 497 | 0% | 3.8 | 11.2 | — |
| 电视空闲 20:39 | 电视已退出待机 | 33 | 12 | 342 | 0% | 4.1 | 14.5 | 0.49MB/2.1s（待机屏） |
| A 20:46 | 电视单机稳态 90s | 217 | 266 | 564 | 0% | 3.7 | 8.1 | 4 张全异，5.9–13s/张 |
| B 20:52 | 电视+13 稳态 | 827 | 777 | 1877 | 0.6% | 3.7 | 6.8 | 4 张全 60s 超时无图 |
| C 21:12 | 电视+iPad 稳态 | 321 | 331 | 673 | 0% | 4.0 | 5.7 | 未拍（避观察者效应） |
| D 21:14 | 三机稳态 | 965 | 928 | 1993 | 0% | 4.1 | 17.8 | 未拍 |
| E 21:16 | 电视+13 seek50/85 突发 | 780 | 677 | 1916 | 0% | 3.7 | 7.0 | 未拍 |
| F 21:20 | 电视+iPad seek50/85 突发 | 264 | 288 | 790 | 0% | 3.5 | 12.6 | 未拍 |
| G 21:22 | 并发停后电视单机恢复 | 263 | 303 | 749 | 0% | 3.9 | 6.0 | 3 张全异，5.8–29s/张 |

- 供给：13 M-01 速度标签 1.1–10.1MB/s（约 9–81Mbps 突发），位置 56s 仅推进约 18s（停滞型持续拉流）；iPad M-01 续播突发 35–51MB/s（约 280–408Mbps）后转已缓冲。电视样本码率约 43–55Mbps（简报口径）。
- 13 seek 落点：50% 误差 0、85% 相对提交 +0.08s； iPad seek 50% 误差 0、85% 相对提交 −0.33s，位置均推进（AX 口径）。

## 归因结论

1. **主因是电视 Wi-Fi 链路物理上限/队列饱和（网络侧占大头）**：电视单机播放（约 50Mbps）ping 已 avg 217/median 266ms，而 NAS median 恒 3.5–4.1ms、iPad median 5.7–17.8ms，瓶颈只在电视这一跳；电视空闲 ping avg 14–33ms，证明不是电视系统本身慢。截图传输实测约 15–33Mbps 有效吞吐（20–26MB PNG 耗时 5.8–13s），与播放流叠加即超时（B 档 4/4 超时 60s）。
2. **13 发夹路径是并发恶化的最大放大器**：电视+13 avg 827ms（单机 3.8 倍）、三机 965ms；13 供给停滞型持续突发（停滞—重拉—降档循环，19:22 复测已证位置冻结/速度 243–556KB/s 量级与自动降档转码），且域名+端口流量经路由器 NAT 发夹，空口占用与队列占用远高于其有效吞吐。电视+iPad（局域网直连）仅 321ms、iPad seek 突发档 264ms，短突发（400Mbps 量级数秒）危害远小于 13 的持续停滞拉流。
3. **App 形态的次要贡献**：KSPlayer maxBufferDuration 下限 16s、续播 gate 0.5s（当前工作树口径，电视旧包为 12-22 基线可能不同）——弱链路下 16s 缓冲约 100MB 量级，填满即停、耗尽即卡，呈锯齿拉流；无链路质量感知（无 RTT/供给速率驱动的缓冲扩容、突发整形、并发退让）；13 停滞后自动降档转码再拉流，放大并发占用。电视端无弱网降码率/转码协商入口（DirectPlay 原流）。
4. 带宽账：电视约 50 + iPad 稳态约 75（M-01 码率）+ 13 有效约 25–80Mbps 突发，合计峰值远超电视单跳实测有效吞吐（截图口径约 15–33Mbps 叠加播放后余量）；即便 AP 总吞吐足够，电视单跳已饱和，任何并发都会把电视推入秒级队列延迟，卡顿不可避免——先修电视链路，再谈 App 整形。

## App 可优化清单（供转 Codex）

1. 弱链路自适应缓冲：以供给速率/RTT 估计链路余量，电视端 maxBufferDuration 动态扩至 30–60s、续播 gate 随余量调整；缓冲水位低时提前整形拉流（限速平滑而非锯齿突发）。
2. 突发整形：seek/续播前滚读包限速与分片优先级（首帧必需字节优先、预读延后），避免 60–86MB 前滚与他机稳态抢空口。
3. 并发退让：检测到供给停滞/高 RTT 时，13 类发夹路径自动降档应更早且降后保持（防降档—重拉振荡）；电视端提供弱网转码/降码率协商选项。
4. 入口提示：13 在家 Wi-Fi 下域名+端口发夹供给显著劣于局域网（同窗 iPad 35–51MB/s vs 13 1–10MB/s），App 可在同网段时提示/自动优先局域网入口（不改用户定夺的长期配置，仅运行时选择，需用户拍板）。
5. 电视诊断出口：无遥控也可取 bufferTransition/供给速率（局域网诊断接口或自动落盘），否则弱网问题无法远程归因。

## 网络侧建议

1. 电视改有线（千兆网线/USB 网卡）为第一优先——单跳饱和是主因，有线后并发账完全改观。
2. 若只能 Wi-Fi：确认电视连 5GHz（当前 SSID 频段待用户核）、AP 与电视同房间/减少遮挡、固定低干扰信道、关 AP 的旧协议兼容速率、QoS 优先电视 MAC。
3. 路由器发夹性能核查：13 域名+端口在家使用时流量经 NAT 回环，若路由器 CPU/队列弱会放大延迟；长期方案是内网 DNS 解析到 NAS 局域网地址（Split DNS），13 入口不变、流量走局域网。

## 追加项一：返回退出后 App 无响应（20:41 用户报告）

- 现场保全：20:40:59–20:41:39 截图为隔空播放待机屏（0.49MB/2.1s），20:42 进程列表无 Nastart 进程，崩溃日志无 12-25 晚间 Nastart 记录（Retired 目录最新相关为 18:14 JetsamEvent，非本时段）；电视空闲 ping avg 14ms。20:45 devicectl 启动 App 后直接恢复碟中谍4播放，画面推进正常。
- 判定：无崩溃证据；形态符合「返回退出播放→退到详情/主页后焦点丢失或继续按返回退出 App→系统待机」，或 teardown 后主线程/焦点引擎未恢复导致用户感知无响应、最终退出。代码面：onExitCommand finish()→session.stop()+close()，onDisappear 再 stop()（有 stopped 守卫）；HUD 隐藏 focused=video（Color.clear focusable）；面板返回恢复 panelOrigin 焦点。风险点：close() 后底层页面焦点恢复依赖 SwiftUI 默认，播放页为全屏覆盖时返回落点不确定；stop() 内 controls.stop()→coordinator.resetPlayer() 同步执行，弱网下 KSPlayer teardown 若同步等待网络/解码线程可阻塞主线程数秒，表现为无响应。
- 修复要求（Codex）：① finish/teardown 全异步化，主线程只做 UI 关闭，resetPlayer/资源释放移后台并设超时；② 退出播放后显式恢复焦点到进入前元素（详情页继续观看按钮），无焦点时兜底 defaultFocus；③ 返回键防连按穿透（退出播放后短时忽略再次 exit，避免误退 App）；④ teardown 各阶段打点日志（finish/stop/reset/close/focusRestore 时间戳）供下次取证。真实媒体复现需遥控配合（见 BLOCKED），记 U；新包 XCUITest 探针 testMenuClosesUnpreparedKSPlayerSurface 在电视真机通过（21:32，15.5s，无媒体 KS 播放面按 Menu 正常关闭），说明无媒体 teardown/焦点路径在当前源码正常，问题更指向真实媒体弱网下 teardown 同步等待或详情页焦点恢复。

## 追加项二：进入影片默认无字幕（20:46 用户报告）

- 复现记录：电视 20:45 恢复播放、21:24 对话场景截图均无字幕；同片 iOS 详情页字幕为「Chinese (Simplified)&English - 默认 - PGSSUB」已选。连续多部默认无字幕与代码一致，非单片问题。
- 根因（代码确证）：tvOS restoreIntent 只处理「已保存关闭→-1 / 已保存轨 ID / 首个外挂轨（ID≥10000）」，无内嵌轨默认选择；Jellyfin route.subtitleIndex（DefaultSubtitleStreamIndex ?? -1）从未传给 KSPlayer 选择（Resource 只带 resume store 的 saved 值）；且 saveProgress 每 5s 写 subtitlesDisabled=(selectedSubtitle<0)，首次无字幕即把「关闭」持久化，之后每部强制关，形成自锁。iOS 有 PlaybackDefaultSubtitlePolicy（服务器默认>forced>default 标记>首选语言>首轨，保存选择含关闭在其后覆盖），tvOS 未复用。
- 修复要求（Codex）：① tvOS 复用 PlaybackDefaultSubtitlePolicy：无保存选择时按服务器 DefaultSubtitleStreamIndex→forced→default→简体/首选语言→首轨默认选中内嵌字幕；② 区分「用户显式关闭」与「未选择」：saveProgress 仅在用户操作过字幕菜单时写 subtitlesDisabled，未选择写 nil；③ 已被自锁污染的存量记录迁移（subtitleTrackID=nil 且 subtitlesDisabled=true 且无用户操作标记→视为未选择）；④ Jellyfin/Emby/Plex/DSM 各入口一致，验收：新片进入默认有简体字幕、手动关闭后同片再进保持关闭、换片不继承关闭。

## BLOCKED / U / 需用户配合

- 电视 bufferTransition/诊断导出：BLOCKED。最小步骤：遥控进设置/诊断页导出，或允许下轮 XCUITest 遥控模拟导航（焦点脆弱，失败登记）。
- 返回无响应完整复现（起播→返回→观察焦点）：U，需用户在电视前配合一次或授权中断当前播放复现。
- 电视卡顿短时计数：U（截图采样口径限制）；ping 队列延迟为替代证据。
- 13 发夹 vs 局域网临时对照：未做（不改用户定夺入口；带宽账与 iPad 局域网对照已足够归因），登记。
- tvOS 重建覆装：当前工作树 GUI Terminal 构建成功（21:27–21:28，rc=0），保数据覆装电视序列 3120→3128，codesign deep/strict 通过，描述文件至 2027-01-01，App 二进制 SHA-256 `63ce514a…`；新包启动主页正常、空闲 ping avg 19.8/median 10.4ms。播放复测需遥控按一次继续观看起播（无深链/XCUITest 起播真实媒体路径），关键档数值待用户按播放后补测，登记 BLOCKED 不假装已测。旧包基线即 A–G 档。
- 断点副作用：13 M-01 断点推进至约 3:14 段（seek85 后退出）、iPad M-01 约 3:14 段；搜索词残留沿用上轮；13 音量保持低（上轮回读 6%，本轮未改、未用面板竖拖）；iPad 音量未改（值 U）；iPad 冷重启一次（DSM 搜索页无返回，pid 13056→13101）；电视 App 被 devicectl 重新启动一次。
