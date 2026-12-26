# Nastart 真机复测报告 — 续播、弱链路与电视证据（2026-12-26 07:27 简报）

- 交接：`CODEX-2026-12-26-RESUME-WEAK-LINK-EVIDENCE.md`；证据 Mac 私有目录 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-26-resume-weaklink-reverify/`（239 MB，含 stageA/iphone13/ipad/tv/ping/scripts/fourtier）。
- 离线结论转述不重跑：双端无签名 Release、三端模拟器、HLS 沙盒夹具已由 Codex 通过。
- 计时口径：AX 为位置推进至断点+2 媒体秒轮询上界；内部为同启动诊断 `t4MinusT0Ms`。13 两列各 ≤8 秒、iPad 各 ≤3.5 秒。
- 全程单次正常受控鉴权窗：各 check_auth auth_bad 均 []，诊断 responseStatusCode 仅 200/206，无 401/407/冷却停测，未注入鉴权失败、未输凭据、未用禁区样本、未动 Tailscale/NAS 设置。13 域名+端口（Route=external）、iPad IP+端口（Route=lan）保持。

## 包与装机

- 工作树 HEAD `840cbbfa`，dirty 开工/收尾均 212 项且清单 diff 一致（探针临时插入后恢复哈希一致，报告/矩阵为新增文件、写入后 dirty 另计）；无 git 写操作、未删 SourcePackages。
- iOS 常规签名 Debug（Xcode-26.6，GUI Terminal 07:29:51–07:30:41 rc=0）：二进制 SHA-256 `65ce775402c3c771d3b771c7c7059283b826ba7a95ea4e047a25140661a2638b`，174,076,656 字节，UUID `594354AD-0B6C-361E-9356-A961A7D28197` (arm64)，0.1.0/1，codesign deep/strict 通过，描述文件至 2027-01-01 10:07:39 CST。
- tvOS 常规签名 Debug（Xcode.app，GUI Terminal 07:30:41–07:31:08 rc=0）：启动二进制 SHA-256 `1c4193ea7985ef68595fd994476bad50ffbbc22e7a134ccaac0db795fb894776`，92,224 字节；实际代码 dylib SHA-256 `acf9fa97217408d815e16926e80757692628593e59ecec5c252c4cf8ffe6fe2a`，77,243,552 字节，UUID `CEDABC0E-19A5-3F9D-9ECF-5A19EE6DA558`；codesign 通过，描述文件至 2027-01-01 10:07:35 CST。
- iPhone 13（iOS 16.3.1，USB）：ios-deploy 保数据覆装 InstallComplete rc=0；冷启动 pid 71797、launchID `8229AF2A`，DSM 在线。音量测前/四档后回读均 6%（原值未知保持，未用面板竖拖；亮度 2%→14% 疑自动亮度，未手动改）。
- iPad A16（iPadOS 27.2.1，USB）：devicectl 保数据覆装 rc=0，databaseSequenceNumber 2376→2384；冷启动 pid 13440、launchID `8DE258E7`，DSM 在线。音量未读未改，记 U。
- Apple TV 4K（tvOS 27.2，Wi-Fi）：devicectl 保数据覆装 rc=0，序列 3152→3224；冷启动主页截图哈希 `a2e63d69a5dc81b1…` 与上轮一致。独占测期间电视空闲主页。
- iPhone 18：BLOCKED，未装未验（已装 caa7d1c9 序列 3188 为上轮记录），等 USB 九项。

## 独占续播（电视空闲串行）

### iPhone 13 F-06《碟中谍6》总长 02:27:24，域名+端口

造段：初始断点 02:06:40，seek 至 00:36 后断点 00:36:41；deep85 造 02:05 断点 02:05:17。

| 段 | 次 | 断点 | AX 上界 | 内部 t4−t0 | t3−t0 | ≤8s |
|---|---|---|---|---|---|---|
| 00:36 | 1 | 00:36:41 | 7.27s | 6749 ms | 4839 | **P** |
| 00:36 | 2 | 00:36:46 | 6.17s | 6022 ms | 4126 | **P** |
| 00:36 | 3 | 00:36:54 | 5.94s | 5978 ms | 4074 | **P** |
| 02:05 | 1 | 02:05:17 | 15.75s | 15657 ms | 13762 | F |
| 02:05 | 2 | 02:05:21 | 10.48s | 10632 ms | 7037 | F |
| 02:05 | 3 | 02:05:25 | 14.99s | 14825 ms | 12930 | F |

- 00:36 段两列 3/3 P（上轮内部 37733/20573/16146 全 F），弱链路/预读改动在该段生效；02:05 段仍全 F（上轮 40570/13682/27630，较上轮收窄但未进 8 秒）。超限阶段在 t3 前（t3 7037–13762 ms），t4−t3 约 1.9–3.6 秒。诊断 automatic_downshift_requested 仅造段续播与 02:05①各 1 次，无低档提交证据（transcode 计数 1），正式 00:36 三次无降档请求。
- deep85：轨道 x=130 w=584，实发 x=626.4，落点 2:05:17，误差 −0.4 秒，上界 0.36 秒，P。±15：forward +17、backward −15（含采样推进），P。
- 90 秒稳态：位置 2:05:22→2:06:42 推进 80 秒 <88，**F**（hash stall 0，速度标签 6.6–9.9 MB/s，无崩溃；推进不足约 10 秒量级）。
- 59pt 存储首行 y=126 h=59，P。

### iPhone 13 M-01《指环王1》三断点，域名+端口

| 次 | 断点 | AX 上界 | 内部 t4−t0 | t3−t0 | ≤8s |
|---|---|---|---|---|---|
| 1 | 02:06:25 | 5.73s | 4741 ms | 2745 | **P** |
| 2 | 02:06:33 | 7.00s | 6517 ms | 4521 | **P** |
| 3 | 02:06:37 | 5.89s | 5992 ms | 3997 | **P** |

上轮内部 16660/16365/16198 全 F，本轮 3/3 P。

### iPad M-01 三断点，IP+端口局域网

| 次 | 断点 | AX 上界 | 内部 t4−t0 | t3−t0 | ≤3.5s |
|---|---|---|---|---|---|
| 1 | 02:06:45 | 4.95s | 3895 ms | 1999 | F |
| 2 | 02:06:55 | 5.77s | 5653 ms | 3792 | F |
| 3 | 02:07:02 | 4.39s | 4627 ms | 2730 | F |
| 附加 | 02:07:10 | 4.54s | 4371 ms | 2368 | F（deep 前置） |

- iPad 仍全 F 且较上轮（4175/3828/4150）未改善、②更差；0.25 秒 LAN gate 未把 t4 拉进 3.5 秒，t3 本身 1999–3792 ms 已逼近/超过门槛。
- deep50 三次：实发 (410,1021)，落点 1:54:09 误差 0，上界 0.54/0.66/0.53 秒，≤1.3 秒 P。±15 方向生效（采样 delta +22/−8，含 HUD 重显推进）。90 秒稳态推进 93 秒、卡顿 0、「已缓冲」，P。

## 电视四档 XCUITest（《碟中谍4》自动起播，移动端 M-01 断点 01:56:07）

每档 0.5 秒 ping 90 秒，截图 ping 窗后单独采（耗时 1.8–7.6 秒/张），同窗位置/沙盒/移动诊断对拍。

| 档 | 条件 | 电视 median（上轮/旧包） | 电视 avg/max | NAS median | iPad median | 13 median/丢包 |
|---|---|---:|---:|---:|---:|---:|
| A 单机 08:31:58 | 移动端停详情 | **20.2**（21.9/266） | 38.5/334.2 | 3.7 | 6.4 | 53.9/2.8% |
| B 电视+13 08:34:09 | 13 续播 | **103.5**（433.2/777） | 233.2/1349.7 | 3.5 | 6.4 | 394.9/0.6% |
| C 三机 08:37:48 | +iPad 续播 | **20.0**（22.2/928） | 56.4/467.5 | 4.1 | 43.5 | 75.0/0.6% |
| D 电视+13 定位 08:40:35 | iPad 退出，13 50→85→50% | **14.6**（19.2/677） | 59.6/558.2 | 4.4 | 6.7 | 60.0/0.6% |

- 位置推进：13 B 起播位置 6967→B 末 7053（86 媒体秒，速度至「已缓冲」；上轮 72/约111s），C 末 7251「已缓冲」，D 定位 50/85/50% 落点 1:54:09/3:14:02/1:54:09 误差 0/−1.3/0 上界 0.37–0.47 秒全 P，D 末 6931；iPad C 6967→7077「已缓冲」；电视各档 reveal 播放键「暂停」。
- 截图每档两张哈希均不同（A `5c318ed0…`、B `27398409…`/`ae4c309f…`、C `964683a4…`、D 见 fourtier/tv/*.json），体积 A 约 20.1 MB→B 4.0/1.6 MB→C 约 3.9 MB，与降档一致；短卡顿次数仍 U。

### 沙盒证据（appDataContainer `Library/Caches/NastartPlaybackEvidence.log`，310 行）

- A 原画无误降档 **P**：routeGeneration=1、transcoded=0，pos<110 段 bufferedAhead 中位 10.38 秒/最小 3.83、demand 中位 23.1 Mbps（3840×1600），除起播外 bufferTransition 0，无 weakLink 请求。
- B 先降档 **P**：gen1 pos≥110 段 buffering 转换在相对 155.5/157.5（恢复）/160.5 秒，`weakLinkTranscodeRequested` 于相对约 162.0 秒（首个 B buffering 后约 6.5 秒）、transitionCount=3、bufferingSeconds=3.0、lowReserveSeconds=10.0、bufferedAhead 0.46 秒、demand 46.6 Mbps；明显优于旧 15 次/约35 秒，满足约10 秒内/第3次转换口径。随后 Negotiated（请求上限 12 Mbps）→Installed（gen2）有序，decoderCloseComplete×2。
- C/D 实际码率可读 **P**：gen2 transcoded=1，declared demand 恒定 10.336 Mbps、平均视频码率中位约 10.67 Mbps（C/D 段 10.62–11.13）、1920×800、bufferedAhead 中位约 5.5–6.0 秒、reserveTarget 5 秒；gen2 仅安装/回点两组转换，C/D 段 bufferTransition 0。C/D 低 ping 明确标注为**转码稳态**，非原画并发修复。
- 移动端同窗诊断（第二轮导出）：13 bufferTransition 106 处、bitrateFallback 4、automatic_downshift_requested 累计 3、QualityID=auto 251 处；四档窗 t4 08:34:17 为 11160 ms、08:36:07 为 30055 ms（子渲染器携原 t0 达成形态）；iPad bufferTransition 72、bitrateFallback 0、C 起播 t4 3987 ms。
- 偏差：四档探针在 D 末字幕段失败——转码路线下 `tv.player.subtitles` 按钮不存在（XCUITest 原返回：Failed to get matching snapshot: No matches found for 'tv.player.subtitles'），即**转码路线字幕面板不可达**，该项记 F/U 待 Codex 定性；Menu 回 tv.play 的转码路线实测因此未完成，记 U（teardown 事件有序）。xcodebuild 三次在测试结束/失败后 teardown 挂起，人工终止（rc 143，日志内结果为准）；登录 rc 0。沙盒首次拉取挂起被终止（rc -15），登录后拉取成功并快照保全四档窗。

## 守门复验

- 证书原文件：13 第一轮导出 1,182,433 字节 SHA-256 `17dc52348f064b0ac17e42a8cd5d4152e35736799d9ebc0730ded20bae992467`，schema=2、尾标 diagnosticExportComplete=yes 同 launchID `8229AF2A`；同类 **2 组**（C1/C2，serviceHealth、域名+端口），发生次 118、日志行 4、未分类 0，**≤2 P**。第二轮导出同 launchID 组数仍 2（发生次 452、日志行 12、未分类 0）。iPad 两轮均 0/0/0 P，launchID `8DE258E7`。Range 覆盖 observed、omitted 0、stop=t4_resume_plus_two（13 行数 31–60、iPad 35–39）。脱敏 P（NAS/URL redacted）。Reader/ISO 窗口 notObserved 记 U。
- 字幕（原画路线）：默认 `subtitle.16` selected=已选择 **P**；显式关闭后退出重进「关闭字幕」selected，关闭记忆 **P**；随后恢复选回 .16 并确认 selected。换片不继承：探针定位另一片时元素复用致焦点失败（otherFocused=false，标签变为「电影、浏览媒体库」），记 **U**（探针导航失败，非产品判定）。转码路线字幕按钮缺失见上，记 F/U。
- Menu 回焦点：原画路线关闭字幕后 Menu 回详情 tv.play focus=true、恢复 .16 后 Menu 回 tv.play focus=true，**P**；转码路线 U（见上）。
- 登录呈现 **P**：DSM 在线态（status 在线）；DSM 登录 server 默认聚焦、login frame 正常、OTP toggle 存在/field 未展开；Jellyfin 快速连接存在、无 OTP toggle；Menu 返回焦点回「更换连接」。未输凭据未提交。DSM 自然过期/重连入口 **U/BLOCKED**（当前在线，不制造过期）。
- F-10 **P**（iPad）：SMB 8/8（tap50/85×3+drag50/85，误差 −0.5/+1.45 秒，上界 0.69–2.6 秒，85% 实发 x=646）；DSM 8/8（误差 −0.5/+1.45，上界 0.40–1.99 秒）；总长 AX 可读 1:50:43，字幕轨切换恢复约 1.9 秒，±15 方向生效。隐藏轨只唤 HUD 本轮未单测，记 U。
- WebDAV：13 存储列表无「我的 WebDAV」入口（仅 FTP/SMB/media/Jellyfin 等），13 WebDAV 3/3 **未复测/BLOCKED**（不新建来源、不输凭据）；iPad WebDAV 入口起播《杀死比尔》从头首帧位置 t4.07、「已缓冲」、20 秒推进 27 媒体秒，单次 P（设备归属 iPad，不替代 13 口径）。
- 纯自动画质 **P**：两机诊断 QualityID=auto 全量（13 251 处、iPad 161 处），无手动档位。冷却零请求：无 401/407/冷却事件触发停测，auth_bad 全 []；真实失败未注入，防退化细节以诊断计数为准记 P/U 边界如上。
- 59pt/±15 见独占节 P。

## BLOCKED / U / 断点副作用 / 偏差

- BLOCKED：iPhone 18 USB 九项；4G 原画直连；竞品；DSM 自然过期；13 WebDAV（入口缺失）。
- U：换片字幕不继承；转码路线 Menu 回焦点与字幕面板（按钮缺失 F/U）；电视短卡顿计数；iPad 音量；Reader/ISO 窗口；F-10 隐藏轨只唤 HUD。
- 断点副作用：F-06 最终 02:06:43；M-01 服务器断点经四档 D 定位至约 01:59:47（13 详情回读）；电视《碟中谍4》多次起播至约 11 分钟段、字幕显式选中 .16（同原默认）；iCloud 新增 Nastart-Diagnostics 11/12/13/14.txt。13 音量 6% 保持、iPad 音量未改；两机结束 Nastart 前台同 pid（71797/13440），电视停详情/主页就绪。
- 偏差汇总：①四档字幕段探针失败与 teardown 挂起三次人工终止；②沙盒首次拉取挂起终止后重试成功；③诊断导出文件选择器需补点「移动→保留两者」；④F-10/预置导航多次全树 AX 缓慢与回退循环，手动导航纠正，未影响正式计量窗；⑤VM 重启丢失 /tmp SSH 代理脚本，按既有原理重建后继续，Mac 侧证据无损。
