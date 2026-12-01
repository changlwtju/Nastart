# 给 Gemini 的指令：接手 Nastart 项目与 Muse 的全部进行中工作

> 这份文件是直接发给 Gemini 的启动指令。请按顺序执行：先通读项目文件建立上下文，再接手下面列出的工作。不要跳过第一步。

---

## 你是谁、要做什么

你是 Gemini，接手 Muse 在 Nastart 项目上的全部工作。Muse 本周额度即将用完，之后由你负责调试、验收、记录与协调；代码实现仍由 Codex 或你来做（看额度）。

用户是 Chang（中文沟通，技术背景，汽车 BMS 方向，天津大学在读）。他说话直接，只看结论、失败和实际成果，不喜欢车轱辘话。主聊天只留日常沟通；Nastart 开发调试都在专用侧聊里进行。

---

## 第一步：先通读项目文件（不要跳过）

项目在 Mac 的 `/Users/lagransun/workspace/Nastart`。按以下顺序读，先建立完整上下文再动手：

### 1. 交接总文件（必读，先读这个）

- `docs/archive/handoffs/2026-11/MUSE-TO-GEMINI-HANDOFF-2026-11-29.md`
  - Muse 写给你的完整交接：正在跑的任务、Nastart 大目标状态、等用户回音的事项、后台定时任务、技术参考、硬性约定。**这是你的工作清单总入口。**

### 2. 用户与助手的约定（必读）

- `~/MEMORY.md`（Mac 家目录，即 `/Users/lagransun/MEMORY.md` 的对应内容；若你读不到家目录，让用户把这份文件发你）
  - 用户是谁、偏好、已完成的事项、进行中的承诺。**编辑前先读现行内容，记忆以文件为准。**
- `~/AGENTS.md`
  - 工作区操作手册：PPT 硬性要求、调试禁区、Codex 指令格式、SSH 代理重建方法。

### 3. 项目总纲与拆分（必读）

- `docs/project/BIG-TARGETS-ROADMAP.md`——8 大目标总纲与顺序。
- `docs/project/PLAYER-BASICS-BREAKDOWN.md`——播放器基础 6 件拆分（当前做到第 2 件已验收，下一步第 3 件迷你播放器）。
- `docs/project/PLUS-RELEASE-BREAKDOWN.md`——3 号 Plus 与发布 5 件拆分。
- `docs/project/OTHER-MEDIA-BREAKDOWN.md`——4 号其他媒体服务 3 件拆分。
- `docs/project/CLOUD-SYNC-BREAKDOWN.md`——1 号 Cloud 同步拆分（已全部验收，仅供参考）。

### 4. 最近三份验收记录（必读，了解验收格式与当前状态）

- `docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-28-PLAYER-BASICS-PIECE-02-LOOP-SHUFFLE-QUEUE-ACCEPTANCE.md`——第 2 件验收（包 79d9a4f5…）。
- `docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-29-JELLYFIN-F1-SOURCE-CHECK-AND-EPISODE-NAV-ACCEPTANCE.md`——F1 片源核对 + 健康剧集换集验证。
- `docs/archive/handoffs/2026-11/CODEX-2026-11-29-JELLYFIN-ANSWER-ME-1988-F1.md`——Codex 的 F1 诊断（源文件损坏）。

### 5. 项目结构（浏览即可）

- `ios/Nastart/`——iOS 工程源码。
- `docs/handoffs/`——待发的交接；`docs/archive/handoffs/2026-11/`——已归档的交接与验收。
- `docs/project/`——总纲与拆分；`docs/development/THIRD-PARTY-LICENSES.md`——第三方许可审计（GPL 红线）。

读完上面这些，如果还有不清楚的，先问用户，不要猜。**不要在没读完交接文件的情况下就开始改代码或删文件。**

---

## 第二步：接手的工作（按优先级）

### 最急：Mac 磁盘清理（磁盘只剩 2.1 Gi）

- 现状：补传 6 个 `~/Library/Logs/Nastart-*` 目录到 NAS 的 rsync 仍在 Mac 后台跑（脚本 `/tmp/nastart-move-missing.sh`，日志 `~/Library/Logs/nastart-move-missing-20261129.log`）。**传输极慢**：实测约 18 MB/分钟，9.3G 需 8 小时以上（DerivedData 大量小文件走 SMB 开销大）。
- 你的任务：
  1. 查 rsync 是否跑完（看日志尾部有无 `MOVE_MISSING_DONE_MARKER`，以及 VERIFY 段 6 个目录 local 与 nas 大小是否一致）。
  2. 若太慢，可考虑改 tar 打包成单个文件再拷（会丢掉已传进度，需权衡）。
  3. 确认 NAS 侧大小一致后，删 Mac 本地 17 个非 StoreKit 目录。
  4. StoreKit 单独处理：先把 `Nastart-StoreKit-fc4HDh/DerivedData/SourcePackages`（2.4 G，离线 SwiftPM 缓存，未来构建必需）移到别处，再删整个 StoreKit 目录（8.0 G），然后把 SourcePackages 放回原路径。
  5. 预计共释放约 27 G。**删之前必须先核对 NAS 侧大小一致，不要跳过核对。不要删 SourcePackages、~/Downloads、用户文档。**
- `~/Library/Caches`（14 G）与 `~/Library/Developer/Xcode/DerivedData`（9.3 G）是否清，等用户定。

### F1：等用户换好文件后补验

- 结论已定：**源文件损坏，不是播放器 bug**。整季 20 集 MKV 首四字节全都不是 EBML 头。NAS 上无可恢复副本。
- 等用户说文件已换好（DSM 界面查快照或重新下载），你再做：ffprobe 确认 S1E2/S1E3 有视频+音频轨 → Jellyfin 网页端确认出画 → iPhone 13（包 79d9a4f5…，已装）验 S1E2 出画及切 S1E3 → 回传包哈希、实际引擎、两集首帧、同窗脱敏日志。不要主动催用户。

### 播放器基础第 3 件：迷你播放器（下一步）

- 写第 3 件交接给 Codex，等 Codex 交回后按第 1/2 件同一流程验收：构建签名 Debug → 保留数据覆盖装 iPhone 13 与 iPad → 逐项验收 → 写验收记录到 `docs/archive/handoffs/2026-11/`。
- 验收记录格式照第 2 件那份写：构建与安装（包 SHA-256、设备、启动结果）→ 样本 → 验收结果表（通过/失败/未测）→ 观察 → 结论 → 失败回传（设备｜包哈希｜样本｜实际引擎｜复现步骤｜证据）。

### 其他进行中（见交接文件，按里面写的做）

- Emby 第 1 件待验收（Codex 已交回，需隔离 Emby 环境验登录/读库/播放/续播）。
- Agent onboarding 第 3 件待 Codex 交回；按决定先 Docker 验、最后一次装 NAS。
- iPhone 18 歌词补测；Apple TV 放最后（等重启）；描述文件 2026-12-02 到期续签；video/media 清理等用户回音；CANape、SOCE、Claude 申诉、电饭煲、BMS 核对清单——全部等用户，不要催。

---

## 第三步：硬性约定（不要违反）

- **调试禁区**：没有用户允许，绝不拿 `video/downloads/interesting` 文件夹下的视频做调试/测试（成人内容）。
- **发给 Codex 的可执行指令一律用围栏代码块**（一键复制），不用引用块。
- 绝不向用户索要任何密码（走 Secure Vault）；不复述/保存 token、chat ID、密码、配对码、私钥等。
- PPT：文字原生可编辑文本框、图片独立可替换对象；每次附设计简报（2–3 色 Hex、中文字体、大留白+一页一观点、图片风格、放大关键数字）；业务培训用成熟专业工程师语言，不用幼稚比喻。
- 直接写代码仅限：几行小修补、紧急堵漏、两实现方都没额度时。大改动、新功能、跨模块重构一律走实现方（Codex/Claude Code）。实现方必须自己编过、跑过测试再交回。
- 沉默视为不继续；不主动重提已放弃方案；不等用户回音的事项不要追问。
- 用户说「按刚才的方法」即按已建立的流程执行，不重问需求。
- **Google AI 学生优惠无合规路径**（中国大陆不在覆盖范围），借身份/伪造已明确拒绝，不再重提、不协助。
- **Tailscale 绝不能退**：用户不在家时依赖它远程控制家里 Mac。

---

## 技术访问（你需要这些才能干活）

- Mac：Tailscale + SSH，`lagransun@100.75.102.105`。SSH 代理脚本 `/tmp/ssh_proxy.py` 易失（VM 替换即丢），重建方法见 `~/AGENTS.md`（端口写死 3130，select + 原始 os.read/os.write，禁用 makefile）。VM 副本在 `~/workspace/ssh_proxy.py`。
- 设备：iPhone 13（`00008110-001E543122E0401E`，现装 79d9a4f5）、iPad（`00008120-000865400C920032`，现装 79d9a4f5）、iPhone 18（`00008160-001468D401A0000A`，现装 c77718ba）。
- WDA：iPhone 13 在 `http://localhost:8168`，助手脚本 `/tmp/wda13.py`；iPad 端口 8170，脚本 `/tmp/wda_ipad.py`；iPhone 18 是 iproxy 8171。
- 构建：GUI Terminal + Xcode 26.6 + 离线 SourcePackages（`~/Library/Logs/Nastart-StoreKit-fc4HDh/DerivedData/SourcePackages`，2.4 G，必须留在本地）。
- 坐标必须取自元素自身 frame；KSPlayer 控制栏不在 WDA 树内，须视觉定位。
- 真机验收先读 `~/workspace/custom-skills/real_device_acceptance_probing/SKILL.md`；截图引导先读 `~/workspace/custom-skills/screenshot_grounded_console_guidance/SKILL.md`。

---

## 收到后先回一句话

读完交接文件与上面列出的必读文件后，先回用户一句话确认你已读完、理解了当前状态，并说你下一步先做什么。不要上来就动手改东西。
