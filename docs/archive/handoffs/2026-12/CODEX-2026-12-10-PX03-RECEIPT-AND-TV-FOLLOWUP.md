# 2026-12-10 PX-03 回执核对与 Muse 接续

## 12-09 晚间真机结果

核对开始时 HEAD 为 `9f6f095ceeb536ad1a2071d2000c45e148f57093`，`git diff --binary` 的 SHA-256 与晚间 Muse 回执中的跟踪差异 `9b855551ac79befba1045241be1a333dc8e96986364fbfe31fb2ae9f47a3cd3d` 一致。回执另附当时的未跟踪文件校验清单哈希，本次独立比对范围为 HEAD 和跟踪差异。此批仅同步文档。沿用上轮的 iPhone 13 模拟器五套件 608 测（1 跳过、0 失败）、NastartTVTests 129/129 及 iOS/tvOS 通用 Release 编译记录。[原画锁顶实现和离线验证](./GEMINI-2026-12-09-PX03-ANTI-PING-PONG-ORIGINAL-LOCK.md)

| 场景 | 证据与判定 |
| --- | --- |
| iPhone 13 双脉冲防回荡 | Debug `7ab2f7cf…` 于 22:18:06 保数据覆装。《凛冬将至》首次恢复原画 `055DCFCD` 于 22:21:24.222 提交，第二次回落 `FC9005F4` 于 22:22:26.527 提交 12 Mbps，相隔 62.305 秒。脱敏日志中该 trace 162 条巡检均见 `upshiftMaxAllowedCeiling=12000000` 和 `upshiftOriginalLocked=true`，111 条为 `noUpgradeCandidate`，其他升档资格连续满足 115.984 秒。第二次撤限后观察 171.512 秒，无新的自动升档请求或原画提交。 |
| iPhone 13 显式 Off 与 AX | 独立无参数窗口，已核日志记录 `7C948150 → 97567E68 → 24BA1029` 两次请求均携带音轨 1、字幕索引 `none`，并分别提交。Muse 确认回 Auto 后四次 AX 查询均返回（1.701、1.487、2.418、1.623 秒），字幕面板仍选中 Off。AX 证据范围是约 12 秒窗口。 |
| 仍需真机复验 | 已授权的真实外置 SRT 和 PGS 活动 cue 实屏，启用字幕时与 Off 的同片同 cue 对照，AX 长窗，非默认偏好与快速连点换集，真实 Jellyfin／Emby／Plex／SMB 章节与配对首帧计时。上轮 iPad 的 Jellyfin 同季断点、跨季从头和隔离 MKV 章节证据继续有效。 |

全部时间为北京时间。Muse 已结束两个 iPhone 13 测试窗口、关闭自有 WDA 转发并恢复普通启动。[最新复验回执](./MUSE-2026-12-09-PX03-ORIGINAL-LOCK-DEVICE-RETEST.md) · [上轮四端回执](./MUSE-2026-12-09-PX03-PX12-PX15-DEVICE-RECEIPT.md)

## 装机清单

使用 `/Users/lagransun/workspace/Nastart` 当前完整工作树，纳入现有未提交与未跟踪源码。保留原工作树、设备数据、账号、NAS 配置、证书校验、CarPlay 禁用和 tvOS Release 的有效 CloudKit 描述文件门槛。每台在开始前现场核设备和包身份。记录设备型号、系统、连接、UDID、源码与未提交输入校验、构建时间、配置、包路径、程序和适用 dylib 的 SHA-256、严格验签结果、安装身份及无参数启动。身份匹配可继续使用该包。需要更新时保数据覆装，验证原偏好及正常启动。原始设备证据与凭据留本机。

| 设备 | 最后已知安装 | 本次处理 |
| --- | --- | --- |
| Apple TV 4K 三代 | Debug `54799e55…`，早于 DSM 批次诊断，末次 `TVOut` 与 `Main` 背光均关闭 | 优先重签当前 Debug 并保数据覆装，外接屏亮屏后开始。 |
| iPhone 13 | Debug `7ab2f7cf…` | 复核当前包身份，直接接字幕与 AX 独立窗口。 |
| iPad A16 | Debug `aceda106…` | 复核当前包身份，按需保数据覆装，接选集与章节。 |
| iPhone 18 Pro Max | Debug `e3c66682…` | 保持既有配对、签名和原 DSM 域名＋显式端口。本次无独立验收任务。 |

## 复验步骤与回传字段

1. **Apple TV DSM**。同一授权账号和家庭网络，在亮屏条件下各跑独立全量刷新、可选指标重试与服务重探。记录 `Fxx`、`Rxx`、`Dxx` 的归属、尝试次数、状态和脱敏错误码，以及各阶段有数据时的 `connectMs`、`ttfbMs`、`durationMs`。复用连接或计时缺段时保留界面上的空值。检查全量刷新中 `system_info` 落地后才开启可选与发现。若自然遇到资源或存储失败，核对旧值所属批次和当轮错误。遇到 `storage_catalog` 失败时，验证同批 `storage_info` 为 `skipped/CatalogFailed`。检查晚到结果不会覆盖较新批次。把新包全刷的 `system_info`／`directory_shares` 对照历史 18,290／18,289 ms，分别保留冷启动及重试结果。旧包缺分段时间，连接池争用的解释仍需新包现场数据确认。[DSM 实现交接](./GEMINI-2026-12-09-TV-DSM-BATCH-DIAGNOSTICS.md)
2. **iPhone 13 与 iPad 字幕**。先找已授权实际外置 SRT，记录来源、实际轨号、可见台词与时钟。另用已知活动 cue 核内嵌 PGS，同一 cue 做启用、显式 Off 与恢复对照，保留切档前后实屏。回 Auto 后按正常频率记录较长 AX 窗口、每次查询耗时、当前页面及失败类型。仍缺授权样本时回传缺口。菜单勾选和内部 cue 日志只作辅助。
3. **PX-12 与 PX-15**。用可验证断点的真实剧集，先设置非默认倍速、方向和清晰度，核对同季、跨季及快速多次点击后的最终目标。回传点按时序、最终集、首帧、续播点及 trace，检查是否有非最终目标实际提交或出画。真实 Jellyfin／Emby／Plex／SMB 逐来源记录章节来源、列表、高亮、目标与实际 seek 时刻。首帧比较保留同片同轨同档、同网络和相同计时边界，记录实际路线和冷暖状态。隔离 MKV 仅保留既有对照价值。[选集与章节实现交接](./GEMINI-2026-12-09-PX12-PX15-EPISODES-AND-CHAPTERS.md)
4. **Apple TV 实体遥控与音画**。在 HDMI 实际输出条件下，用实体 Siri Remote 验证单片六键焦点、Menu/Back、更多设置→章节，以及 Jellyfin／Emby／Plex／SMB 四来源的队列。记录实体按键、落焦、播放和返回画面及 HDMI 现场音画。音频独立项按各自既定样本和物理取证规则进行。[音频验收矩阵](../../../testing/AUDIO-ACCEPTANCE-MATRIX.md)

每个失败或阻塞回传包身份、北京时间、设备、步骤、预期与实际、脱敏截图和日志窗口。保留真实媒体和源目录只读。结束时停止测试进程、自有采集与转发，清临时测试环境并核普通启动。
