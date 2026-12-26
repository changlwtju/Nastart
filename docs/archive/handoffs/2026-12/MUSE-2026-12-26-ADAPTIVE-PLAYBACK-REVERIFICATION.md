# Nastart 真机复测报告 — 自适应播放（2026-12-26 11:14 简报，电视 12:30 暂停）

- 交接：`CODEX-2026-12-26-ADAPTIVE-PLAYBACK-HANDOFF.md`；证据 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-26-adaptive-reverify/`（515 MB）。
- 离线转述不重跑：iOS 单测 618 含 2 跳过+3UI、iPad 5+5、TV 34+7 含回环 HLS、双端无签名 Release 已由 Codex 通过。
- **电视暂停（12:30 用户指令）**：12:30:15 中止 orch/XCUITest，探针文件恢复哈希一致，dirty 216，12:30:19 释放电视，此后未再占用。已完成 A/B/C/D ping+截图、D HUD 隐藏→方向键唤出；暂停待续：转码字幕面板/默认/关闭/同片重进/换片、Menu 回焦、电视登录探针、沙盒日志拉取。等用户明确通知再续。
- 全程单次正常受控鉴权窗：auth_bad 全 []，诊断 responseStatusCode 无 401/407，无冷却停测，未输凭据、未用禁区样本、未动 Tailscale/NAS。13 域名+端口、iPad IP+端口保持。13 音量测前/测后回读均 6%。

## 包与装机

- HEAD `840cbbfa`，dirty 开工/收尾 216（探针插入后恢复；本报告+矩阵 §24 为新增，写入后另计）。无 git 写操作，未删 SourcePackages，构建期源码未变。
- iOS 签名 Debug（Xcode-26.6 GUI 11:16:40–11:17:31 rc=0）：SHA-256 `7d4651dd8943b4c2685875a9e63fe097cc07690fc9551aea807a4b716eb1f0d6`，175,258,704 字节，UUID `8C4DD81A-7016-3078-AD40-5378C096069E`，codesign deep/strict 通过，描述至 2027-01-01 10:07 CST。
- tvOS 签名 Debug（Xcode.app GUI 11:17:31–11:17:57 rc=0）：启动二进制 `e2ca7669…` 92,224 字节；代码 dylib SHA-256 `b8f66a13c31d958735280d3e3c42770cf590872a3c6bfc384e57ad6ab1bc5cce`，77,426,800 字节，UUID `98C9F98E-2880-3929-B9DE-08823DC55006`；codesign 通过，描述至 2027-01-01。
- iPhone 13（iOS 16.3.1 USB）：ios-deploy 保数据覆装 InstallComplete；冷启动 pid 72589、launchID `9BE3F9E5`。iPad A16（27.2.1 USB）：devicectl 覆装序列 2392，冷启动 pid 13532、launchID `6D2845EF`（F-10 前重激活 pid 13549）。Apple TV（27.2 Wi-Fi）：devicectl 覆装序列 3320，主页截图哈希 `2653fa11…`。iPhone 18 BLOCKED 未装未测。

## 独占续播（电视空闲串行；AX=断点+2 媒体秒上界，内部=t4−t0）

### 13 F-06《碟中谍6》2:27:24（造段 00:36:44 / deep85 x=626.4 造 02:05:19）

| 段 | 次 | AX | 内部 t4 | t3 | ≤8s 两列 |
|---|---|---:|---:|---:|---|
| 00:36 | 1 | 14.80s | 14716ms | 5724 | F |
| 00:36 | 2 | 5.74s | 5261ms | 3267 | P |
| 00:36 | 3 | 8.76s | 8169ms | 6176 | F |
| 02:05 | 1 | 21.89s | 21802ms | 12606 | F |
| 02:05 | 2 | 5.22s | 5658ms | 3734 | P |
| 02:05 | 3 | 5.64s | 5423ms | 3528 | P |

- 首样本冷/深段仍超限（上轮 00:36 三次全 P、02:05 全 F；本轮各段 1 次 F 后转 P，呈首播预热形态）。90s 稳态推进 84s <88 **F**（速度「直连 · 10.4/10.0 MB/s」带前缀）；deep85 x=626.4 落点 2:05:17 误差 −0.4s 上界 0.38–0.41s P；±15 delta +17/−13 P；59pt 首行 y=126 h=59 P。无退桌面（pid 全程 72589），进程锚点 launchID/pid/scenePhase=active 已登记，无 crash 采集需求。

### 13 M-01《指环王1》

- 浅断点 00:08:18 三次：AX 4.82/6.62/4.68s，内部 4857/6368/4929ms，3/3 P。
- 深断点 01:56:31 三次：AX 4.95/4.79/5.25s，内部 4361/4597/4723ms（t3 2466/2702/2730），3/3 P。

### iPad M-01（LAN IP+端口）

- 浅断点（首播无断点从头，继 00:00:30/00:00:37）：AX —/2.99/2.88s，内部 3048/3229/3262ms。
- 深断点 01:56:07 三次：AX 3.50/3.53/3.83s（两列口径 AX 临界 F），内部 **3428/3251/3467ms 全 ≤3.5s P**（t3 1470/1359/1469；上轮内部 3895/5653/4627 全 F，LAN 1MiB probe 后内部列转 P）。
- deep50 三次 (410,1021) 落点 1:54:09 误差 0，上界 0.65/0.47/0.50s ≤1.3 P；±15 delta +22/−8；90s 推进 93s 无卡顿，标签「直连 · 55.4 MB/s」「直连 · 已缓冲」P。

## 13 发夹降档 / 影子测速 / 四态

- 独占长播：从头播放 11 分钟至 pos 641，供给 5.8–15.4 MB/s、位置约 1× 推进，**未触发降档**（无 requested/speculative/shadow 事件），影子测速与转码四态该窗 U；直连/已缓冲标签带「直连 ·」前缀 P。
- 四档并发窗两次真实降档（同 trace 单调时钟）：
  - ① requested 12:19:37（sustainedRebuffering，储备 2.0s）→清单 prepared elapsed 17033ms→decoded 20835ms→aligned alignment 337ms→committed 12:20:00，decisionToCommit **23030ms**（旧 24–29s 下限外略快），negotiation 1778ms，提交储备 0.667s（旧 0.8–1.3 下方），新档 indicatedBitrate 10Mbps（预期 10 P），likelyToKeepUp 提交时 false、稳态转 yes，accessLogStalls 0→1。
  - ② requested 12:21:32（depletingOriginalReserve，储备 2.96s）→清单 8637ms→decoded 21842ms→aligned alignment 12212ms→committed 12:22:07，decisionToCommit **34581ms**（慢于旧区间），negotiation 468ms，提交储备 0.917s，10Mbps，stalls 累计 74（旧 49–88 区间内）。
  - 预准备：`replacement_speculative_*` 事件 0 次，两次均为正式 requested 后候选准备，预准备→提交无独立计量，记 F/U（未观察到提前预准备）。
  - HLS 段供给字段已入诊断：segment n=71，arrivalInterval 中位 3818ms（1216–4717），requestToFirstByte 中位 147ms（61–1350），availabilityToRealtimeRatio n=15 中位 2.67（1.85–3.29）；`hlsFirstSegmentWaitMs` 0 次 U。
  - 影子测速：转码稳态约 8 分钟（12:22–12:30）`shadow` 事件 0 次，未见恢复原画（D 末标签「转码 10 Mbps · 528 KB/s」），记 F/U。
  - 四态标签：直连速度「直连 · X MB/s」P、直连已缓冲「直连 · 已缓冲」P、转码速度「转码 10 Mbps · 528 KB/s」P（标识保留）；准备转码态本轮未出现 U。

## 电视四档（《碟中谍4》48:08 续播；0.5s ping 90s；C/D 转码稳态口径待沙盒确认，沙盒拉取暂停）

| 档 | 电视 median/avg/max | NAS med | iPad med | 13 med/丢包 | 截图体积 |
|---|---:|---:|---:|---:|---|
| A 单机 | **51.8**/128.9/1142.3 | 4.2 | 8.9 | 70.5/1.7% | 26.0/23.9 MB |
| B 电视+13 | **62.5**/335.1/1969.2 | 4.1 | 10.5 | 116.7/0% | 16.8→4.4 MB |
| C 三机 | **26.5**/133.6/1516.0 | 4.3 | 11.4 | 90.3/0% | 2.8/3.1 MB |
| D 电视+13 定位 | **27.9**/119.0/1053.6 | 4.3 | 6.5 | 75.7/0% | 3.9/5.6 MB |

对照上轮 median A20.2/B103.5/C20.0/D14.6：A/D 明显变差、B 改善、C 接近；截图体积 A→B→C 阶梯与降档一致，哈希每档两张均不同。移动端：13 B pos 679→769（90 媒体秒），C 起 iPad pos 6991，D 13 定位 50/85/50% 落点 1:54:09/3:14:02/1:54:09 误差 0/−1.3/0 上界 ≤0.48s P，D 末 13 pos 6932 转码 10Mbps。电视降档触发时点/declared 码率需沙盒日志，暂停 U。
- D 转码字幕：HUD 隐藏 9s 后 play/subtitles/unavailable 均不存在；方向键唤出后 `tv.player.play`=暂停、`tv.player.subtitles` 存在、unavailable 不存在（转码路线字幕按钮缺失已修复到可达）。面板/默认轨/关闭/记忆/换片/Menu 暂停待续。

## 守门

- 证书：13 同类 **2 组**（C1/C2 serviceHealth 域名+端口，各 156 次、日志各 5、未分类 0）≤2 P； iPad 0/0/0 P。诊断导出完整性 yes，同 launchID；脱敏 P。
- F-10 iPad：SMB 8/8（85% x=646，误差 −0.5…+2.45s，上界 2.70–4.53s）、DSM 8/8（误差 −0.5/+1.45s，上界 0.50–1.96s）P；字幕轨切换后位置继续推进（hash 恢复 U，pos 推进证）；±15 delta +20/−8。
- 纯自动：13 QualityID=auto 243 处、iPad 175 处 P。登录呈现（电视）暂停；移动端 DSM/Jellyfin 在线进入正常。59pt/±15/deep85 见上 P。

## BLOCKED / U / 副作用 / 偏差

- BLOCKED：iPhone 18 USB；4G 原画；竞品；DSM 自然过期；13 WebDAV 入口缺失（未复测）。
- 暂停待续（电视）：字幕面板全序列、Menu、登录探针、沙盒拉取与电视降档/码率判定。
- U：预准备提前量、影子测速恢复、准备转码标签、hlsFirstSegmentWaitMs、电视短卡顿计数、iPad 音量。
- 断点副作用：F-06 02:07:05；M-01 13 约 01:56:55 后从头至 00:11:19、四档定位至 01:54:09 段；电视《碟中谍4》自 48:08 续播约 15 分钟； iCloud 新增诊断 16/17.txt。13 音量 6% 保持。
- 偏差：继续观看列表变化改走 Jellyfin 搜索开片；M-01 首轮浅断点后补深断点三次；降档独占窗未触发、改由四档窗取证；F-10 前 iPad 重激活（pid 变更）；导航回退循环多次人工终止（不影响计量窗）；电视按用户指令中途暂停。

## 电视续跑（2026-12-26 13:39–14:43，用户通知电视用完后）

- 证据：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-26-tv-resume-adaptive/`。包未重建，沿用 tvOS dylib `b8f66a13` 序列 3320；HEAD `840cbbfa`，dirty 全程 217，探针文件每轮恢复哈希一致（`d3ddcdb1…`），无 git 写操作，未删 SourcePackages，未动 Tailscale，未用禁区样本，未输凭据；13 侧 auth_bad 全 []，无 401/407/冷却。
- 空闲确认 13:39：devicectl 进程无 Nastart/媒体 App，两张截图（间隔 8s）为主页/AirPlay 信息屏，第二张哈希 `2653fa11…` 与装机主页一致，确认无用户播放后占用。收尾 14:43 电视无 Nastart 进程、回主页截图，调试结束、电视释放。

### 四档沙盒判定（续跑前拉取，112,745 字节/322 行，单会话）

- A 单机：原画 3840×1600，supply 51、transcoded 全 0，水位中位 10.74s，demand 中位 40.95Mbps，bufferTransition 仅起播 2 次，无误降档 **P**。
- B 电视+13：会话 +155.5s buffering（水位 0.14s），+160.5s `weakLinkTranscodeRequested`（约 B_START 后 43s、B 档 ping 窗内；transitionCount=2、bufferingSeconds=4.50、lowReserveSeconds=6.00、水位 0.33s、pos 3040.3、demand 38.67Mbps）；+162.3s negotiated（requestedCeiling 12Mbps）→installed gen2（请求后 1.8s）；+185.5s `transcodeRenditionObserved` declared/demand **10.336Mbps**、1920×800，+197s 位置自 3040.4 恢复推进。降档触发与预留一档（12→10.336）**P**。
- C 三机/D 电视+13 定位：转码稳态，supply 81/62 全 transcoded=1，demand 恒 10.336Mbps，videoBitrate 中位 10.67/10.65Mbps，水位中位 5.61/5.60s，bufferTransition 0。C/D 低 ping（26.5/27.9ms）为转码稳态口径确认，与截图体积阶梯一致 **P**。电视短卡顿：全程 bufferTransition 7 次（起播 2、B 档 5、C/D 0）。

### 转码路线字幕 / Menu（13 发夹并发诱发，MI4 断点 00:59:04 起）

- 首会话：+37.0s requested（pos 3941.4、transitionCount=9、bufferingSeconds=3.00、水位 0、demand 52.44Mbps）→+37.8s installed gen2 转码；但此后约 181s 无 renditionObserved/supply 推进，HUD 未隐藏、play 标签「播放」、详情断点未推进，关闭字幕时 +219.1s 再次 negotiated gen3。转码安装后长时间无产出记 **F**（同法失败轮与重进轮 rendition 分别在 installed 后 5.4s/7.1s 出现，非必现；根因 U）。
- 该转码会话内字幕面板可达 **P**：`tv.player.subtitles` 存在、unavailable 不存在；面板 17 行（关闭+subtitle.7–22），默认 `subtitle.16`（简体中英特效·默认）selected=true、关闭 selected=false **P**；显式关闭后关闭项 selected=true **P**。
- Menu 一次关面板（option 不存在、仍在播放器）**P**；再 Menu 退出详情，`tv.play` exists 且 hasFocus=true **P**。
- 同片重进（13 仍并发）：新会话 +14.5s requested→+15.9s installed→+23.0s rendition declared 10.336Mbps/1920×800，pos 3914→4044、水位中位 5.08s，健康转码；面板关闭项 selected=true、subtitle.16 未选，保持关闭 **P**；Menu 关面板、Menu 回详情 tv.play hasFocus=true 再次 **P**。
- 换片不继承：MI4 关闭态下经详情相似行（down×2+right×4）进《变形金刚3》，面板关闭 selected=false、subtitle.4 selected=true **P**；该片为原画路线（面板含字号/位置/延时行、沙盒无 weakLink 事件），转码路线换片记 **U**。随后恢复 MI4 `subtitle.16` selected=true、Menu 回详情 focus=true，字幕状态已还原 **P**。

### 电视登录探针（不输凭据、不提交）

- 启动台 DSM 状态「在线」、无 connectionAction **P**；我的→连接管理焦点链通；更换连接进 DSM 登录呈现：server 存在且 hasFocus=true、登录按钮存在、kindDSM/kindJellyfin 均存在、otpToggle 存在 **P**。
- 切 Jellyfin：server/登录存在、quick connect 存在、otpToggle 不存在 **P**；Menu 返回更换连接 hasFocus=true、再 Menu 返回连接管理 hasFocus=true **P**。DSM 过期态/重连入口仍 **U/BLOCKED**（不制造过期）。

### 偏差 / 副作用 / 未结

- 偏差：首轮 13 prep 导航失败致 TV 首段无并发，中止重跑；一轮探针因 HUD 隐藏中枚举按钮快照失败（continueAfterFailure+轻量 dump 修复）；多轮残留 xcodebuild 排队争电视已清理，期间续跑沙盒原件（41,968 字节，已解析数值如上）被后续会话拉取覆盖，现存同名文件为后续会话 10,013 字节；换片焦点前两轮导航失败，摸清 down×2+right×4 后通过；switch4 轮 xcodebuild 测试通过后收尾挂起被终止（rc 143，Test Case passed 382.7s）。
- 断点副作用：电视 MI4 00:59:04→01:10:38；《变形金刚3》01:21:26 进出未变；13 M-01 01:58:35→02:13:24（并发诱发）。MI4 字幕恢复 subtitle.16。
- 未结：转码首会话无产出停滞根因、转码路线换片、DSM 过期态 U/BLOCKED；18/4G/竞品/13 WebDAV 沿 §24 BLOCKED。电视调试本轮全部结束。
