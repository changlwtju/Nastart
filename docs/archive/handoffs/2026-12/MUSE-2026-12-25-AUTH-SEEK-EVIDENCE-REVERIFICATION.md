# Nastart 鉴权预算/定位坐标/同窗诊断复测报告（2026-12-25）

口径：计时为截图哈希/AX 轮询值，实际 ≤ 报告值；`recover_est` 为位置反推估计。测不到记 `U`，条件未备/自动化未建立记 `BLOCKED`。证据仅 Mac 本机 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-25-auth-seek-evidence/{stageA,iphone13,ipad}`，含 checkpoint、截图/AX/hashpoll、诊断导出 txt。域名/IP/sid 脱敏（只写域名+端口 / IP+端口）。禁区 `video/downloads/interesting` 未使用、未进入；未注入鉴权失败；全程未见 401/407/冷却文案；无 git 写操作，未删 SourcePackages，未动 Tailscale，未输凭据。

## 1. 续签核查、构建、装机

- 开工 10:16 核查：无构建/装机进程（仅 iPad WDA `xcodebuild test-without-building` 10:12、13 tidevice 10:15），描述文件仍 `fb879e09` 到期 2026-12-26 09:58，Debug 包仍 `49d725bf`（04:20）。判定续签未落地、无双控后开工。**偏差披露**：10:31/10:37/10:41 两机 WDA 被外部重启（13 tidevice+iproxy 一度消失、F-06 首轮 restart 段因此作废；WDA runner 备份名含 `pre-renewal20261225-1009`），与 10:00 续签任务同窗，10:42 后两机 WDA 恢复 ready 继续。iPad 装机序列 2272→2320（增量大于单次装机，含续签侧操作）。
- 构建：Mac GUI Terminal，Xcode-26.6，`scripts/xcodebuild_nastart.sh build -scheme Nastart -configuration Debug -destination generic/platform=iOS -allowProvisioningUpdates` + 离线包缓存，derivedDataPath `Nastart-iOS-Install`；10:18–10:19:32 rc=0 BUILD SUCCEEDED（首次 osascript 路径未引号失败一次，修正后重发）。
- 包：SHA-256 `35a357db15a84b587f6210c18e8d58cdcd23c5d5d4ae3e08bd86f64589ba2ec7`，173,248,160 字节，UUID `15182A7C-0D61-369E-8731-998D1422DD1B`，codesign --verify --deep --strict 通过，Team `5436TB5498`，bundle `com.changliwen.nastart` 0.1.0/1；描述文件经 allowProvisioningUpdates 续至 `d1c6bed3`，到期 2027-01-01 10:07 CST。
- 离线单测 817/480 与双平台 Release：用户/Codex 转述，未重跑（交接表未要求重跑）；Release 产物 SHA 与交接文档一致（iOS `d3b7c194…` 10:07）。
- iPhone 13（`00008110-001E543122E0401E`，iOS 16.3.1，DSM 域名+端口）：ios-deploy 保数据覆装 InstallComplete。iPad A16（`00008120-000865400C920032`，iPadOS 27.2.1，DSM IP+端口保留）：devicectl 保数据覆装序列 2320。iPhone 18 本轮不装不验 `BLOCKED`（devicectl unavailable）。

## 2. P0-1 13 受控正常窗 + WebDAV 3/3

- 冷启动 pid 70138，启动台无鉴权/封锁/冷却横幅；刷新后 DSM/Homepage/Jellyfin 均在线。存储与媒体首行 y=126 h=59，Jellyfin 行 y=491 出现。
- dsmFile「浏览文件」根目录列举成功（轮询约 5.8s 见 Backup/docker/home 等），无鉴权文案。**P0 受控窗通过，未触发停测条件。**
- WebDAV（media，2,292 文件）连续 3/3：M-07《杀死比尔》31.61GB M2TS 续播首帧 9.45s（断点约 0:00:54→位置 0:01:08）、从头 3.66s，M-08《百变星君》从头 3.56s；各稳态 40s 卡顿 0、位置 +43–44s。注：首帧慢于 09:10 轮（1.42/1.24/3.67），本轮与 iPad DSM 目录并发操作同窗，如实登记不归因。

## 3. P1-1 iPad CTRL/F-07 返回集、F-03、F-10 可达

- dsmFile video/media/movie 逐层列举成功。movie 目录原生搜索（下拉显形搜索框）依次提交「百变星君」「变形金刚」，均返回「无匹配结果 / 没有符合搜索条件的文件」；滚动收集可见条目（首轮 23 个唯一，后续字母序列表更长）中亦未见 CTRL/F-07。**返回集仍缺两样本，文件层不可达，`BLOCKED`（未修复）**；counts/offset/请求数未取得（诊断导出见 §7，无目录操作计数字段核对）`BLOCKED`。File Station/DS One 同目录对照未做（竞品自动化未建立）`BLOCKED`。
- F-03 碟中谍3 方括号文件夹：「此文件夹为空」，点刷新仍空，真空确认，`BLOCKED`（样本入口问题）。
- F-10《杀死比尔》方括号文件夹→内层→BDMV→STREAM→00001.m2ts 可达起播（从头首帧 3.72s，屏显总长 1:50:43）。自动化偏差：文件行 tap 曾触发重命名弹窗，取消后经详情页「从头播放」起播；长按预览菜单曾遮挡列表，重启 App 后重走路径。

## 4. P1-2 iPad F-10 时间轴（总长 1:50:43，轨道 AX x=73 w=674 h=44）

DSM（dsmFile）tap 各 3 次 + drag 各 1 次：

| 档 | 触点 | 提交目标 | 落点 | 误差 | 恢复 |
|---|---|---|---|---|---|
| tap50 ×3 | 410.0,1017 | 0:55:21 | 0:55:23 | +2s ×3 | 2.89/3.13/2.25s |
| tap85 ×3 | 645.9,1017 | 1:34:06 | 1:33:59 | -7s ×3 | 2.37/2.68/1.71s |
| drag50 | 410.0,1017 | 0:55:21 | 0:55:23 | +2s | 4.0s |
| drag85 | 645.9,1017 | 1:34:06 | 1:33:59 | -7s | 3.51s |

判定：50% 误差 ≤5s、恢复 ≤8s `P`；85% 由旧包 +51s 收敛至恒定 -7s，仍超 ≤5s 门槛 2s，记 `F`（量级大幅改善，落点三次一致疑关键帧/索引吸附，待同窗 trace 归因）。字幕切换本轮未在 F-10 重测 `U`。

SMB（我的 SMB，海报墙同一样本，从头首帧 5.75s，屏显总长 AX 未取得 `None`）：tap50/tap85 各 3 次均不 seek（位置正常推进 0:01:06→0:03:17）；drag50 落 0:08:58、drag85 落 0:14:39，误差 -2783/-4767s。**SMB tap 生效门槛未达 `F`**，与旧包一致。

## 5. P2-1 iPad M-01 / P2-2 13 F-06、F-01

- iPad M-01《指环王1》128.8GB Jellyfin：起播首帧 7.67s（无续播断点，从头口径）；deep50 tap ×3 触点 410,1021、目标 1:54:09、落点 1:54:10（误差 +1s），恢复 1.91/1.23/1.65s（门槛 ≤1.3s 仅 1/3，旧包 3.79s 改善）；±15 恢复 1.75/1.51s；90s 稳态卡顿 0、位置 +93s；设置菜单播放速度/画面比例/屏幕方向，无画质选择器（纯自动 `P`）；诊断 `playMethod=directPlay`、route 本地 Range（见 §7）。续播 ≤3.5s 门槛本轮无断点未验 `U`。
- 13 F-06《碟中谍6》73.92GB：续播 13.36s（断点 01:22:02，WDA 中途被续签重启、该轮 restart 段作废）/ 8.36s（断点 00:11:58）；从头 5.11s；+15/-15 0.84/0.75s；deep85 drag 触点 626,243 目标 2:05:17 落 2:05:12（误差 -5s，旧包恒 +82s，已收敛至门槛内）恢复 4.43s；deep50 落 1:13:44（+2s）恢复 3.77s；90s 稳态卡顿 0；字幕切换约 0.92–0.99s、音轨约 0.94–1.04s，原轨已恢复；新断点续播 4.51s；无崩溃/退出。续播 ≤8s 门槛两样本均超（13.36/8.36，与 iPad 并发同窗）记 `F`/观察项。
- 13 F-01《指环王1》：起播 6.5s、从头 5.85s（≤10s `P`）；±15 哈希 15.2/5.2s、位置正常推进（暗场口径 `U`）；90s 稳态卡顿 0（旧包 60s 卡顿 1 次 5.4s 未复现 `P`）；PGS 字幕切换约 0.87–1.08s、音轨约 0.87–0.96s；新断点续播 3.84s；无退出。
- t0《功夫》：断点 00:30:24 续播首帧 2.53s 落 0:30:26，精确 `P`（全序列其余段见证据日志）。

## 6. P2-4 布局/手势与音量

- 13 存储页首行连续三次冷启均为 y=126 h=59，位移 0，Jellyfin 行三次均 y=491 出现（旧包不一致未复现）`P`。横屏/大字号未测 `BLOCKED`。
- iPad 字幕末行 50/42pt 间隙本轮未重测 `BLOCKED`（不以旧结果填充）。
- 音量：13 控制中心结束回读 0%、亮度 38%（自动）；面板竖拖未做（禁用音量手势口径保持）；用户原值未知、待用户重置，不得视为已恢复。iPad 控制中心 WDA 打不开，音量/亮度未记录未改动 `U`。

## 7. P2-3 诊断导出（我的 → 帮助与关于 → 开发诊断 → 本次启动 → 导出）

- 13：导出 txt 成功保存至 iCloud 并同步 Mac 取回（46 行/7,282 字节）；本次启动 34 条、警告 3、错误 0，`launchCertificateWarnings=2`（同类 ≤2 `P`）；鉴权路径字段齐（authenticationGeneration/Stage、method=login、Route=external、target 脱敏）；无播放事件，trace/playMethod/buffer/Range/w0 等按样本适用性记 `U`。复制后 WDA 剪贴板接口仍 404（旧问题），文件出口可用。
- iPad：导出 txt 成功（保留两者，853,929 字节，1,000 条、警告 5、错误 0，`launchCertificateWarnings=0`）；字段齐：playbackTraceID、route/playMethod=directPlay、buffer gate、Range、queue、seek_input_boundary（trackWidth=674 与 AX 一致）、elapsedMs、Reader `w0=0`；`windowBytes`、`indexCacheHit` 计数 0，未取得记 `BLOCKED`。诊断内地址/账号已脱敏（`<redacted>`）。

## 8. 不得回退逐项

1. 纯自动画质：iPad 设置菜单无选择器 + 诊断 directPlay，`P`。
2. M-07 31.61GB M2TS：13 WebDAV 稳态 40s×2 卡顿 0、iPad DSM 起播/seek 正常，`P`（90s 口径本轮为 40s，如实登记）。
3. 4G 原画直连：`BLOCKED` 未验。
4. 13 WebDAV Wi-Fi 3/3：达成，`P`（首帧慢样本登记 §2）。
5. t0 断点：《功夫》续播落点 +2s，`P`。
6. DSM 列举：方括号空态/同级文件/F-10 嵌套列举 `P`；CTRL/F-07 返回集仍缺 `BLOCKED`；119/408 现场未观察 `U`。
7. seek 标识与队列：`playback.seek.forward15/backward15` 两机可点按（13 F-06/F-01、iPad M-01）；13 SMB/FTP 队列 ±15 本轮未补 `BLOCKED`。
8. BD ISO UDF 缓存：本轮未重测，`indexCacheHit` 诊断未取得，`BLOCKED`。
9. F-06/M-01/F-01：见 §5；F-06 无崩溃、deep85 误差收敛；M-01 deep50 改善未达门槛；F-01 稳态 0。
10. F-02 PGS / M-02 切轨：F-01 PGS 约 1s、F-06 音轨约 1s，`P` 量级；F-02/M-02 本体未重测 `U`。
11. 59pt/字幕/音量：59pt `P`；字幕间隙 `BLOCKED`；音量回读 0% 保持。
12. 鉴权与诊断：正常窗无 401/407/冷却；冷却零请求/持久化未注入验证（故障注入只在夹具，离线转述）；Reader w0=0；windowBytes 未取得 `BLOCKED`。
13. 竞品与 18：竞品配对 `BLOCKED`；18 已装未验状态不变（本轮未装新包，仍 `49d725bf`）`BLOCKED`。

## 9. 偏差、副作用、BLOCKED 明示

- 偏差：续签同窗重启 WDA（§1）；iPad 目录长按预览/重命名弹窗、SMB 退出自动化失败改 terminate；13 F-01 ±15 暗场哈希口径；两机并发操作可能影响首帧/续播慢样本，未做隔离复跑。
- 断点副作用：M-07/M-08、F-06（→01:17:13 后继续推进）、F-01（→00:04:11）、M-01 iPad（→01:57:14）、F-10 DSM/SMB、《功夫》断点均被推进/覆盖，明细见各 results/hashpoll；字幕/音轨原轨已恢复；诊断文件已保存至用户 iCloud（Nastart-Diagnostics.txt / Nastart-Diagnostics 2.txt）未删除。
- BLOCKED：CTRL/F-07 返回集与 counts/offset、SMB tap seek、F-10 DSM 85% 误差门槛、M-01 deep50 门槛与续播口径、F-06 续播门槛、4G、竞品、18、BD ISO indexCacheHit、windowBytes、13 SMB/FTP 队列、横屏/大字号、iPad 字幕间隙、iPad 音量回读。
