# Muse 验收：第 6 号（事项与通知）+ 第 7 号（Apple TV 功能对照）真机验收（2026-11-30）

## 0. 构建核对

| 设备 | 构建 | 校验结果 |
| --- | --- | --- |
| iPhone 13 / iPad A16 | Nastart.app 可执行文件 SHA-256 `639dbce831cf7d736e2346e2277cfbe005ed8ca12263ab7563d211a2e496b556` | 与第 7 号交接一致，已装机并拉起 |
| Apple TV 4K | NastartTV.app 可执行文件 SHA-256 `d0fffd68a512fc1c890112255c7df3b92bfb696f75dbc7b4918891f185478493` | 与第 7 号交接一致，已装机并拉起（`devicectl device process launch`） |
| iPhone 18 Pro Max | — | 不在家（`devicectl` 状态 `unavailable`），晚间回连后补装 |

校验方法：Mac 上对 `~/Library/Logs/Nastart-iOS-20261129/Build/Products/Debug-iphoneos/Nastart.app/Nastart` 与 `~/Library/Logs/NastartTV-20261129/Build/Products/Debug-appletvos/NastartTV.app/NastartTV` 做 `shasum -a 256`，与交接文件所列一致；两台 iOS 设备 `ideviceinstaller list` 均有 `com.changliwen.nastart 0.1.0`，TV `devicectl device info apps` 有 `com.changliwen.nastart.tv 0.1.0`。

## 1. B：事项与通知（iPhone 13 + iPad A16）

### B1. 通知权限与送达

| 项 | 结果 | 证据 |
| --- | --- | --- |
| 通知权限横幅 | 两台设备均未出现权限横幅 | 事项 Tab 正常显示监测项，无「一键授权 / 前往系统设置」横幅 |
| 授权状态 | 已授权（间接证实） | 新建提醒保存后，详情页「通知状态」显示「已排定通知」——未授权时无法排定系统通知；故横幅不出现是正确行为，授权弹窗不再触发亦属预期 |
| 1 分钟内提醒按期弹出 | **无法通过 UI 测试**（见 F1） | — |
| 点击通知直达事项 Tab | **未测**（无通知在本次会话内触发） | — |

**F1（设计约束，非缺陷）：提醒创建表单不允许 1 分钟内触发。** 实测：新建提醒表单中「提前提醒」步进器最小值为 1 天（减到 1 天后继续点不再下降）；目标日期须晚于「今天 + 提前天数」，否则出现红色校验「请选择更晚的目标日期，以满足当前提前提醒天数」，保存按钮置灰。因此经 UI 能创建的最早触发时间也在明天，无法造出 1 分钟内到期的事项。120 秒内改用秒级 `UNTimeIntervalNotificationTrigger` 的机制仅由单测覆盖（交接称 `TaskNotificationTests` 2/2 通过）。如需真机验证 1 分钟送达，需 Codex 提供测试入口（如允许提前 0 天或直接指定触发时间），或由自动检测造出紧急事项。

### B2. 取消 / 延后 / 完成 / 删除与立即检测（iPhone 13）

| 操作 | 结果 | 证据 |
| --- | --- | --- |
| 静默提醒开 | **通过** | 开关置 ON 后「通知状态」由「已排定通知」变为「已静默」 |
| 静默提醒关 | **通过** | 开关置 OFF 后「通知状态」恢复「已排定通知」 |
| 延后 1 天再次提醒 | **异常（见 F2）** | 详情见下 |
| 标记完成 | **通过** | 待处理列表中消失，进入「历史」，详情「通知状态：已完成」，完成时间 2026-11-30 |
| 删除事项 | **通过** | 另建一提醒，在详情页点「删除事项」后待处理列表恢复「暂无待处理」 |
| 立即运行自动检测 | **通过** | 点击后时间戳由 10:24 更新为 10:38，监测项刷新：证书剩余 65 天、域名 nas.example.invalid 已配置、服务 63b7d538e462（当时已连接）、存储 DS918+ 占用 4% |

测试用提醒：类型「证书」，检查 NAS 证书 DS918+，目标日期 2027-02-03，提前 14 天，下次提醒 2027-01-20。两条测试提醒均已处理完毕（一条完成进历史，一条删除），待处理列表已清空，无残留。

**F2（延后逻辑异常，需 Codex 核查）：** 对上述提醒点「延后 1 天再次提醒」后，详情页变为：目标日期 2026-12-01（原 2027-02-03）、下次提醒 2026-11-17（原 2027-01-20）、通知状态「已进入提醒窗口」。这不是「+1 天」：目标日期直接跳到明天，下次提醒 = 目标日期 − 14 天 = 11-17，且该日期已是过去（今天 11-30），故状态变为已进入提醒窗口。预期行为应为下次提醒由 2027-01-20 推后至 2027-01-21，目标日期不变。请核查 `snoozeTask` 的日期重算逻辑。

### B3. 跨端不一致（iPhone 13 vs iPad A16，同一时间段内多次复核）

| 项 | iPhone 13 | iPad A16 | 备注 |
| --- | --- | --- | --- |
| Agent 服务状态 | 在「已连接 / 未连接」之间翻转（10:22 未连接横幅 → 10:24 已连接 → 10:38 已连接 → 10:48 未连接） | 始终「未连接」，文案为「配对 Agent 后可监测状态」 | iPad 似未配对 Agent；iPhone 13 的 Agent 连接本身不稳定 |
| DS918+ 存储空间占用 | 4% | 16% | NAS 实际主卷约 6%（7.0Ti 卷，已用 375Gi，`/Volumes/home` 的 `df` 结果）；iPad 的 16% 与电视启动台「缓存 16%」数值相同，疑似取错指标或取了另一卷 |
| 证书 / 域名 | 剩余 65 天、nas.example.invalid 已配置 | 相同 | 一致 |
| 立即检测 | 时间戳正常更新 | 时间戳正常更新（08:49 → 10:46） | 两端检测均可运行，但结果不一致 |

另：iPhone 13「历史」中出现一条自动检测产生的记录「NAS Agent 连接中断，未连接到 63b7d538e462 的 Agent 服务」，与 Agent 连接翻转的现象吻合。

## 2. A：Apple TV 4K（第 7 号）

### 已验证

- 应用可拉起：`devicectl device process launch com.changliwen.nastart.tv` 成功，截图显示启动台正常：Synology DSM DS918+ 在线（运行 18 天 1 小时）、CPU 15%、内存 21%、缓存 16%、Docker 10/18 镜像启动、收藏 1（homepage 运行中）。

### 未测（阻塞原因见下）

| 项 | 状态 |
| --- | --- |
| A1 Emby 与独立媒体入口（登录/读库/继续观看/起播；Navidrome / Plex / Audio Station 入口） | 未测 |
| A2 Jellyfin 收藏/已看与焦点返回（顶栏切换、详情页焦点、收藏/标为已看写回服务端、Menu 逐层退回） | 未测 |
| A3 同目录外挂字幕 + 样式延时 + 断点还原（.srt/.ass 默认激活、字号/位置/±0.5s、Menu 仅关面板、音轨/字幕断点还原） | 未测 |
| A4 HDR 与动态范围输出（HDR 徽标、自动匹配/优先 HDR10/锁定 SDR、Menu 退出后系统画面恢复） | 未测 |

**阻塞：电视遥控操作无远程通道。** 已在 Mac 上经 pipx 装好 pyatv 0.18.0 并扫描到电视（Appletv，192.0.2.10），但其 AirPlay / Companion / RAOP 三个服务均为 `PairingRequirement.Mandatory` 且无已存凭据，需电视屏幕上显示的配对 PIN 才能配对。用户当前不在家（iPhone 18 已带出），无人可读 PIN。`devicectl` 只能拉起应用与截图，不能发送遥控器按键。A1–A4 需用户回家后用实体遥控器操作，或回家后先做一次 pyatv 配对（配对一次后即可远程遥控）再由 Muse 复核。

## 3. C：第 4–5 号服务端实测项

| 项 | 状态 |
| --- | --- |
| Audio Station 直通/转码 | 未测。按第 4 号用户定夺，Audio Station 暂不做 |
| Navidrome 队列拖拽与暂停恢复 | 未测。NAS 上未见 Navidrome 在跑（4533 端口无有效响应；用户已确认 NAS 上目前只有 Jellyfin 在跑） |
| SFTP/FTPS 真实服务端首播 | 未测。NAS 22 端口开放（SFTP 可达），但应用内未配 SFTP 服务端，未做首播 |
| Emby（第 4 号第 1 件） | 未测。NAS 上无 Emby 实例（8096 为 Jellyfin 占用，已确认 Jellyfin Server 12.4.0 健康） |

## 4. 其他说明

- **磁盘清理补传已完成**：`~/Library/Logs/nastart-move-missing-20261129.log` 已出 `MOVE_MISSING_DONE_MARKER`，6 个漏传目录逐一核对 local=nas（AudioOpt 1.4G、Licenses-mx6zve 1.9G、Piece2 1.4G、Privacy-EtFMaa 1.8G、Queue 1.4G、ThumbLocal 1.4G）。删除本地 17 个目录 + StoreKit 部分的前提已满足；Mac 磁盘可用空间已从 2.1Gi 回升至 21Gi（重启后快照释放所致，删除仍可再释放约 27G）。
- **A1 监控在跑**：Mac 上 `oci_ad1_monitor.sh` 正常（10:17 第 443 次试建，无货）。
- **iPhone 13 WDA 操作记录**：WDA 曾因应用退回主屏导致会话失效，改用 `nohup idevicedebug run com.changliwen.nastart` 常驻拉起后恢复；UISwitch 须用元素 click，坐标点按无效。
- **待用户回家后补做**：A1–A4 电视交互验收；iPhone 18 回连后补装 639dbce8 包并核对偏好；F2 延后逻辑复核后重测。

## 5. 证据清单

- 构建 SHA：本记录 §0（Mac 端 `shasum -a 256` 实测）。
- iPhone 13 截图（Mac `/tmp`，VM `~/workspace/` 有同名 `_small` 副本）：`shot13_b_01_launch`（主屏）、`shot13_b_02_relaunch`（启动台 Agent 中断横幅）、`shot13_b_06_fg`（启动台 Agent 已连接）、`shot13_b_07_tasks`（事项监测项）、`shot13_b_08_newrem`（新建提醒表单）、`shot13_b_09_type`（类型下拉）、`shot13_b_12_picker`（日历 2027-02）、`shot13_b_13_nov`（日历 2026-11）、`shot13_b_15_adv0`（目标 2026-11-30）、`shot13_b_18_dec1`（校验红字）、`shot13_b_21_saved`（保存后表单）、`shot13_b_27_monitor`（监测项）、`shot13_b_28_detect3`（检测 10:38）、`shot13_b_31_pending2`（待处理出现提醒）、`shot13_b_32_detail`（详情：已排定通知、下次 2027-01-20）、`shot13_b_33_mute`（静默后：已静默）、`shot13_b_34_unmute`（取消静默：已排定通知）、`shot13_b_35_snooze`（延后后回待处理，角标「即将到期」）、`shot13_b_36_snooze2`（延后后详情：目标 2026-12-01、下次 2026-11-17、已进入提醒窗口）、`shot13_b_37_complete`（完成后回列表）、`shot13_b_38_history`（历史：已完成 + Agent 中断记录）、`shot13_b_39_histdetail`（历史详情只读）、`shot13_b_40_delete`（删除后待处理为空）。
- iPad 截图：`shot_ipad_b_01_launch`（启动台）、`shot_ipad_b_03_tasks`（事项监测项：存储 16%、服务未连接、检测 08:49）。
- Apple TV 截图：`tv_shot_a01`（AirPlay 待机屏）、`tv_shot_a03`（启动台）。
- 关键日志/命令：`~/Library/Logs/nastart-move-missing-20261129.log`（补传完成）、Mac `df`（NAS 主卷 7.0Ti/6%）、`curl http://192.0.2.10:8096/health`（Healthy）、`curl http://192.0.2.10:8096/System/Info/Public`（Jellyfin 12.4.0）。
