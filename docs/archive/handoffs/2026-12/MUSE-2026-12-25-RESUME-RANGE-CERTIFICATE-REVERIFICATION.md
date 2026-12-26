# Nastart 真机复测报告 — 续播 Range 与证书分类（2026-12-25 19:22 简报）

- 交接：`CODEX-2026-12-25-RESUME-RANGE-CERTIFICATE-FOLLOWUP.md`；上一轮包 `e0a103f4`。
- 证据：Mac `~/Library/Application Support/Nastart/DebugEvidence/2026-12-25-resume-range-certificate/{stageA,iphone13,ipad}/`。
- 计时口径：AX 为位置推进至断点+2 媒体秒轮询上界；内部为同启动诊断 t4−t0。两列各自验收。

## 包与装机

- 工作树 HEAD `840cbbfa`，未提交 200 项（19:24 实测，上轮 198，新增为交接/矩阵等文档），全程无 git 写操作、未删 SourcePackages、未动 Tailscale。
- GUI Terminal 构建 19:24:26–19:25:15 rc=0。包 SHA-256 `caa7d1c9e44fea0ff5431c79e32c4ec186cc68a141a7e4c27d649edd256b0779`，173,618,288 字节，UUID `EC363DF9-4699-3CF9-8EBA-3CA835621DF1` (arm64)，`com.changliwen.nastart` 0.1.0/1，Team `5436TB5498`，codesign deep/strict 通过，描述文件到期 2027-01-01 10:07:39 CST。
- iPad A16（iPad15,7，iPadOS 27.2.1，USB）：devicectl 保数据覆装 19:25:40 rc=0，databaseSequenceNumber 2360（上轮 2352）。DSM 保持 IP+端口。冷启动 pid 13056，launchID `148A1DB1`（19:26:59），DSM 在线，同启动贯穿全程。
- iPhone 13（iPhone14,5，iOS 16.3.1，USB）：ios-deploy 保数据覆装 InstallComplete rc=0。DSM 保持域名+端口（Route=external）。冷启动 pid 70915，launchID `B7E3BF5B`（19:26:35），同启动贯穿全程，无崩溃（pid 不变）。
- iPhone 18：BLOCKED，未装未验，旧描述文件 2026-12-26 09:58 到期，九项待 USB 窗口。
- 全程单次正常受控鉴权窗：各 check_auth auth_bad 均 []，诊断 httpStatus 仅 200/206，无 401/407/冷却，未注入鉴权失败、未重复登录、未用禁区样本，未触发停测。

## 方法偏差（显式披露）

1. 沿用元素级 AX bundle（seek+duration visible/enabled/rect/value/label 确认后立即触控），全树 AX 播放器内 >100s 不可行（上轮已证）。bundle 13 约 0.6–1.6s、iPad 约 0.67–1.05s；HUD 间歇 tries 逐次记入 json（iPad F-10/M-01 prep 普遍 1 次，属 HUD 切换非 seek 失败）。
2. 13 F-06 00:36 段与造段 trace 被诊断 1000 条环形记录轮换出导出范围（导出最早 trace 为 19:32:47 的 02:05 段），00:36 内部 t0–t4 记 U，仅 AX 口径判定；02:05/M-01 内部齐。
3. 13 诊断头行 `launchCertificateWarnings=10` 后无 Events/LogEntries/Unclassified 字段，且无 certificateWarningGroup 行、无 resumeRangeEvidence 覆盖行，与 iPad 同包导出格式不一致；同类数按头行记 10，发生次/日志行数记 U（见证书节）。
4. iPad M-01 首轮导航自动化失败（back_to_storage 打转、continue 未找到，作废），修复启动台「存储与媒体」入口后重跑成功；DSM F-10 首轮深度导航少一层嵌套文件夹失败，续跑脚本补层后成功，播放按钮名实为「从头播放」。均为自动化事故，非产品失败。
5. 从头对照：F-10/ISO/SMB 均为从头播放样本；F-06/M-01 从头未单独跑（避免覆盖正式断点），已打开同段 seek 以 deep85/deep50 登记。从头续播对照记 U。
6. 稳态 hash_samples=0（截图哈希未采样到有效帧），以位置推进+速度标签+诊断 bufferTransition 为据，口径登记。

## iPhone 13 F-06《碟中谍6》73.92GB，总长 02:27:24，独占串行，域名+端口公网 Range

初始断点 02:06:54。造段：续播后 seek 至 00:36 段，退出断点 00:36:38。

| 段 | 次 | 断点 | AX 上界 | 内部 t4−t0 | ≤8s |
|---|---|---|---|---|---|
| 00:36 | 1 | 00:36:38 | 22.36s | U（轮换） | F |
| 00:36 | 2 | 00:36:42 | 13.20s | U | F |
| 00:36 | 3 | 00:36:46 | 18.38s | U | F |
| 02:05 | 1 | 02:05:17 | >36.9s 未达+2s | 无 t3/t4（trace B085B600，t1 228ms，t2−t1 465ms） | F |
| 02:05 | 2 | 02:05:17 | >36.7s 未达 | 无 t3/t4（576040E6，t1 180，t2−t1 262） | F |
| 02:05 | 3 | 02:05:17 | >37.2s 未达 | 无 t3/t4（42DABBBC，t1 254，t2−t1 525） | F |

- 位置在断点冻结：02:05 三次 37s 内位置恒 7517s；00:36 段约 13–22s 才推进 2s。遥测 stallActive=yes、bufferedAheadSeconds=0、bytesRead 约 3.78–3.80MB 后停滞，上游估算码率约 5.46Mbps（42DABBBC）。期间引擎自动降档/切轨重启（bitrateFallback 转码 trace 9880A704/9A376C97/5C196253，t2 首字节 5.4–6.3s，httpStatus=200；sourceTrackSwitch trace 多条），仍未恢复推进。
- deep85 两次（造段+测量）：轨道 x=130 w=584，实发 x=626.4，落点 2:05:17，误差 −0.4s，上界 0.37/0.46s，P（位置冻结使落点恒定，恢复口径为 AX 位置到达，非画面推进）。
- ±15：forward 7517→7532（+15），backward 7533→7518（−15），标识生效 P。
- 90s 稳态：位置推进 0s（2:05:18 恒定），速度标签 243/556/522 KB/s，stall_count hash 口径 0 但位置零推进，稳态 F。无崩溃。

## iPhone 13 M-01《指环王1》128.8GB 三断点

| 次 | 断点 | AX 上界 | t4−t0 | t3−t0 | t4−t3 | ≤8s |
|---|---|---|---|---|---|---|
| 1 | 01:55:20 (4EED6725) | 18.38s | 17972ms | 13570 | 4402 | F |
| 2 | 01:55:22 (6BE70987) | 18.45s | 17982ms | 11087 | 6895 | F |
| 3 | 01:55:24 (100700AA) | 15.35s | 14942ms | 9646 | 5296 | F |

- t1 178–289ms、t2−t1 309–545ms（首字节快），长耗在首帧前读包与首帧后回填：open 373/1438/1606ms，streamInfo 750/313/235ms，initialSeek 3700/3752/2580ms，首视频包 5031/5755/4575ms，首关键包 PTS 距目标约 0.8/0.5/0.3 媒体秒，丢弃 18/10/8 帧，路由约 11.3/7.9/8.0MB，readyToClock 12020/8715/7008ms。
- 逐 Range：每 trace 上游发起 18、结束 23–25、取消 8；正文窗 bytes/elapsed 约 2.9–9.9MB/2.0s（约 1.5–5MB/s 量级），与 iPad 同窗 85–93MB/2s 差一个数量级。NAS 净吞吐无同窗只读取证，记未知；供给口径为上游正文窗。
- 13 SMB LAN 对照《百变星君》从头+seek50：落点 0:45:11 误差 −0.5s 上界 0.55s，P。LAN 路径正常，停滞集中于域名+端口公网 Jellyfin 路径。

## iPad M-01 三次续播（LAN IP+端口）

| 次 | 断点 | AX 上界 | t4−t0 | t3−t0 | t4−t3 | ≤3.5s |
|---|---|---|---|---|---|---|
| 1 | 01:55:28 (83B252AC) | 4.44s | 3703ms | 1805 | 1897 | F |
| 2 | 01:55:36 (397DDEF5) | 4.64s | 3860ms | 1951 | 1909 | F |
| 3 | 01:55:44 (1059CCDF) | 3.68s | 3656ms | 1665 | 1991 | F |
| 附加 | 01:55:51 (ECA25DAD) | 3.39s | 3449ms | 1551 | 1898 | P（非正式三次） |

- t1 167–170ms、t2−t1 227–318ms；open 77/175/88ms，initialSeek 374/477/222ms，首视频包 637/794/856ms，丢弃 16/18/19 帧，路由 7.4/11.1/8.6MB。t4−t3 恒约 1.9s，t3 需 ≤约 1.6s 才达门槛，本轮 t3 1665–1951ms。
- 逐 Range 证据 observed：每 trace rows 37、omitted 0、stop=t4_resume_plus_two；上游发起 18、结束 17、取消 4，正文窗峰值约 85–93MB/2s。
- deep50 三次：实发 (410,1021)，落点 1:54:09 误差 0，上界 0.55/0.42/0.57s，≤1.3s P。prep20 落点误差对提交 −0.66s。
- ±15：forward +21（含推进），backward −8，生效。90s 稳态位置推进 93s、卡顿 0、速度 39.2MB/s→已缓冲，P。

## iPad F-10《杀死比尔》31.61GB，总长 1:50:43，轨道 x=73 w=674

- SMB：tap50×3 (410,1021) 落点 0:55:21 误差 −0.5s 上界 0.89/0.82/0.75s；tap85×3 (646,1021) 落点 1:34:08 误差 +1.45s 上界 0.86/0.71/0.70s；drag50/85 各 1 上界 2.49/2.47s。8/8 P。
- DSM（IP+端口，嵌套 BDMV/STREAM/00001.m2ts）：tap50×3 (410,1017) 上界 0.49/0.51/0.52s；tap85×3 (646,1017) 0.67/0.54/0.60s；drag 各 1 上界 1.93/1.89s；落点/误差同 SMB。8/8 P。字幕切换 est 1.29s、恢复 1.38s、恢复核验 match P。±15 forward +22、backward −9。
- ISO Transformers (2007) 2:23:27 两次从头起播（HUD 总长可见），诊断 indexCacheHit=yes×2，二次命中 P。

## 证书

- iPad：launchCertificateWarnings=0、Events=0、LogEntries=0、Unclassified=0，对照 0 P。
- iPhone 13：头行 launchCertificateWarnings=10（同类数口径），超 ≤2 门槛 F；Events/LogEntries/Unclassified 字段缺失、无 certificateWarningGroup 行，发生次与日志行数 U，逐类阶段/指纹无法回传。需 Codex 核 13 导出头行截断与组行缺失原因，并请用户核对域名+端口服务证书轮换（信任处置由用户决定）。

## 诊断复核

- iPad（1,074,265 字节）：Reader SMB trace windows=121/w0=0/取消 0，windowBytes 有值；其余 trace notObserved 如实登记；httpStatus 200×5/206×8；directPlay×237；脱敏 redacted×135、无 URL/IP 明文 P。
- iPhone 13（690,699 字节）：Reader SMB trace windows=24/w0=0/取消 0；httpStatus 200×7（转码降档）/206×10；directPlay 为主、Transcode 降档 trace 存在；launchErrors=4；脱敏 redacted×148、无 URL/IP 明文 P。resumeRangeEvidence 覆盖行缺失（见偏差 3）。

## 防回退逐项

- 纯自动画质/directPlay：iPad 全 directPlay P；13 正式续播 directPlay 起播、停滞后自动降档转码（自动策略行为，登记）；画质选择器 UI 未逐项核 U。
- M-07/WebDAV：本轮未跑 BLOCKED。4G：BLOCKED。竞品：BLOCKED。F-01：样本未确认 U。
- t0 断点上报：两机 t0–t4 事件齐（13 00:36 段轮换 U），P/U 分列。
- DSM 列举：iPad 目录链路至 STREAM 列举成功 P；搜索框文案仍「搜索文件」，空态 U（待用户定夺方案 A/B/C）；13 DSM 列举未单独跑 U。
- ±15：两机生效 P。队列：未跑 U。BD ISO 缓存二次 yes P。59pt：13 存储首行 y=126 h=59 P；横屏/大字号 BLOCKED。
- 鉴权预算：无 401/407 单次正常窗 P。
- 音量：13 控制中心回读 6%（上轮 0%，原值未知，低音量保持，未用面板竖拖；待用户重置常用值）；iPad 音量未读出 U，未改动。两机结束均 Nastart 前台（13 pid 70915、iPad pid 13056）。

## 断点与状态副作用

- F-06 断点最终 02:05:18；13 M-01 至 01:55:28，iPad M-01 经 deep50/±15/稳态至约 1:56 段；F-10 两入口断点约 1:35 段；ISO 两次从头；13《百变星君》SMB 断点约 0:45 段。
- 搜索词残留：杀死比尔、Transformers；iCloud 新增 Nastart-Diagnostics 7.txt（iPad）、8.txt（13）。

## 结论

- P：iPad deep50、F-10 SMB/DSM 全档、ISO 二次命中、Reader w0=0 两机、脱敏、无 401/407、59pt、±15 两机、iPad 稳态、13 SMB LAN seek。
- F：13 F-06 两段各三次续播全超 8s（02:05 位置冻结、稳态零推进，公网路径供给停滞）；13 M-01 三断点 AX/内部全超 8s；iPad M-01 三次 AX/内部全超 3.5s（t4 3656–3860ms）；13 证书同类 10 超 ≤2 且发生次/行数缺失。
- BLOCKED/U：iPhone 18、4G、竞品、WebDAV/M-07、F-01、队列、横屏/大字号、iPad 音量、搜索空态、13 00:36 内部 trace、证书发生次/行数、从头对照。
