# Nastart 全局审计修复任务书

2026-12-01 · 工作区 /Users/lagransun/workspace/Nastart · 排期基线 aa35948e 加现有未提交和未跟踪源码

任务沿用全局总表的 A、B 编号及 Codex 复核补充的 C 编号。Muse 用签名 Debug 包 `3176c582` 在双机验过 T01 回填保护与 T02 重开读取。隔离 iOS 宿主补验 6/6。T03 的同源独立候选已通过 macOS 协议定向 24 项和 iOS 宿主 2 项。 [全局核查总表](GLOBAL-AUDIT-AND-OPEN-ITEMS-CHECKLIST-2026-12-01.md) · [双机回传与隔离证据](../archive/handoffs/2026-12/MUSE-TO-CODEX-2026-12-01-AUDIT-T01-T02-DEVICE-ACCEPTANCE.md) · [T03 候选](../archive/handoffs/2026-12/CODEX-2026-12-01-AUDIT-T03-TRUST-START.md)

## 负责人和顺序

- **Codex** 负责 DSM 连接与凭据、证书、Agent、事项、云同步、iOS 播放主链及发布。负责本方编译和离线回归、Gemini 补丁复核与集成，并维护共享状态。
- **Gemini** 负责 TMDB 凭据、SFTP 与 FTPS 回归、原生媒体库、Apple TV 播放、主题及本地化。每批在独立同源目录工作，交付源码差异和验证记录。
- **Muse** 负责签名更新、保留数据覆装、逐项真机调试与取证。用户转发每批指令，Muse 回传后由 Codex 接续分析和分派。

```mermaid
flowchart TD
    A["T01 DSM 凭据 · Codex"] --> B["T02 TMDB 凭据 · Gemini"]
    B --> C["T03、T04 证书与 Agent · Codex"]
    C --> D["T05～T07 DSM、事项与云同步 · Codex"]
    C --> E["T08～T10 协议与媒体库 · Gemini"]
    D --> F["T11 iOS 播放 · Codex"]
    E --> F
    E --> G["T12 Apple TV 播放 · Gemini"]
    F --> H["T13、T14 界面与文案 · Gemini"]
    G --> H
    D --> I["T15 Release、Sandbox 与生产云 · Codex"]
    H --> I
    V["每批独立真机验收 · Muse"]
    A -.-> V
    E -.-> V
    F -.-> V
    G -.-> V
    I -.-> V
```

先按 **T01 → T02 → T03 → T04** 提交，签名和设备窗口可用时按同序验收。T01、T02 的修改文件独立，可同时准备，整合后各自记录验收结果。后续按表中的依赖推进。某批等待设备、服务或签名时，记录停点，继续可独立实施的批次。

> **分工变更注记（2026-12-01）**：Codex 完成 T01～T03 合入与 T03 签名构建后本周额度耗尽；自 **T04 起原标注由 Codex 负责的代码开发批次均改由 Gemini 接手实施与离线/模拟器验证**，真机构建、签名与实测由 Muse 执行。

## 修复与验收

| 批次 | 实施范围 | 离线通过条件 | Muse 真机验收与依赖 |
|---|---|---|---|
| **T01 · Codex** | **DSM 记住信息提交边界**。A-P0-03。在 LaunchpadConnectionViews.swift 的连接表单中隔离草稿与持久化，核对现有 Keychain 接口。 | 改任一开关后取消、返回、登录失败均保留原条目。成功保存时才执行记住策略，覆盖旧配置及冷启回填。 | 先 iPhone 13，再 iPad。记录取消或失败后原连接仍可恢复。成功关闭记忆只在无真实 DSM 凭据的独立环境验证。 |
| **T02 · Gemini** | **TMDB API Key 替换**。A-P0-04 的 TMDB 子项。范围为 TMDBSettingsView.swift 的凭据实现和对应隔离测试。 | 虚拟 key 覆盖首次保存、替换、明确删除、注入写入失败。失败后原记录仍可用。 | 用测试凭据验证重开设置页的保存、替换和删除。强制写失败采用离线证据。 |
| **T03 · Codex** | **证书信任与网络会话**。A-P0-01、A-P0-04 的 WebDAV 信任、C-P2-01 的 DSM 生命周期。覆盖 CertificatePinStore、DSM transport、WebDAV 请求和注册表。 | 同证书可连；证书变化经确认才替换；写失败保留旧记录；并发读写一致。回归系统信任、WebDAV 目录／Range、FTPS 自签及探活资源释放。 | 隔离 TLS 服务验原证书、轮换、拒绝和取消。获准窗口回归 DSM／WebDAV／FTPS，保持生产证书。 |
| **T04 · Gemini（发现 d 真机通过，配对项待码）** | **Agent 配对、保活与候选身份**。A-P1-04 的 Agent 部分、C-P1-02、C-P2-01 的 Agent 部分、C-P2-02 及发现 d。覆盖 AgentClient、配对／状态页、AppStateStores、LaunchpadServiceIdentity、ServiceWebUIProber、agent/ 的状态与契约。 | 验 API v1、旧/空 token、首配、重配、断开、瞬态失败。核候选身份、配对提交后恢复、session 清理、Agent-only 握手／快照职责及 `nastart-agent-spk-agent-1` 告警过滤与既存告警自动结算（Python 35/35、NetworkMedia 6/6、模拟器 19/19 通过；`2550c2e2` 双机通过发现 d 清理与无新误报）。 | iPhone 13 和 iPad 独立配对并查 QR、重试与状态变化须用户提供配对码后推进。先用隔离 Agent。依赖 T03 的信任口径。 |
| **T05 · Gemini（真机 `e5b520b5` 主项通过，切网/119 待窗）** | **DSM 端点、探活和文件浏览**。A-P1-04 的 DSM／服务部分、A-P1-05 的文件／设备部分。覆盖 `ServiceEndpointOverrides` 隔离与旧键迁移、Tailscale/`accessLocation`、Wi-Fi→蜂窝清 `lanAddress`、`119` 恢复、手动/前台互斥、断连状态统一、目录截断/误空/搜索/外部打开、设备诊断及 Agent 15 分钟 `.stale` 定时器。 | 多来源端点互不串用，重连拒绝旧结果，目录区分空／失败／截断，覆盖端点真实探活、`119` 会话重建重试及手动刷新与前台刷新互斥（模拟器 `T05EndpointAndBrowserTests` 等 33/33 通过；iPhone 13 / iPad 双机通过 `e5b520b5` 主项，所缺「访问位置」文字标题已并入 T06 补齐）。 | iPhone 13／iPad 验浏览、状态、自定义端点探活与刷新；切网剥离过期 `lanAddress`、iPhone 18 域名加端口与 `119` 重建待蜂窝窗口补验。 |
| **T06 · Gemini（iPad 通过、13 返工已修待复验）** | **自动检测与通知调度**。A-P1-03、A-P1-05 的事项部分（含 T05 小修「访问位置」文案/AX 标签及 `ENABLE_DEBUG_DYLIB=NO` / 日历宽度 / 同日延后至明天）。覆盖证书／域名健康、告警合并、Snooze、详情状态、通知时钟和取消。 | 未知数据与断连不改现有事项，同因域名/证书故障合并；原周期内保留 Snooze（同日目标延后至明天同时间）；覆盖 `< 48h` 短期证书、周日可选性、授权变化竞态与取消后的迟到通知（`TaskAutomationTests` 8/8、模拟器 `TaskNotificationTests` 等 228 项执行/1 既跳过/0 失败通过）。 | 13 重点复验「Debug ·」标记、详情日内时间、「访问位置」标题与 AX 标签及周日可选；iPad 复验同日目标延后明天同时间与日历周日宽度；15 秒入口用明确 `Text(verbatim:)` 标记 `Debug`。 |
| **T07 · Codex** | **CloudKit 合并与 Plus 门控**。A-P1-01、A-P1-02、C-P1-01、C-P2-06。覆盖 iOS／tvOS 同步 Store、启动流程和执行入口。 | mock 覆盖首次写入期间新编辑、双向改动、删除／恢复、账户变化、部分失败、到期及跨配置偏好。 | 先验本地行为和界面，真实云及 Sandbox 归 T15。新权益数量和电视付费主题需产品口径，现有同步门控可独立修。 |
| **T08 · Gemini** | **SFTP 根目录和连接复用**。C-P1-04、C-P1-05。范围为 SFTPClient.swift、NIOSSHSFTPTransport.swift 及协议测试，联动 B-04 的 FTPS 回归。 | 隔离夹具覆盖选定根、权限、TOFU、取消、并发首读及句柄释放，复验 FTPS 续段及 TLS。 | 用隔离来源逐端查浏览、播放、seek 和取消。已有 SMB 越根继续独立追踪。 |
| **T09 · Gemini** | **Audio Station 与 Navidrome**。A-P0-04 的两库安全部分、A-P1-06 的两库功能部分、C-P1-03、C-P2-07。按认证和 session、分页／搜索、菜单读屏先后交付。 | 核认证兼容，覆盖断开、换来源、快速切页、超过首批条目、文件夹／歌单及本地续播。 | B-04 查真服务直通／转码、搜索、队列和自签。iPhone 13 查窄屏与读屏，iPad 查列宽与大字号。信任行为依赖 T03。 |
| **T10 · Gemini** | **Emby 与 Plex**。A-P0-04 的 Plex HTTP 部分、A-P1-06 的两库功能部分、C-P1-07、C-P2-03、C-P2-05 的 iOS 部分。覆盖两库 Store、视图和共享客户端。 | 查子级分页、搜索、加载中断开、取消清理、PIN 重开、断点新旧选择、上报失败和外挂字幕。 | B-04 用隔离服务验 PIN、登录、实际播放路线、字幕及停播位置。电视播放器问题归 T12。 |
| **T11 · Codex** | **iOS 播放与来源集成**。A-P0-04 的 Jellyfin 登出部分、A-P1-06 的 Jellyfin／File Station／入口部分、A-P1-07、A-P1-08、C-P2-04、C-P3-01。按会话与入口、PiP 与视频、音频队列、网络来源逐件交付。 | 查 PiP 关闭与恢复、失败退出、锁屏所有权、切曲倍速、外挂字幕、续播／seek 和释放。涉及网络来源回归 T08～T10 受影响路径。 | B-01、B-02 查睡眠、字幕、竖屏和 PiP。按实际引擎及格式记录证据。Jellyfin 401、SMB 和弱蜂窝仍按 B-07 分开验。 |
| **T12 · Gemini** | **Apple TV 播放对等**。A-P1-09、C-P2-05 的 tvOS 部分。覆盖音频结束态与元数据 TLS、Plex 停止与选轨、Emby 续播入口、字幕／HDR 菜单。 | 核停止上报、选轨恢复、空字幕／AVPlayer 能力、目录旁路、本地断点及返回键。共享客户端边界继承 T10。 | B-05 查收藏／已看、DSM 外挂、真实 HDR／Dolby Vision 输出和实体遥控焦点。主题付费策略随 T07 产品口径。 |
| **T13 · Gemini** | **三主题、布局与导航**。A-P2-01、A-P2-02、A-P2-03、A-P2-04 保留部分。覆盖末端页面表面色、对比度、宽度、空态及确认。 | 检查颜色、材质与可读宽度来源。区分 iPadOS 16／17 与 18+ 导航实现，覆盖 Tab 往返和确认后取消。 | 深浅色分别查三主题，iPhone 13 查窄屏，iPad 查宽屏和导航，iPhone 18 查在位系统。与 T11 重叠的播放器文件在释放后修改。 |
| **T14 · Gemini** | **文案、本地化与冗余清理**。A-P3-01、A-P3-02、A-P3-03 保留部分。覆盖服务能力提示、真实可达的中英字符串、无障碍和已确认死分支。 | 按运行入口核字符串与读屏语义；覆盖 Web、音频后备和 ISO 外部交接，再清不可达分支。依赖 T11～T13。 | 中英重点页面与 VoiceOver 抽查，Apple TV 以实体遥控确认焦点与退场。 |
| **T15 · Codex** | **签名发布与生产同步**。B-06、C-P1-06。确认电视 CloudKit 开关、签名及容器与 iOS 配置。 | 无签名归档与离线配置核对，覆盖商品 ID、Info.plist、entitlements、Scheme、Release 能力及 SDK 警告。 | 具备付费账号、生产容器和分发决策后验 Sandbox 购买／恢复／到期及跨端云同步。发布提交按用户决定执行。 |

### 既有验收与撤回项

| 编号 | 接续 |
|---|---|
| B-01 | `3176c582` 本轮无音频播放窗口。待有效窗口补手动展开和本曲停止。复现的菜单问题归 T11。 |
| B-02 | iPhone 13 包 `0761620a` 已过双页签读数、复位与切轨／重进／跨片保存。T11 补同句录屏量化方向、seek、竖屏、SRT／ASS、PiP 和其余设备。 |
| B-03 | iPhone 13 包 `0761620a` 已过日历收起、0 天保存与 60 秒提醒窗口流转。T06 补 60 秒实弹与冷热态点击。 |
| B-04 | T08～T10，按协议、服务和设备记录。 |
| B-05 | T04／T06 验 Agent、通知和存储指标，T12 验电视功能。 |
| B-06 | T07 可先完成云夹具，T15 接真实签名与生产条件。 |
| B-07 | Codex 在 T05／T11 补连接与播放，Gemini 在 T13／T14 覆盖焦点及读屏。SMB 越根由 Gemini 在 T08 后另交源边界补丁，经 Codex 复核、Muse 验收后才关闭原 blocker。受损剧集等健康源。弱蜂窝及 PX-03 按[需求总账](PLAYBACK_EXPERIENCE_PRIORITIES.md)验收，PX-04 继续暂缓。 |

从修复范围撤回 A-P0-02 的 Navidrome 越界，以及复核已推翻的子项。包括 Subsonic 明文密码拼入 query、AVPlayer 暂停调倍速无效、音视频倍速顺序不同、电视音频无退出路径、FilePreview 外部分享不可达。保留各自已经证实的边界。

Muse 附带发现随原批处理。T11 核片尾 1:39:26 的「从头播放」、选字幕轨收起面板和进度条拖动。T06 核 15 秒通知点击路由，T14 对齐横幅文案。T04 关联 Agent 容器告警与实时握手／服务探活。 [总表归口](GLOBAL-AUDIT-AND-OPEN-ITEMS-CHECKLIST-2026-12-01.md)

## 每批交接与关闭

1. **开工。** 登记 HEAD、已有未提交与未跟踪源码、实际占用文件及构建资源。Gemini 从独立同源副本开始；Codex 合入前核基线和补丁。按当前交接核资源占用，历史设备记录只作参考。 [项目规则](../../AGENTS.md) · [并行开发约定](../development/CODEX-CLAUDE-COLLABORATION.md) · [当前接续](../handoffs/CURRENT-PLAYBACK-HANDOFF.md)
2. **交代码。** 实施者回传问题编号、源码或补丁、实际改动文件、构建与离线测试结果、未测和失败证据。Codex 集成后更新相关架构映射、总账和矩阵。 [播放架构](../architecture/VIDEO_PLAYBACK_PIPELINE.md) · [播放功能矩阵](../testing/PLAYBACK-FUNCTION-MATRIX.md)
3. **上真机。** Muse 逐机重新核名称、型号、系统、UDID、连接及已装包身份。记录代码基线、配置、构建时间、包路径及可执行 SHA-256。需更新时使用已核签名的包保留数据覆盖。播放记录入口、实际路线、引擎及实屏结果。失败附最短复现步骤和脱敏日志或截图。蜂窝窗口停止流量后核原 Wi-Fi 和状态栏。 [真机手册](../development/PHYSICAL-DEVICE-REMOTE-CONTROL.md) · [播放调试规范](../handoffs/PLAYBACK-DEBUG-RUNBOOK.md)
4. **关闭。** 离线通过记「代码通过」。独立真机或该条指定证据齐备后记「验收通过」。失败回到同一问题编号，修后重测失败点及相关用例。无法重复的实机、签名或服务条件明确标记，独立批次继续。

## 可转发指令

**Gemini · T02**

```text
Nastart 工作区在 /Users/lagransun/workspace/Nastart。先读 AGENTS.md、PROGRESS.md、docs/handoffs/CURRENT-PLAYBACK-HANDOFF.md 和 docs/project/GLOBAL-AUDIT-REPAIR-PLAN-2026-12-01.md，只实施 T02（A-P0-04 的 TMDB 子项）。

从包含当前未提交和未跟踪源码的独立同源目录开始。范围是 ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TMDBSettingsView.swift 中 TMDBCredentialVault 的保存逻辑及相关隔离测试。Codex 已静态确认保存会先删旧记录。首次保存、替换、显式删除都要可用，并用虚拟 key 验证写入失败时旧记录仍保留。编译或跑测试前协调独占构建资源。

交付补丁或提交、基线、改动文件、测试命令和结果、失败及未测项。月度交接放 docs/archive/handoffs/2026-12/。由 Codex 集成并交 Muse。设备和 NAS 保持不接触。
```

**Muse · T01，收到补丁和验证后使用**

```text
Nastart 工作区在 /Users/lagransun/workspace/Nastart。收到 Codex 当批的源码或补丁、离线验证结果和包身份后，只验 T01 / A-P0-03。先读 AGENTS.md、当前交接和真机手册。

核 iPhone 13 的当前身份、签名及装包哈希，必要时保留数据覆盖并确认启动，再独立核 iPad。分别改「记住密码」和「记住填充信息」，覆盖取消、返回、失败后旧配置回填。成功关闭记忆只在无真实 DSM 凭据的独立环境验证。以连接可恢复和脱敏状态作证。

逐机回传 T01、源码或补丁、配置、构建时间、可执行 SHA-256、安装和启动证据、逐场景状态。失败附最短步骤、预期和实际、截图或脱敏日志及收尾结果。Codex 继续修正同一问题。
```
