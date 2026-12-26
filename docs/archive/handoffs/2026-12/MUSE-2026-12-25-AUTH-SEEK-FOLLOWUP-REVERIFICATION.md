# 2026-12-25 鉴权/定位/诊断跟进复测报告（Muse 真机）

简报：2026-12-25 14:11。交接：`CODEX-2026-12-25-AUTH-SEEK-FOLLOWUP.md`。证据：Mac 本机 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-25-auth-seek-followup-reverify/`（stageA/ipad/iphone13，含截图、AX、json、诊断 txt）。域名/IP/sid 已脱敏；入口仅记域名+端口（13）/IP+端口（iPad）。未做任何 git 写操作；未进入禁区 `video/downloads/interesting`；未注入鉴权失败、未重复真实登录；全轮未见 401/407/封锁/冷却文案（诊断 httpStatus=401/407 计数 0）。

## 包与装机

- 工作树 HEAD `840cbbfa85097fcba68008309717a32892939b79`，未提交修改保留。
- GUI Terminal 构建 14:13:21–14:14:11 rc=0。包 SHA-256 `0644ef06de596543ab802399f175d5997aebd827673304bb0da42a7ea9f513c7`，173,285,920 字节，UUID `67828A62-A9EA-38CA-821F-53E92B7CD29C`，codesign --verify --deep --strict 通过，Team `5436TB5498`，bundle `com.changliwen.nastart` 0.1.0/1，描述文件到期 2027-01-01 10:07 CST。
- iPad（A16，iPadOS 27.2.1，UDID `00008120-000865400C920032`）：devicectl 保数据覆装 rc=0，databaseSequenceNumber 2344（上轮 2320，增量含其间其他操作）。DSM 入口 IP+端口不变，启动台 DS918+ 在线。
- iPhone 13（iOS 16.3.1，UDID `00008110-001E543122E0401E`）：ios-deploy 保数据覆装 InstallComplete rc=0（无 devicectl 序列口径）。DSM 入口域名+端口不变，启动台在线，诊断 Route=external。
- iPhone 18：不装不验 BLOCKED。离线单测结论为 Codex 转述，本轮未重跑。

## 计时口径与偏差（显式披露）

- 截图哈希裁剪本轮未检出变化（疑黑边/静态区），seek/起播改 AX 位置轮询：pos_sample_t 为首次采到近目标位置的上界，落点误差以样本相对理论/实际提交的上界计，真实提交值以同启动诊断 seek 事件复核。报告值 ≥ 实际。
- 自动化偏差：F-07 首次误触重命名弹窗（已取消，未改名）；F-10 导航一轮误点返回后改精确点按；DSM seek 第一轮 HUD 间歇隐藏致部分采集未命中（已作废该轮采集、第二轮正式）；间歇 seek 失败见各节，均登记不掩盖。
- iPad 全程同一次启动（pid 12838，14:15 冷启动）至诊断导出；13 同一次启动（pid 70599，15:28 冷启动）至诊断导出。M-01 与 F-06 单机串行、非并发。

## P1-1 CTRL/F-07 同 ID 目录与搜索

- movie 目录 folderOperationID=`E79646F1`：GET=1、POST=0、pages=1、pageOffsets=0、finalOffset=91、reportedTotal=91、loadedEntries=91、folders=91、files=0、result=complete、truncated=false、durationMs=67。
- 同 ID 两次原生搜索（CTRL「百变星君」14:20:10、F-07「变形金刚」14:20:48）：均 loadedEntries=91、matchedEntries=0、visibleMatches=0、listingFailed=false、searchScope=loadedFolder、truncated=false。
- 根因定性：返回集完整（91/91）。F-07 在返回集内但文件夹为英文名（`Transformers (2007)` 等），中文搜索无匹配为标题语言问题；CTRL 位于顶层周星驰合集文件夹内嵌套层，当前目录搜索范围不含嵌套项。滚动收集 79 个唯一条目（滚动收集不全，诊断 loaded=91 为准）。
- 文件层与起播：F-07 ISO（26 GB）两次进入，总长 AX 2:23:27，首帧估计约 ≤5.2s / 约 2.3s（位置反推）；CTRL mkv 5.2 GB 起播，总长 1:30:23，首帧估计约 2.6s。
- F-03 方括号文件夹真空：UI「此文件夹为空」+刷新仍空；诊断两次 result=empty、loaded=0、GET=8/POST=8，可与列举失败区分。样本入口无文件记 BLOCKED。
- F-10 嵌套可达：`[杀死比尔]...`→BDMV→STREAM→`00001.m2ts` 29 GB。
- File Station/DS One 只读对照：竞品自动化未建立，BLOCKED（未以旧结果填充）。

## P1-3 F-10 DSM seek（iPad，轨道 x=73 w=674 h=44，总长 AX 1:50:43=6643s，HUD 可见）

50% 触点 (410,1017)，理论 3321.5s，诊断实际提交 3321.824s；85% 触点 (646,1017)，理论 5646.55s，实际提交 5648.087s。

| 档 | 落点样本 | 误差 理论/提交 | pos_sample_t 上界 |
|---|---|---|---|
| tap50 ×3（另 1 次间歇未 seek，重试过） | 0:55:21 | −0.5/−0.8s | 0.47–0.56s |
| tap85 ×3 | 1:34:08 | +1.45/−0.09s | 0.47–0.61s |
| drag50 ×3 | 0:55:21 | −0.5/−0.8s | 1.90–1.96s（含拖动） |
| drag85 ×3（另 1 次中途落点约 53%，重试过） | 1:34:08 | +1.45/−0.09s | 1.90–1.94s |

判定 P：误差 ≤5s、恢复 ≤8s。旧 85% 恒 −7s 已消除。字幕轨切换 1 次恢复估计约 1.3s ≤5s P，原轨已恢复。间歇失败 2 次（tap50 未 seek、drag85 中途提交）重试均过，登记为间歇问题。

## P1-2 F-10 SMB seek（iPad，同轨道 y=999，触点 y=1021）

- 总长 AX `playback.timeline.duration` 缺失（duration_ax=None），显示总长未取得；诊断内部 durationSeconds=6643.648、canSeek 7s 后 true。理论目标按 6643s 计。
- tap50 (410,1021) ×3、tap85 (646,1021) ×3：全部未 seek，位置自然推进，诊断 seek_started 事件 0 次。F。
- drag50 (410,1021)：落点 0:12:28（748s），诊断提交 target=748.29s，误差约 −2573s，engine completed sinceMs=3618。F。
- drag85 (646,1021)：落点 0:18:18（1098s），提交 target=1098.07s，误差约 −4549s，sinceMs=1455。F。
- 判定 F：SMB 入口 tap 不生效、drag 按错误时长尺度提交、总长 AX 缺失。与上轮一致，未修复。

## P2-1 iPad M-01（Jellyfin 指环王1，128.8 GB，单机串行）

- 断点 01:57:14 / 03:48:18 续播：AX 首次采到断点位置上界 5.64s（含点按开销），≤3.5s 门槛 AX 口径未证实，记 U（诊断 trace 复核见下）。
- deep50（20% 预备 seek 后 tap 50%，触点 410,1021，理论/提交 6849s，诊断提交 6849.184s）：三次 pos_sample_t 上界 0.57/0.49/0.52s，落点 1:54:09 误差 0s；诊断 engine sinceMs 247/455/137ms。≤1.3s P。预备 seek 一次间歇未生效（重试后完成有效第三次），登记。
- ±15 标识 `playback.seek.forward15/backward15` 均生效（+18s/−12s 含播放推进）。90s 稳态：HUD 隐藏期位置不可采，起止位置推进正常、无崩溃，卡顿计数口径受限记 U（未见长缓冲文案）。纯自动/原画以诊断 route/playMethod 为准（directPlay）。

## P2-2 iPhone 13 F-06（Jellyfin 碟中谍6，73.92 GB，单机串行）

口径：续播恢复 = 点按至位置推进至断点+2s 的上界（位置先以断点值播种显示，约 1.1s 即出现，不作恢复判据；首轮三次数值因此作废并重测，披露）。

- 旧断点（起始 00:36:31，逐次推进）：00:36:56→6.24s、00:36:59→10.07s、00:37:02→7.29s。≤8s 为 2/3，1 次超。F（间歇）。
- deep85 制造新断点：触点 (626,243)（轨道 x=130 w=584），理论 7517.4s，落点样本 7512s（误差上界 −5.4s），6s 后 7515s；新断点 02:05:15。
- 新断点三次：02:05:15→13.59s、02:05:17→13.42s、02:05:20→15.36s。全部 >8s。F。
- 无崩溃（pid 不变）。90s 稳态未单独跑（续播轮次已覆盖播放推进），记 U。F-01 从头、WebDAV 3/3、t0 等防回退项本轮未跑，记 BLOCKED/U，不以旧结果填充。13 存储首行 y=126 h=59 复核 P。13 SMB 百变星君起播 25s 位置推进、总长 AX 1:30:23 存在（Reader 样本）。

## P2-3 同启动诊断

- iPad：launchID=`0035B66B`，14:15:14 启动，1000 条，launchCertificateWarnings=0。ISO 两次：indexCacheHit=no（indexElapsedMs=1647）→ yes（0ms），P。Reader：SMB trace windows=209、w0=2（门槛 w0=0 未达，F/U 待定性）、windowBytes 出现（14680064、250000）；其余 trace notObserved（Jellyfin/DSM direct 路线无 instrumented Reader 窗口，按路线记适用性）。脱敏：无 URL/IP 明文，NAS=<redacted>。
- iPhone 13：launchID=`9A49DB73`，15:28:17 启动，launchCertificateWarnings=2（≤2 P）。Reader（SMB 百变星君）：windows=14、w0=0、windowBytes 多值（85–8912896），P。ISO 本启动未进入，indexCacheHit notObserved。脱敏同上。
- 诊断文件经 iCloud「保留两者」导出（Nastart-Diagnostics 3.txt / 4.txt，未覆盖旧文件，副作用登记），副本在证据目录。

## 断点与状态副作用

- F-07 ISO、CTRL（约 0:00:36）、F-10 DSM（约 0:56）、F-10 SMB（约 0:19）、M-01（约 1:56）、F-06（00:36:31→02:05:23）、13 SMB 百变星君（从头至约 0:30）断点均被测试推进。
- 13 音量回读 0%、亮度 4%（控制中心 AX），未恢复用户原值（原值未知），全轮无音量手势/面板竖拖。iPad 控制中心 WDA 未打开（误入 App 切换器后恢复），音量/亮度记 U，未做更改。
- iCloud 新增两个诊断 txt；App 内搜索词残留（杀死比尔等）。

## BLOCKED/U 清单

4G、iPhone 18、竞品 File Station/DS One 对照、13 F-01/WebDAV/t0/队列等未跑防回退项、M-01 续播 ≤3.5s 与 90s 卡顿计数、F-06 90s 稳态、iPad 音量回读、横屏/大字号等未测项。

## 结论

DSM seek 与 M-01 deep50、ISO indexCacheHit、13 Reader w0/windowBytes 达标；SMB F-10 seek（tap 不生效/drag 尺度错/总长 AX 缺失）、F-06 新断点续播（13–15s）与旧断点间歇超 8s、iPad Reader w0=2 未达标。
