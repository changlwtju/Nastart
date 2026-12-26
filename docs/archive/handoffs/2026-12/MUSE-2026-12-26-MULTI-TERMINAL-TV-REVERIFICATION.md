# Nastart 真机复测报告 — 多终端与电视接续（2026-12-26 01:20 简报）

- 交接：`CODEX-2026-12-25-MULTI-TERMINAL-AND-TV.md`；旧包电视 ping 中位 266/777/928/677 ms。
- 证据：Mac 私有目录 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-26-multi-terminal-tv-reverify/{stageA,iphone13,ipad,tv,ping,scripts}/`（113 MB）。
- 离线结论转述：双端无签名 Release、13 模拟器 614 单测含 2 跳过+3 UI、iPad 5 单测+4 UI、电视 31 单测+8 UI、夹具验证已由 Codex 完成，本轮未重跑。
- 计时口径：AX 为位置推进至断点+2 媒体秒轮询上界；内部为同启动诊断 `t4MinusT0Ms`。两列各自验收，13 ≤8 秒、iPad ≤3.5 秒。

## 包与装机

- 工作树 HEAD `840cbbfa`，dirty 210 项（构建前/后实测一致），全程无 git 写操作、未删 SourcePackages、未动 Tailscale、未用禁区样本。
- iOS 常规签名 Debug（Xcode-26.6，GUI Terminal 01:23:38–01:24:28 rc=0）：二进制 SHA-256 `eb626f03b04e378395a13ea50c81339b3365d48d09baade9085c17c9ff68e6f3`，173,899,024 字节，UUID `7BA79163-5179-39B9-9185-C4317D2A354D` (arm64)，`com.changliwen.nastart` 0.1.0/1，codesign deep/strict 通过，描述文件至 2027-01-01 10:07:39 CST。
- tvOS 常规签名 Debug（Xcode.app，GUI Terminal 01:24:28–01:25:04 rc=0）：启动二进制 SHA-256 `9bed8f696d3ee09558bd7760ba6288a6551f08b29e2fdfa4a169eb360526f228`，92,224 字节，UUID `5648191F-7505-3352-8609-0F9CD4A2B037`；实际代码 `NastartTV.debug.dylib` SHA-256 `57b01a8fe54743f456f58683898d563ba6127789eb8eac7bee751fd783607384`，77,180,400 字节，UUID `7C7EA157-AD25-3944-98E6-6F101991E615`；`com.changliwen.nastart.tv` 0.1.0/1，codesign deep/strict 通过，描述文件至 2027-01-01 10:07:35 CST。
- iPhone 13（iPhone14,5，iOS 16.3.1，USB）：ios-deploy 指定设备保数据覆装 InstallComplete rc=0；冷启动 pid 71361、launchID `29AB2A79`（01:26:38），DSM/Jellyfin 在线，诊断 Route=external（域名+端口保持）。
- iPad A16（iPad15,7，iPadOS 27.2.1，USB）：devicectl 保数据覆装 rc=0，databaseSequenceNumber 2360→2376；冷启动 pid 13233、launchID `FA0F68E5`（01:26:55），DSM 在线，诊断 Route=lan（IP+端口保持）。
- Apple TV 4K（AppleTV14,1，tvOS 27.2，Wi-Fi）：devicectl 保数据覆装 rc=0，databaseSequenceNumber 3128→3152；冷启动 pid 5996，主页截图 3840×2160、哈希 `a2e63d69a5dc81b1`，继续观看行可见。独占测期间电视进入隔空播放待机屏，02:02 重新激活同一 pid 回主页，截图哈希与冷启动一致。
- iPhone 18：BLOCKED，未装未验，等 USB 窗口九项。
- 全程单次正常受控鉴权窗：各 check_auth auth_bad 均 []，诊断 responseStatusCode 仅 200/206，无 401/407/冷却停测，未注入鉴权失败、未重复登录。

## 方法偏差（显式披露）

1. 顺序偏差：本子任务无实体遥控确认通道，无法确认用户已按 Select，故先在电视空闲时完成独占续播档，电视四档与 Menu/字幕/登录/DSM 三态登记 BLOCKED 待遥控，不假装已测。电视已恢复主页就绪（见末节最小步骤）。
2. 电视继续观看首项实测为《碟中谍7：致命清算（上）》（已观看 86 分钟），第二项《变形金刚3》；《碟中谍4》不在首屏前两项。起播前须先在继续观看行定位到《碟中谍4》再 Select 一次，不能盲按首项。
3. M-01 服务器断点已不在上轮 01:55 段：13 起始 03:16:13、iPad 起始 03:16:44（上轮多终端 seek85 副作用延续）。正式三次在当前断点逐次推进的断点上测，逐次断点见表。
4. 元素级 AX bundle 口径沿用上轮（全树 AX 播放器内不可行）；AX 轮询窗约 36.9 秒，未达 +2 秒记 None/>36.9，内部 t4 给出实际到达。稳态 hash_samples=0，以位置推进+速度标签+诊断为准。
5. iPad 音量回读 U：控制中心手势开成应用切换器，未重试，未改动；13 音量测前/测后均回读 6%（原值未知保持低，未用面板竖拖）。
6. 13 诊断导出文件选择器需手动补点「移动→保留两者」才落盘（脚本原 DOCPicker 按钮名未命中），原文件哈希双端一致。
7. 电视沙盒诊断起播前拉取失败：`Library/Caches/NastartPlaybackEvidence.log` 不存在，devicectl CoreDeviceError 7000。文件应在起播后生成，待遥控起播后同窗拉取。

## 电视多终端四档（BLOCKED 待遥控）

| 档 | 旧包 ping 中位 | 本轮 |
|---|---|---|
| 电视单机 | 266 ms | BLOCKED |
| 电视+13 | 777 ms | BLOCKED |
| 三机 | 928 ms | BLOCKED |
| 电视+13 定位 | 677 ms | BLOCKED |

- 空闲对照（同窗 0.5 秒 ping）：01:28 电视 avg 21.3/median 9.8/max 85.4 ms、丢包 0%，NAS median 4.4、iPad median 6.6、13 median 84.8（丢包 1.7%）；02:01 电视 avg 23.0/median 11.0/max 115.3 ms、丢包 0%。空闲链路正常，饱和只在播放时出现（与旧包归因一致）。
- bufferTransition 两端对拍：电视端 BLOCKED（无起播、无沙盒文件）；移动端诊断含 bufferTransition（13 共 54 处、iPad 24 处）已保全，待电视起播后同窗对拍。
- Menu 返回焦点、字幕默认与关闭记忆、两种登录、DSM 三态：均 BLOCKED 待实体遥控真实媒体实测；模拟器合成片结论不替代真机登记。

## iPhone 13 F-06《碟中谍6》73.92GB，总长 02:27:24，独占串行，域名+端口

初始断点 02:05:18。造 00:36 段后断点 00:36:36；造 02:05 段后断点 02:05:17。

| 段 | 次 | 断点 | AX 上界 | 内部 t4−t0 | t3−t0 | ≤8s |
|---|---|---|---|---|---|---|
| 00:36 | 1 | 00:36:36 | >36.9 未达 | 37733 ms | 16238 | F |
| 00:36 | 2 | 00:36:42 | 20.93s | 20573 ms | 6077 | F |
| 00:36 | 3 | 00:36:50 | 16.75s | 16146 ms | 4951 | F |
| 02:05 | 1 | 02:05:17 | >36.9 未达 | 40570 ms | 21863 | F |
| 02:05 | 2 | 02:05:20 | 14.45s | 13682 ms | 6193 | F |
| 02:05 | 3 | 02:05:22 | 28.12s | 27630 ms | 21799 | F |

- 两段各三次 AX/内部全 F，未达上轮 e0a103f4 包 00:36 段内部 3/3 ≤8s 的水平，与 caa7d1c9 包全 F 同形态；新包早期降档/预读控制未在独占窗把 13 公网续播拉回 8 秒内。诊断含 bitrateFallback 10 处、stallActive=yes 96 处、directPlay 起播后降档转码存在，仍慢推进。
- deep85 两次：轨道 x=130 w=584，实发 x=626.4，落点 2:05:17，误差 −0.4 秒，上界 0.50/0.61 秒，P。±15：forward +16、backward −15，P。
- 90 秒稳态：位置 2:05:20→2:06:39 推进 79 秒（非满速，约 11 秒停滞量级），速度标签 6.1/6.6/1.3 MB/s，无崩溃，稳态 F（推进不足）。
- 59pt 存储首行 y=126 h=59，P。

## iPhone 13 M-01《指环王1》128.8GB 三断点，域名+端口

| 次 | 断点 | AX 上界 | 内部 t4−t0 | t3−t0 | ≤8s |
|---|---|---|---|---|---|
| 1 | 03:16:13 | 16.88s | 16660 ms | 5664 | F |
| 2 | 03:16:24 | 16.73s | 16365 ms | 3862 | F |
| 3 | 03:16:36 | 16.35s | 16198 ms | 5902 | F |

## iPad M-01 三断点，IP+端口局域网

| 次 | 断点 | AX 上界 | 内部 t4−t0 | t3−t0 | ≤3.5s |
|---|---|---|---|---|---|
| 1 | 03:16:44 | 4.80s | 4175 ms | 2177 | F |
| 2 | 03:16:53 | 3.50s | 3828 ms | 1830 | AX 临界 P / 内部 F |
| 3 | 03:17:01 | 4.56s | 4150 ms | 2220 | F |
| 附加 | 03:17:09 | 4.29s | 3734 ms | 1838 | F（deep 前置） |

- deep50 三次：实发 (410,1021)，落点 1:54:09 误差 0，上界 0.55/0.40/0.63 秒，≤1.3 秒 P。±15 生效。90 秒稳态推进 92 秒、卡顿 0、速度 30.4 MB/s→已缓冲，P。
- iPad 内部 t4 3734–4175 ms，仍超 3.5 秒门槛，与上轮 3656–3860 ms 同量级未改善；t4−t3 约 1.9 秒恒定，t3 1830–2220 ms。

## 证书与诊断原文件

- iPhone 13 原文件 1,195,557 字节，SHA-256 `97c344cbfe6856d7fabdb5f30dc71923224a207ec2b52a51eff3291ebb9748d6`（设备导出与 Mac 副本一致）：schema=2、尾标 diagnosticExportComplete=yes 同 launchID `29AB2A79`；证书同类 2 组（C1/C2 均 pinMismatch、serviceHealth 阶段），发生次 132、日志行 4、未分类 0。**同类 ≤2 门槛 P**（上轮头行 10 且组行缺失，本轮格式与计数均修复）。resumeRangeCoverage observed、retired 0，各正式 trace Range 行 39–68、omitted 0、stop=t4_resume_plus_two。
- iPad 原文件 979,684 字节，SHA-256 `16e9bc3879ad13a295b00ae0f78fedf854eade2517c73b17f7344955a1008854`：schema=2、尾标同 launchID `FA0F68E5`；证书 0/0/0 P；Range 行 35–39、omitted 0。
- 脱敏：两文件 NAS/URL/地址均 redacted，无明文入口，P。Reader 窗口本轮 notObserved（无 SMB/ISO 仪器化 trace），登记 U 不假装。

## BLOCKED / U / 断点副作用

- BLOCKED：电视四档多终端、bufferTransition 电视端、沙盒诊断起播后拉取、Menu 焦点、字幕默认/关闭记忆、两种登录、DSM 三态（均待实体遥控）；iPhone 18 九项；4G、竞品、WebDAV/M-07、F-10、队列、横屏/大字号本轮未跑保持原状态。
- U：电视短卡顿计数、iPad 音量、Reader 窗口、画质选择器 UI 逐项。
- 断点副作用：F-06 最终 02:06:40；M-01 13 至 03:16:44、iPad 经 deep50/±15/稳态至约 1:56 段；iCloud 新增 Nastart-Diagnostics 9.txt（13）、10.txt（iPad）。13 音量回读 6% 保持，iPad 音量未改。两机结束 Nastart 前台同 pid，电视主页就绪 pid 5996。

## 需用户配合（最小步骤）

电视已在主页、继续观看行可见。请先用遥控在继续观看行定位到《碟中谍4》（首项是《碟中谍7》，不要盲按），确认焦点在《碟中谍4》后回复就绪，再按一次 Select 起播；起播后不要按 Menu。后续同窗采单机/+13/三机/+13 定位四档 ping、截图哈希、位置推进、沙盒诊断拉取，再另约 Menu/字幕/登录/DSM 三态。

## 四档并发 XCUITest 实测 + 字幕/登录/DSM（2026-12-26 04:21–05:15，用户 04:20 指令）

证据：Mac `~/Library/Application Support/Nastart/DebugEvidence/2026-12-26-tv-fourtier/`（`orch3.log`/`orch.json`/`uitest-fourtier.log`/`uitest-login.log`/`uitest-restore16.log`/`ping/`/`tv/`/沙盒两份同哈希 101,940 字节）。开工 04:21 电视截图为隔空播放待机屏（非用户手动播放）；13 域名+端口、iPad IP+端口入口未改；全程无 401/407/冷却；18 BLOCKED 等 USB。探针临时插入 `TVLaunchTests.swift`，跑完恢复哈希一致，dirty 全程 211。签名构建走 GUI Terminal；四档与恢复字幕两次 xcodebuild 在测试 passed 后 teardown 挂起数分钟，人工终止进程（rc 143，日志内 Test Case passed），登录 rc 0。

### 四档 ping（0.5s 间隔、每档 90s；median/avg/max ms，丢包）

电视《碟中谍4》XCUITest 自动起播保持播放；13/iPad《指环王1》M-01 断点 01:56:05 续播。截图在 ping 窗后单独采（传输占链路，耗时 1.6–8.2s/张单列），ping 窗与截图窗错开。

| 档 | 条件 | 电视 median（旧包） | 电视 avg/max | NAS median | iPad median | 13 median/丢包 |
|---|---|---:|---:|---:|---:|---:|
| A 单机 04:41:52 | 移动端停详情 | **21.9**（266） | 49.6/477.6 | 4.3 | 7.0 | 78.1/0% |
| B 电视+13 04:43:51 | 13 续播 | **433.2**（777） | 392.0/988.0 | 3.3 | 6.2 | 603.6/1.1% |
| C 三机 04:47:42 | +iPad 续播 | **22.2**（928） | 54.5/383.4 | 4.3 | 8.0 | 77.9/1.1% |
| D 电视+13 定位 04:50:28 | iPad 已退出，13 50%→85%→50% | **19.2**（677） | 60.4/595.1 | 3.9 | 6.6 | 63.2/0% |

判定边界：A 单机远低于旧包；B 加入 13 后电视/13 同步大幅升高，13 仍是主要竞争源（发夹路线）。C/D 回落到单机量级**不能**写成原画并发已修复——沙盒证明电视已在 B 档弱链路降档转码（见下），C/D 是转码稳态；电视截图体积 A 19.1/25.1MB → B 4.1/4.4MB → C 3.7/4.3MB → D 2.2/2.2MB 与降档一致（暗场/复杂度为次要可能）。每档两张截图哈希均不同（A `abac4478…`/`60f35dd0…`、B `168e70af…`/`db0729d1…`、C `d9a42de9…`/`f2105ff6…`、D `bb0ecba0…`/`adacfe94…`），只证明采样时刻画面变化；电视短卡顿次数无可靠计数，记 U。截图 OCR 无文字（电影画面）。

### 位置推进（移动端）

- 13：B 起播首次位置 1.85s（断点 6965s；采样曾现 pos=0 为初始 timeline 值，非真实回退）；B 末 04:45:39 位置 7037s（推进 72 媒体秒/约 111s 墙钟，明显停滞），速度 4.8MB/s；C 末 7268s「已缓冲」（231/约 231s 满速）；D 定位 50% 落点 1:54:09、85% 3:14:02（误差 −1.3s）、再 50% 1:54:09（误差 0），AX 上界 0.37–0.5s 全 P；D 末 6929s、5.6MB/s，05:03 退出播放器。断点副作用：服务器断点可能已更新至约 6929s 附近。
- iPad：C 起播首次位置 2.46s，起播采样 6969s/42.0MB/s；C 末 7075s「已缓冲」（约 106/105s 满速）；D 前退出成功。断点副作用约 7075s 附近。
- 电视：各档 reveal 播放键标签均为「暂停」（播放中），Menu 退出后焦点回 `tv.play`「立即播放」P（四档结束、字幕重进、恢复字幕三次一致）。

### 沙盒诊断（电视 `Library/Caches/NastartPlaybackEvidence.log`，480 行）

- 会话一（四档）：A 档 supplySample 190 条、bufferTransition 0、bufferedAhead 中位 11.47s/最小 4.12s、demand 中位 25.4Mbps、reserve 16s；B 档 bufferTransition **15 次**（04:44:19–04:44:54 约 35s 内 buffering 反复 1↔0，bufferedAhead 0.08–0.98s，demand 32–62Mbps，reserve 16→30→60s），随后 `weakLinkTranscodeRequested`（约 04:44:55，B ping 窗末段）+ reset/decoderCloseComplete×2。**转码后会话一再无 supplySample/bufferTransition**（直至退出 teardown），C/D 两档电视码率/缓冲无打点证据——转码路由未纳入证据打点，记缺口。
- 会话二（字幕重进）：supplySample 113 条、bufferTransition 4（起播 1 次、约 53s 后 1 次，均 0→约 1.5–1.8s 恢复）、demand 中位 15.8Mbps（低于会话一 A 档，与转码/降档流一致，字幕轨标签亦为短名）。
- teardown 两会话完整：finish→stopScheduled→closeRequested→stopBegin→resetBegin→resetUIComplete→stopUIComplete→decoderCloseComplete×2，毫秒级顺序正常。
- 移动端 bufferTransition 两端对拍：本轮未导出 13/iPad 诊断（避免 iCloud 新增文件与导航副作用），记 U；电视端 B 档 15 次与 13 位置停滞同窗，方向一致但无移动端打点对拍。

### 字幕默认与关闭记忆 P

- 默认：面板 17 行（关闭 + 16 条 PGSSUB），`subtitle.16`「Chs/SUP 简体中英特效 … 默认」selected=已选择，其余未选——默认字幕已生效（旧包无默认问题已修复，真机确证）。
- 显式关闭后 Menu 退出、重新起播再开面板：「关闭字幕」selected=已选择，关闭记忆 P；字号标准/位置标准/同步重置选中正常。
- 副作用与恢复：探针恢复段误选首条 `subtitle.7`（Eng）；随后专项探针（05:08–05:15）复核 .7 已选、改选回 `subtitle.16` 并确认 selected、Menu 退出焦点回 `tv.play`，测试 passed。当前该片显式选中 .16（与原默认轨一致）。

### 登录呈现与 DSM 三态

- DSM 在线态 P：启动台 `tv.nas.connectionStatus` 标签「在线」，`tv.launchpad.connectionAction` 不存在（在线无重连入口，符合预期）。
- 连接管理：我的→连接管理焦点可达；`tv.connections.add` 标签「更换连接」默认聚焦。
- DSM 登录呈现 P（只验呈现/焦点，未输凭据、未提交）：`tv.server` 默认聚焦，`tv.login`「登录」frame 正常，DSM/Jellyfin 分段齐，OTP toggle 存在、OTP field 未展开。
- Jellyfin 登录呈现 P：切 kind 后快速连接入口存在、OTP toggle 不存在（与 DSM 区分）、登录按钮 frame 正常；Menu 返回焦点回「更换连接」，再 Menu 焦点回连接管理入口，均 P。
- DSM 过期态/过期后重连入口：真机当前在线，无法在不注入凭据/不制造过期的前提下观察，记 **U/BLOCKED**（离线夹具不替代真机过期态）。

### BLOCKED / U / 副作用

- 18 BLOCKED 等 USB；iPad 音量 U（未读、未改）；13 音量测前/测后均回读 6%（亮度回读 6%→2%，疑自动亮度，未手动改）；13 控制中心关闭手势曾落到 SpringBoard，已恢复 Nastart 同进程。
- 电视短卡顿次数 U；C/D 转码后电视码率/缓冲打点缺失 U；移动端 bufferTransition 对拍 U；DSM 过期态 U/BLOCKED。
- 断点副作用：13 约 6929s、iPad 约 7075s、电视《碟中谍4》多次起播/退出断点已更新；字幕显式选中 .16（同原默认）。
- 最终状态：电视停《碟中谍4》详情、`tv.play` 聚焦；13/iPad 已退出播放器；无 401/407/冷却；dirty 211，探针文件已恢复原样。
