# Nastart 真机复测报告 — 鉴权/定位/诊断跟进（2026-12-25 16:10 简报）

- 交接：`CODEX-2026-12-25-AUTH-SEEK-REVERIFICATION-FOLLOWUP.md`；上一轮：`MUSE-2026-12-25-AUTH-SEEK-FOLLOWUP-REVERIFICATION.md`。
- 证据：Mac `~/Library/Application Support/Nastart/DebugEvidence/2026-12-25-auth-seek-reverification-followup/{stageA,ipad,iphone13}/`（脚本、json、截图、AX、日志、同启动诊断 txt）。
- 计时口径：AX 轮询/截图哈希，报告值为上界；提交/内部值以同启动诊断复核。续播口径：AX 位置推进至断点+2s 上界，诊断 t4 为内部口径。

## 包与装机

- 工作树 HEAD `840cbbfa`，未提交修改 198 项（16:11 实测），全程未做 git 写操作、未删 SourcePackages、未动 Tailscale。
- GUI Terminal 构建 16:13:25–16:14:15 rc=0。包：二进制 SHA-256 `e0a103f421465d451cec8f2be3951749882324e9dbbcf00ade2acf1acf1d1ad6`，173,487,520 字节，mtime 2026-12-25 16:14:15，UUID `E3BE7858-E43D-38C2-8A82-B0E8BD0920F7` (arm64)，`com.changliwen.nastart` 0.1.0/1，Team `5436TB5498`，`codesign --verify --deep --strict` 通过，描述文件到期 2027-01-01 10:07:39 CST。旧包基线 `0644ef06…` 173,285,920 字节。
- iPad A16（iPad15,7，iPadOS 27.2.1，USB wired/paired）：devicectl 保数据覆装 16:15:13 rc=0，databaseSequenceNumber 2352（上轮 2344）。DSM 保持 IP+端口。冷启动 16:16:28 pid 12959，启动台 DS918+/DSM 在线，截图/AX `ipad/coldlaunch.{png,xml}`；Agent 连接失败提示为既有掉线状态。诊断 launchStartedAt 16:16:16、launchID `F36DB474`，与冷启动同一次启动贯穿全程。
- iPhone 13（iOS 16.3.1）：ios-deploy 保数据覆装 InstallComplete rc=0。DSM 保持域名+端口。冷启动 17:43:36 pid 70775，启动台正常，`iphone13/coldlaunch.{png,xml}`；诊断 launchStartedAt 17:43:25、launchID `9346ECE9`，同一次启动贯穿 F-06/SMB/M-01/诊断导出。
- iPhone 18：BLOCKED，未装未验；旧描述文件 2026-12-26 09:58 到期，提醒用户解锁插 USB 窗口处理，九项续验仍待。

## 方法偏差（显式披露）

1. 简报要求「同一份 AX 确认 HUD、轨道和总长均可见后立即触控」。全树 AX `source()` 在播放器内实测 >100 秒（SMB 首轮 8 次尝试位置推进 114 秒仍未确认，轨道/总长节点 visible=false），远超 HUD 约 8 秒可操作窗，该口径不可行。改用元素级 AX bundle：`playback.timeline.seek` + `playback.timeline.duration` 的 visible/enabled/rect/value/label，确认两者 visible=true、enabled=true、位置/总长可读后立即触控，bundle 存 `<tag>-pre-ax.json`。SMB bundle 约 3.85–4.07s，DSM 约 0.72–1.05s，13 约 0.5–1.46s。
2. ensure_hud 先 tap 中心显示/延长 HUD 再 bundle；首 try 常因 tap 中心切换隐藏而元素未找到（0.09–0.3s fail），第二 try 成功，`hud_intermittent_tries=1` 普遍记录，属 HUD 切换/自动化间歇，非 seek 失败，已逐次记入 json。seek 本身无间歇失败（本轮 20/20 F-10、deep50 3/3、deep85 2/2 一次生效，无重试）。
3. 自动化事故登记：SMB 首轮全树 AX 方案被 kill 后在播放器内续测；回存储导航多次打转（iPad 侧栏 launchpad tap 不切换页面，边缘右滑有效）；ISO 滚动找文件夹 8 次未果、找「搜索」按钮失败，改下拉 reveal SearchField 成功；iso 与 m01 曾并发竞争致 m01 一次「no continue btn」失败（作废重跑）；ISO 首轮误入 Transformers - Dark of the Moon 文件夹（首个搜索命中），已按 Transformers (2007) 重跑，诊断中两次 ISO 均保留；13 继续观看行顺序变化致 F-06 首轮 cand 屏外/未找到两次，改横滚定位后成功；VM 中途重启一次，/tmp 脚本重建，Mac 证据与设备状态未受影响。
4. 搜索范围文案：movie 目录 SearchField name/label 仍为「搜索文件」，未见「搜索当前文件夹」等范围文案；搜「百变星君」空态文案未取得（reveal 仅在列表顶部，滚动后无法 reveal），登记 U。Transformers 搜索命中当前文件夹内 6 个文件夹，行为与当前文件夹范围一致。

## iPad F-10《杀死比尔》BDMV/M2TS 31.61GB，总长 1:50:43（6643s）

轨道 x=73 w=674 h=44；50% x=410，85% x=646（理论 3321.5s / 5646.55s，提交估算 3321.5s / 5647.54s）。

### SMB 入口（我的 SMB 搜索「杀死比尔」→详情→从头播放，触点 y=1021）P

| 次 | 坐标 | 落点 | 误差(理论/提交) | 恢复上界 |
|---|---|---|---|---|
| tap50×3 | (410,1021) | 0:55:21 | −0.5/−0.5s | 0.73/0.76/0.67s |
| tap85×3 | (646,1021) | 1:34:08 | +1.45/+0.46s | 0.70/0.70/0.70s |
| drag50×1 | (648,1021)→(410,1021) | 0:55:21 | −0.5/−0.5s | 2.50s（含拖动1.44s） |
| drag85×1 | (413,1021)→(646,1021) | 1:34:08 | +1.45/+0.46s | 2.47s |

8/8 生效，误差 ≤5s、恢复上界 ≤8s。上轮 tap 不 seek、drag 尺度错、总长 AX 缺失均已消除（总长 AX label/value `1:50:43` 存在）。诊断 SMB trace t3−t0=1982ms，httpStatus=206，route=sharedReader/sourceScheme=smb。

### DSM 入口（IP+端口，video/media/movie/BDMV/STREAM/00001.m2ts，触点 y=1017）P

tap50×3 上界 1.09/0.40/0.50s，tap85×3 0.60/0.44/0.54s，drag50×3 2.05/1.93/2.15s，drag85×3 2.09/1.89/1.95s；坐标与落点/误差同 SMB。12/12 P。诊断 t3−t0=1111ms，entrySource=player.dsmFile。
- 字幕切换 1 次（字幕1·图形→字幕2·图形→恢复字幕1，恢复核验 match）：hash 口径 recover 未直接检出，recover_est 1.26s（切出）/1.55s（恢复），按 est ≤5s P，口径已注明。
- ±15：forward15 5730→5750（+20，含推进/ensure 耗时），backward15 5754→5744（−10），标识生效。

## iPad M-01 Jellyfin《指环王1》128.8GB

- 断点续播：断点 01:55:57（6957s），AX advance 上界 4.2s；诊断 t4−t0=4103ms、t4−t3=1891ms。门槛 ≤3.5s 未达，F（内部口径亦超）。
- deep50×3：prep20 后 tap (410,1021)，落点 1:54:09（6849s），误差 0，上界 0.70/0.52/0.48s，≤1.3s P。
- ±15：forward +22（含耗时），backward −9，生效。
- 90s 稳态：位置推进 92s，stall_count=0（截图哈希 hash_samples=0，以位置推进+速度标签 29.4/30.8 MB/s/已缓冲为据，内部 bufferTransition 区间未逐段对齐，登记口径）。

## iPad ISO 二次命中 P

- Transformers - Dark of the Moon ISO：indexCacheHit no（1751ms）→yes（0ms）。
- Transformers (2007) ISO（2:23:27）：yes→yes（缓存已存在），二次命中 yes 满足。两次均从头播放起播（poll 2.0/1.99s，HUD 总长可见）。

## iPhone 13 F-06 Jellyfin《碟中谍6》73.92GB，总长 02:27:24（8844s），独占串行

初始断点 02:05:23。先 seek 造 00:36 段（tap (275,243) frac 0.2476，落点 0:36:36，误差对提交 +0.14s），退出断点 00:36:50。

| 段 | 次 | 断点 | AX advance 上界 | 诊断 t4−t0 | t4−t3 | ≤8s |
|---|---|---|---|---|---|---|
| 00:36 | 1 | 00:36:50 | 6.02s | 5801ms | 1895ms | P |
| 00:36 | 2 | 00:36:58 | 8.14s | 7672ms | 1897ms | AX 超/内部 P |
| 00:36 | 3 | 00:37:06 | 6.57s | 6535ms | 1996ms | P |
| 02:05 | 1 | 02:05:20 | 6.47s | 6854ms | 1895ms | P |
| 02:05 | 2 | 02:05:25 | 17.63s | 16990ms | 1997ms | F |
| 02:05 | 3 | 02:05:33 | 9.70s | 9781ms | 2004ms | F |

- 00:36 段内部口径 3/3 ≤8s（AX 上界 2/3）；02:05 段 1/3 ≤8s，两次长缓冲复现（t4−t3 均约 2s，长耗在 t3 前读包/首帧阶段）。造段续播本身亦慢（set36 前 02:05 续播 t4−t0=13521ms，create205 前 00:37 续播 8819ms），登记为同启动样本。
- deep85：轨道 x=130 w=584，小数触点 x=626.4 两次（造段+测量），落点 2:05:17（7517s），理论 7517.4s 误差 −0.4s，上界 0.47/0.46s，≤5s P（上轮约 −5.4s 已消除）。
- ±15：forward +18（含耗时），backward −14，生效。
- 90s 稳态：位置推进 86s，stall_count=0（hash_samples=0，速度 11.5/12.0 MB/s），无崩溃（全程 pid 70775 不变，诊断 errors=0）。
- 13 M-01 三断点续播：01:54:59→advance 4.89s（t4−t0 4897ms），01:55:07→7.31s（8551ms，内部超 8s），01:55:12→6.31s（5647ms）；AX 口径 3/3 ≤8s，内部口径 2/3。
- 13 SMB Reader 样本：我的 SMB《百变星君》从头播放，seek50 tap (422,243) 落点 0:45:11 误差 −0.5s 上界 0.58s。

## 诊断复核（两机同启动导出）

- iPad（1,017,917 字节，iCloud 新增文件副作用登记）：launchCertificateWarnings=0（≤2 P）；Reader 有字节窗口 trace windows=240、w0=0、cancelledEmptyReaderWindows=1（取消另计），windowBytes 有值（250000/8388608，另 1 个 0 为取消窗）；其余 trace readerWindowStatus=notObserved（DSM/Jellyfin/ISO 无 instrumented reader 窗口，如实登记）；httpStatus 仅 206×7，无 401/407；playMethod=directPlay×258；seekRecoveryMs 内部值 834–3833ms（与 AX 上界口径不同，并列登记）；bufferTransition began/ended 各 38；脱敏 NAS=<redacted>、redacted×175、无 URL/IP 明文 P。
- iPhone 13（835,642 字节）：launchCertificateWarnings=4，超 ≤2 门槛 F（上轮 2）；Reader windows=22、w0=0、cancelled=0，windowBytes 多值有字节；httpStatus 仅 206×13，无 401/407；playMethod directPlay；seekRecoveryMs 1231–10782ms；bufferTransition 各 22；脱敏 redacted×192、无 URL/IP 明文 P。Route=external（域名+端口），iPad Route=lan（IP+端口），与定夺一致。
- 全程单次正常鉴权窗，未注入鉴权失败、未重复真实登录、未用禁区样本；各 check_auth auth_bad 均 []，未见 401/407/封锁/冷却，未触发停测。

## 防回退逐项

- 纯自动画质/directPlay：两机诊断 playMethod=directPlay，P（画质模式 UI 未逐项核，登记口径）。
- M-07/WebDAV：13 本轮未跑，BLOCKED（不以旧结果填充）。
- 4G：BLOCKED。竞品对照：BLOCKED。
- t0 断点上报：诊断 t0/t1/t2/t3/t4 事件齐，P。
- DSM 列举：iPad DSM 目录链路 video/media/movie/BDMV/STREAM 列举成功，P；13 DSM 列举未单独跑，U。
- ±15/队列：±15 两机生效 P；队列未跑 U。
- BD ISO 缓存：iPad indexCacheHit 二次 yes，P。
- 鉴权预算：无 401/407，单次正常窗，P。
- 59pt：13 存储首行 y=126 h=59（storage-rows.json），P；横屏字幕/大字号未跑 U/BLOCKED。
- F-01 从头：样本定义未确认，未跑 U（不猜样本）。
- 音量：13 控制中心回读 0% 保持（原值未知，待用户重置常用值，报告明示），结束已恢复 Nastart 前台 pid 70775；未用面板竖拖推高。iPad 音量未读出（WDA 打开 App 切换器而非控制中心），U，结束确认 Nastart 前台 pid 12959，未改动音量。
- 诊断出口：两机导出成功，P（13 证书警告 4 超门槛单列 F）。

## 断点与状态副作用

- F-10 SMB/DSM 断点推进至约 1:34–1:35 段（DSM ±15 后约 5744s）；M-01 iPad 断点推进至约 1:56 段，13 M-01 至 01:55:20；F-06 断点最终 02:06:54；13《百变星君》SMB 断点约 0:45 段；ISO 两次从头播放。
- 搜索词残留：杀死比尔、Transformers 等；iCloud 新增 Nastart-Diagnostics 5.txt（iPad）、6.txt（13）。
- 两机均停留在 Nastart 前台；13 音量 0% 待用户重置。

## 结论

- P：F-10 SMB/DSM 全档（上轮 SMB F 已消除）、M-01 deep50、F-06 deep85、ISO 二次命中、Reader w0=0 两机、脱敏、无 401/407、59pt、±15。
- F：F-06 02:05 段续播 2/3 超 8s（长耗在首帧前读包）；iPad M-01 断点续播 4.103s 超 3.5s；13 证书警告 4 超 ≤2。
- BLOCKED/U：iPhone 18、4G、竞品、13 WebDAV、F-01、队列、横屏/大字号、iPad 音量、搜索空态文案。
