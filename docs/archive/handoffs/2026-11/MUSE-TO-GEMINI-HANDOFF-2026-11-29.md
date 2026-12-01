# Muse → Gemini 交接：全部进行中工作

日期：2026-11-29
原因：Muse 本周额度即将用完。以下工作转由 Gemini 接手；代码实现仍走 Codex 或 Gemini（看额度）。
用户：Chang（中文，技术背景，汽车 BMS 方向，天津大学在读）。助手名 Muse。主聊天只留日常沟通；Nastart 开发调试都在本侧聊（chat_id `cdf10f5a-eb5a-4753-9b4b-f6c38ef8a286`）。

> 读这份文件前，先读 `~/MEMORY.md` 与 `~/AGENTS.md`（含调试禁区、PPT 硬性要求、SSH 代理重建方法）。本文件只写当前状态与下一步，不重复背景。

---

## 一、正在跑的任务（交接时未完成）

### 1. Mac 磁盘清理——进行中，rsync 仍在跑

- 现状：Mac 磁盘只剩 **2.1 Gi** 可用（460 Gi 盘，85%），告急。
- 已查明：`~/Library/Logs/Nastart-*` 共 18 个目录约 30 G；`~/Library/Developer/Xcode/DerivedData` 9.3 G；`~/Library/Caches` 14 G；`~/Downloads` 4.5 G 是用户文档别动。
- 2026-11-28 22:01 的转移已完成（`~/Library/Logs/nastart-move-to-nas.log` 有 MOVE_DONE_MARKER），12 个目录已在 NAS `/Volumes/home/Nastart-DebugEvidence/` 且大小一致。
- **进行中**：补传 6 个漏传目录到 NAS，脚本 `/tmp/nastart-move-missing.sh`（rsync，日志 `~/Library/Logs/nastart-move-missing-20261129.log`），2026-11-29 07:47 启动，交接时仍在跑（约 9.3 G，SMB 慢）。目录：Nastart-AudioOpt-20261128（1.4G）、Nastart-Licenses-mx6zve（1.9G）、Nastart-Piece2-20261128（1.4G）、Nastart-Privacy-EtFMaa（1.8G）、Nastart-Queue-20261128（1.4G）、Nastart-ThumbLocal-20261128（1.4G）。
- **注意：传输极慢**。2026-11-29 08:03 实测，12 分钟只传了 216M（第一个目录 1.4G 的约 15%），约 18 MB/分钟。按此速度 9.3G 需 8 小时以上。慢的原因是 DerivedData 内大量小文件走 SMB 开销大。若需提速，可考虑改 tar 打包成单个文件再拷（会丢掉已传的 216M 进度，需权衡）；或让 rsync 在后台慢慢跑完。**删本地文件前必须先确认 NAS 侧大小一致**，不要因赶时间跳过核对。
- **2026-11-29 08:44 更新（VM 重启后复查）**：VM 曾重启，/tmp/ssh_proxy.py 已丢，须从 `~/workspace/ssh_proxy.py` 重拷到 /tmp 才能连 Mac。**好消息：Mac 侧 rsync 脚本在 VM 重启后仍活着**（SSH 断开没杀掉它）。进度：AudioOpt 已完成（rsync exit 0，NAS 1.4G = 本地 1.4G）；Licenses-mx6zve 进行中（NAS 287M / 本地 1.9G）；其余 4 个（Piece2、Privacy-EtFMaa、Queue、ThumbLocal）尚未开始。脚本跑完后日志有 VERIFY 段与 MOVE_MISSING_DONE_MARKER。
- **下一步**：等 rsync 完，看日志 VERIFY 段 6 个目录 local 与 nas 大小一致，然后删 Mac 本地 17 个非 StoreKit 目录（rm -rf）；StoreKit 单独处理——先把 `Nastart-StoreKit-fc4HDh/DerivedData/SourcePackages`（2.4 G，离线 SwiftPM 缓存，未来构建必需）移到别处，再删整个 StoreKit 目录（8.0 G），然后把 SourcePackages 放回原路径 `Nastart-StoreKit-fc4HDh/DerivedData/SourcePackages`。预计共释放约 27 G。
- **不要删**：SourcePackages；`~/Downloads`；用户文档。`~/Library/Caches`（14 G）与 `~/Library/Developer/Xcode/DerivedData`（9.3 G）是否清，等用户定（清了下次构建变全量，变慢）。
- 原转移脚本 `/tmp/nastart-move-to-nas.sh`（StoreKit 只排除 `DerivedData/SourcePackages`，其余整目录 rsync）。

### 2. Jellyfin F1（Answer Me 1988 无法播放）——定性为片源损坏，等换文件

- 结论：**不是播放器 bug，是源文件损坏**。整季 20 集 MKV 首四字节全都不是 EBML 头 `1a45dfa3`（S1E2 `c6e10d77`、S1E3 `98849a1a`）。Codex 已出诊断 `docs/archive/handoffs/2026-11/CODEX-2026-11-29-JELLYFIN-ANSWER-ME-1988-F1.md`。
- DSM 核对已做完（2026-11-29）：无 `#snapshot`（五共享均无）、回收站只有 desktop.ini、下载目录空、定时备份不备影音。**NAS 上无可恢复副本**。
- 用户 2026-11-29 07:43 指示：既然是原文件问题就换文件测试，不再纠结。换文件途径（需用户动手，Muse 无 DSM 凭据）：DSM 界面复核 Snapshot Replication，或 Radarr/qBittorrent 重新下载覆盖。
- **下一步（等用户说文件已换好）**：ffprobe 确认 S1E2/S1E3 有视频+音频轨 → Jellyfin 网页端确认出画 → iPhone 13（包 79d9a4f5…，已装）验 S1E2 出画及切 S1E3 → 回传包哈希、实际引擎、两集首帧、同窗脱敏日志。
- 记录：`docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-29-JELLYFIN-F1-SOURCE-CHECK-AND-EPISODE-NAV-ACCEPTANCE.md`。

### 3. 健康剧集换集已验证通过（F1 期间的独立验证）

- 用《冰与火之歌》S01E01/S01E02（Jellyfin 入口，iPhone 13，79d9a4f5 包）：上一集 S1E2→S1E1、下一集 S1E1→S1E2 双向一次成功，引擎 KSPlayer directPlay。换集逻辑本身没问题。
- 关键操作：KSPlayer 控制栏不在 WDA 树内；横屏 844×390 points，上一集 (97, 286)、暂停 (166, 286)、下一集 (234, 286)；须先点 (422, 184) 唤出控制栏再同次操作内点换集（控制栏数秒自动隐藏）。

---

## 二、Nastart 大目标状态

总纲 `docs/project/BIG-TARGETS-ROADMAP.md`。顺序：1 Cloud 同步（本地部分已全验收）→ 2 Agent（已验收，0.5.1 装 NAS）→ 3 Plus 与发布（进行中）→ 4 其他媒体服务（进行中）→ 5 SFTP/FTP → 6 事项与通知 → 7 电视对照 → 8 播放打磨。

### 播放器基础（2026-11-28 新立独立轨道，不在 8 大目标内）

拆分 `docs/project/PLAYER-BASICS-BREAKDOWN.md`（1→6 一次一件）：1 队列与上一曲/下一曲（已验收）→ **2 循环、随机与正在播放列表（已验收，2026-11-28 晚）** → 3 迷你播放器（下一步）→ 4 音频断点续播 → 5 视频手势与画面比例 → 6 睡眠定时。PX-04 清晰度入口已暂缓，不恢复。

- 第 2 件验收：包 79d9a4f5…（0.1.0/1，Xcode 26.6 签名 Debug），iPhone 13 与 iPad 音频循环/随机/列表全过；KSPlayer 播 GOT S01E01 出画正常（F2 首帧冻结未复现）；AVPlayer 未测；Jellyfin F1 未修复。记录 `docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-28-PLAYER-BASICS-PIECE-02-LOOP-SHUFFLE-QUEUE-ACCEPTANCE.md`。
- **下一步**：写第 3 件（迷你播放器）交接给 Codex，等 Codex 交回后按第 1/2 件同一流程验收（构建签名 Debug → 保留数据覆盖装 13 与 iPad → 逐项验收 → 写记录）。

### 3 号 Plus 与发布（进行中）

拆分 `docs/project/PLUS-RELEASE-BREAKDOWN.md`（5 件）。Plus 暂定 ¥8/月、¥58/年（商品 ID `com.changliwen.nastart.plus.monthly`/`...yearly`）。第 1 件 StoreKit 代码完成、本地测试通过，Sandbox 验收延后（等付费计划）；第 2 件隐私清单已验收；第 3 件许可已验收；第 4 件 Release 构建阻塞（免费团队不支持 iCloud capability，无签名归档已通过）；第 5 件未开始。
- **用户决定（2026-11-26）：暂缓开通苹果付费开发者计划（$99/年）**，等 App 即将具备上架条件再开通。两阶段：第一阶段只做不需付费计划的工作；第二阶段开通后做 Sandbox 验收、生产 CloudKit、第 5 件提交。
- **GPL 红线待用户定夺**：KSPlayer 与 FFmpegKit 6.1.4 均 GPL v3，MobileVLCKit 3.7.3 LGPL v2.1；上架前须定取舍（接受 GPL 义务、买 LGPL 付费版、替换依赖）。审计 `docs/development/THIRD-PARTY-LICENSES.md`。

### 4 号其他媒体服务（进行中）

拆分 `docs/project/OTHER-MEDIA-BREAKDOWN.md`（Emby/Navidrome/Plex；Audio Station 不做）。第 1 件 Emby Codex 已交回（`docs/archive/handoffs/2026-11/CODEX-2026-11-26-OTHER-MEDIA-PIECE-01-EMBY.md`），**待 Muse/Gemini 验收**（需隔离 Emby 环境验登录/读库/播放/续播）。许可证红线：GPL-3.0 完整客户端只能作协议参考，不得当依赖或搬代码。

### Agent onboarding

第 1 件 show_config 已过（Docker 0.5.1）；第 2 件发现/二维码已关闭（13 与 18 均过）；**第 3 件（安装脚本+品牌分流向导）已发 Codex，待交回**。按 2026-11-28 决定：先 Docker 验、最后一次装 NAS 做最终真机验收，不按件装 NAS。

---

## 三、等用户回音 / 待用户动手（不要催）

- **iPhone 18 歌词补测**（内嵌/旁路/晴天，WDA iproxy 8171，现装 c77718ba），并入歌词验收记录。
- **Apple TV 更新**：包已建好（SHA 3e51d42a…，描述文件到期 2026-12-02），装不上（devicectl unavailable / CoreDevice 4016）。**用户定：放最后，他认为只有重启 MacBook 才能解决**。动手前提醒：重启会影响 A1 监控（重启后手动恢复 `~/oci_ad1_monitor.sh`）与后台任务。
- **描述文件续签**：App 与 WDA 描述文件均 **2026-12-02** 到期（WDA 15:05）。到期后 App 打不开、WDA 断。续签手法：删缓存旧文件重建；WDA 走临时最小工程 + `-allowProvisioningUpdates` + 换 embedded.mobileprovision + codesign 重签 +.ipa（tidevice 只认 .ipa）。若用户先开通付费计划，此节奏作废须确认。
- **video/media 空文件夹清理**：151 个空目录清单在 NAS `/tmp/empty_all.txt`。**先别删**，等用户贴回 NAS 只读核对结果（已发主聊天）。两误判须先排除：蓝光 BDMV 子目录；`TV/冰与火之歌…/Ramin.Djawadi…[FLAC-原声带]` 是真实音频。
- **CANape 21 德语改英文**：进行中，等用户截图。入口 Einstellungen → Projekteinstellungen → Optionen 改 Language → 重启；已给用户下一步（关 Anpassen 对话框 → 点 Projekteinstellungen → 发弹窗截图），一次只给一步。
- **SOCE 法规**：PPT 已交付，等用户从型式认证报告回数（UBEmeasured、续驶里程申报/认证值、AF_BER）与检测中心答复（5% 单向还是绝对值），不追问。
- **Claude 账号申诉**：文案已备（真实个人开发用途、2026-11-24 KYC 护照+人脸），不追问结果；不要虚构 11 月 24 日 Claude 使用（那天走 Codex）。
- **电饭煲**：预算约 1500 元，东芝小白露 Pro，未决定；以用户京东 App 国补后实付为准，不要追问。
- **BMS 培训 PPT**：AFE/MCU 核对清单待用户内部填实际选型（6 个型号，PPT 原文和页码已列）。
- **Jellyfin 13/18 严格交替登录复核**、**电视实体遥控器 Menu 复核**：待用户方便时做。
- **GPL 分发取舍**：待用户定（见上）。

---

## 四、后台定时任务（在跑，不要动）

- **A1 监控**（Mac `~/oci_ad1_monitor.sh`，每 120 秒真实试建一次，抢到即建出）：**抢到前不要主动汇报**。通知 cron `oci-ad1-instance-watch`（每 10 分钟查日志）在跑。经 SSH 重启须先 `export PATH="/opt/homebrew/bin:$PATH"`。
- **Azure 额度 cron** `azure-hk-credit-watch`（每天约 10:08，跌破 $50/$20 各提醒一次）。Azure 学生 $100 额度至 2027-11-21。
- **NAS 备份**：DSM 任务计划「NAS-backup」，每周日 03:00，root，命令 `/volume1/homes/changlwtju/backup_nas.sh`。首跑 2026-11-28 完成。**备份不含影音**。
- **Tailscale**：用户不在家时依赖它远程控制家里 Mac，**绝不退出 Tailscale 或破坏其远程访问**。

---

## 五、技术参考（接手必读）

### 访问路径

- 本 VM → Mac：Tailscale + SSH。Mac 100.75.102.105，用户 lagransun，macOS 26.7 arm64；LAN 192.168.1.82；NAS 192.168.1.64 DS918+，DSM https://192.168.1.64:5001。域名 `lagransun.cn`。
- **SSH 代理脚本 `/tmp/ssh_proxy.py` 易失（VM 替换即丢）**，按原理重建（见 `~/AGENTS.md`）：读 HTTPS_PROXY 只取 host 与认证、**端口写死 3130**、CONNECT 带 Basic 认证 + `User-Agent: curl/8.5.0` + `Proxy-Connection: Keep-Alive`、select + 原始 os.read/os.write 转发（禁用 makefile）。VM 副本在 `~/workspace/ssh_proxy.py`，直接拷到 /tmp 就能用。
- SSH 命令：`ssh -i ~/.ssh/id_ed25519 -o ProxyCommand="python3 /tmp/ssh_proxy.py %h %p" -o StrictHostKeyChecking=accept-new lagransun@100.75.102.105 'bash -s'`。Mac 非交互 SSH 的 PATH 无 /opt/homebrew/bin，先 `export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"`。

### 设备

- iPhone 13 UDID `00008110-001E543122E0401E`（iOS 16.3.1，390×844 points），现装 79d9a4f5（0.1.0/1）
- A16 iPad UDID `00008120-000865400C920032`（iPadOS 26.6，Wi-Fi 192.168.1.26，820×1180 points），现装 79d9a4f5
- iPhone 18 UDID `00008160-001468D401A0000A`（iOS 27.0，主力机，Wi-Fi 192.168.1.7），现装 c77718ba
- Apple TV「客厅」UDID `00008110-000235903E99801E`（tvOS 27.2，192.168.1.66）
- Xcode：iOS 用 `/Applications/Xcode-26.6.app`；tvOS 用 `/Applications/Xcode.app`（27.2）。Codex 用 27.2 编译模拟器，与签名包 26.6 不同，属已知差异。

### WDA 与操作

- WDA Runner 描述文件到期 **2026-12-02 15:05**，覆盖 13/iPad/18。Runner 与 xctestrun 在 Mac `~/Library/Application Support/Nastart/WDA/`。
- iPhone 13 WDA：`http://localhost:8168`，SID 写 `/tmp/wda13_sid.txt`，助手脚本 Mac `/tmp/wda13.py`（VM 副本 `~/workspace/wda13.py`），子命令 `tap_btn <label>`/`tap x y`/`swipe_up`/`has <kw>`/`shot <path>`/`buttons`。iPad 助手脚本 Mac `/tmp/wda_ipad.py`（VM 副本 `~/workspace/wda_ipad.py`），端口 8170。
- iPhone 18 WDA：iproxy 8171，SID 存 `/tmp/wda18_sid.txt`。
- **坐标必须取自元素自身 frame**；截图坐标不可直接点（`sips -Z 585` 缩略图坐标 ≠ 点坐标，点 = 截图像素 / 1.5）。KSPlayer 控制栏不在 WDA 树内，须视觉定位。
- 不要用 `system_profiler SPUSBDataType` 查 USB（会挂死），用 `idevice_id -l`。`ideviceinstaller` 新语法：装包 `ideviceinstaller -u <UDID> install <App路径>`，WiFi 装包加 `-n`。
- 构建模式（签名包通用）：GUI Terminal + Xcode 26.6 + 离线 SourcePackages `~/Library/Logs/Nastart-StoreKit-fc4HDh/DerivedData/SourcePackages`（2.4 G，**必须留在本地**）。

### 项目

- Nastart：`/Users/lagransun/workspace/Nastart`（iOS 工程在 `ios/Nastart/`），内部版 0.1.0/1。GitHub `changlwtju/Nastart`，main HEAD `aa35948e`。**工作区大量未提交改动**，提交时只挑指定文件。
- Jellyfin `https://lagransun.cn:8097`（局域网 http://192.168.1.64:8096），只有电影/电视剧库、无音乐库。
- 样本：NAS `/volume1/homes/changlwtju/Nastart-Lyrics-Test/`（内嵌/旁路样本，各 1:00）；音乐在 `video/media/music/` 下（DSM 的 music 共享为空）。
- Mac 挂有 `~/mnt-video`（SMB video 共享）与 `/Volumes/home`（homes 共享）。

### 技能

- 真机验收先重读 `~/workspace/custom-skills/real_device_acceptance_probing/SKILL.md`；截图引导先重读 `~/workspace/custom-skills/screenshot_grounded_console_guidance/SKILL.md`；双表电压对比用 `~/workspace/custom-skills/paired_test_data_analysis/SKILL.md`（用户说「按刚才的方法」即执行）。

---

## 六、硬性约定（不要违反）

- **调试禁区**：没有用户允许，绝不拿 `video/downloads/interesting` 文件夹下的视频做调试/测试（成人内容）。
- **发给 Codex 的可执行指令一律用围栏代码块**（一键复制），不用引用块。
- 绝不向用户索要任何密码（走 Secure Vault）；不复述/保存 token、chat ID、密码、配对码、私钥等。
- PPT：文字原生可编辑文本框、图片独立可替换对象；每次附设计简报（2–3 色 Hex、中文字体、大留白+一页一观点、图片风格、放大关键数字）；业务培训用成熟专业工程师语言，不用幼稚比喻。
- Muse 直接写代码仅限：几行小修补、紧急堵漏、两实现方都没额度时。大改动、新功能、跨模块重构一律走实现方（Codex/Claude Code）。实现方必须自己编过、跑过测试再交回。
- 沉默视为不继续；不主动重提已放弃方案；不追问等用户回音的事项。
- 用户说「按刚才的方法」即按已建立的流程执行，不重问需求。
- **Google AI 学生优惠无合规路径**（中国大陆不在覆盖范围），借身份/伪造（含 tgbot-verify）已明确拒绝，不再重提、不协助。
- Oracle Cloud 没有土耳其区；免费 tier 一账号一 home 区（东京），同卡开第二免费账号违规。土耳其订阅折扣已基本被抹平，不再主动提。
