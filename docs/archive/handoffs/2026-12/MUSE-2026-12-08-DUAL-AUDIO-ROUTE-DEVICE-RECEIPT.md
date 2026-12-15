# 双口径音频路由日志：iPhone 13 真机回执

北京时间 2026-12-08 07:25–07:32。基于 [验收矩阵](../../../testing/AUDIO-ACCEPTANCE-MATRIX.md)、
[双口径实现交接](GEMINI-2026-12-08-AIRPLAY-ROUTE-DIAGNOSTICS-AND-MATRIX-SYNC.md)
和 [上轮现场与定时到点回执](MUSE-2026-12-08-AUDIO-PHYSICAL-ROUTE-AND-TIMER-RECEIPT.md)。
未改源码、NAS 真实文件、正式歌单、评分、账号、端点与证书策略，不重复验收 AS 拼图或普通歌重选的界面与时钟。

## 签名与设备

- 源码 `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加完整工作树；构建时 tracked diff SHA-256 `fbd4c403d84c9a4ad1416e02fb001eb3befd4a024c62d1ad562a817b2a8ef2e5`，untracked 文件哈希清单 SHA-256 `969a20f14354c0acbee53046e403d4ba29530d9f3665b4e518bff41112ade481`。iOS arm64 Debug 07:25:53–07:26:29，构建后签名，严格验签并二次从 ZIP 读取主程序核对哈希。旧签名归档未覆写。
- ZIP SHA-256 `f3c9760d82d782f5a2f9b819b26d5d263f35821cab6edd441b166c9d3de60d1d`；签名主程序 `ecd835836d72c6f0115b45a4fe37dc5a906da1ece91382152d1ddeb920d8b516`，无单独 Debug dylib。描述文件验证覆盖三台 iOS 设备，有效至北京时间 10:12:36；本轮只覆装需要新日志的 iPhone 13，未启用 CarPlay。
- **iPhone 13**（iPhone14,5，iOS 16.3.1，20D67，`00008110-001E543122E0401E`）USB，07:26:59 保数据覆盖，07:27:01 无参数启动，安装路径变更、观察到 Nastart 启动台。覆盖前后偏好 plist 的 45 键整文件字节一致；首次启动后 45 键，只有 `diagnostics.entries.v1` 改变。设备端主程序并未独立导出，身份由验签 ZIP、包内主程序和覆装/路径核对确定。
- **iPhone 18 Pro Max**（iPhone19,7，iOS 27.0，24A8428，`00008160-001468D401A0000A`）有线，CoreDevice 报 pairingInProgress，但可只读查询 App 和偏好；仍是 `afee8683…` 同次安装路径。原保存 DSM 域名和显式端口字段与上轮同字节值；偏好间隔比较只变诊断与两个 StoreKit 检查时间，不是覆装前后比较；未重登、未重新建立会话或改端点。
- **iPad A16**（iPad15,7，iPadOS 26.6，23G71，`00008120-000865400C920032`）仅无线，原 `afee8683…` 同路径；与上轮只差诊断及两个 StoreKit 检查时间。无 USB 触控窗，未覆装、不重配。
- **Apple TV 4K 三代**（AppleTV14,1，tvOS 27.2，24K122，`00008110-000235903E99801E`）无线可查，仍是 Debug `b1ef30393f41babe2850779c78cf45567ee0d0d166b9a60911fd49f3bbf44e4b` 同路径；与上轮仅多了最近播放键。外接 TVOut 条目报告 backlight off，主显示摘要显示 active，不能据此判断现场电视实际点亮。未操控实体 Siri Remote 或安装新 TV 包；Release 不绕过 CloudKit 描述文件。

## 新字段真机通过；短暂路由反跳单列

Audio Station《爱的飞行日记》，播放代次 1；摘录是设备日志时间，界面触控时间来自 Mac，二者不当成统一时基计算延迟。

| 北京时间 | notificationPreviousRoutes | lastObservedRoutes | toRoutes | 状态 |
| --- | --- | --- | --- | --- |
| 07:29:20.476 | Speaker | Speaker | AirPlay | 选 MacBook Air，暂停 |
| 07:30:48.192 | Speaker | AirPlay | Speaker | 第一次回切瞬间，58.80s，暂停 |
| 07:30:49.650 | Speaker | Speaker | AirPlay | 同代次短暂又报 AirPlay，58.80s，仍暂停 |
| 07:31:16.094 | Speaker | AirPlay | Speaker | 再明确选择手机，系统列表的 iPhone 项下出现本曲，暂停 |

四条 `action=routeUpdated`，`previousRoutePresent=true`，`isPlaying=false`，`wantsPlayback=false`。新字段正确区分通知当步和 App 上一观测；不能把中间一次重报当作已经听到切回或漏音。第一次回切后曾短暂反跳，发生在 Mac 测试收音及恢复设置的同窗，未独立隔离原因；第二次确认手机选择后维持到重新点选时的 Speaker。最后一条日志的第二代次系单独「最近播放」声学取证。未发生 `oldDeviceUnavailable` 或物理耳机/蓝牙断连，不可推断防漏音回归通过。

## 声学取证与现场阻塞

- 临时取消 Mac 静音，内建扬声器为系统输出、内建麦克风采 64 秒。07:29:49 播放、07:30:27 暂停；播放器约 00:20→00:58。去除动作边缘后，麦克风录音相对起点的 9–28s 单秒电平中位数约 −43.1 dBFS，30–42s 约 −56.3 dBFS，45–55s 暂停后约 −69.7 dBFS。有麦克风能量差异，但不是独立近距麦克风，后段电平明显变弱，且采后观察到 Mac 输出音量从 63 变为 13（原因/变化时点未校准）。不能证明连续 ≥30s 清晰实声；未把环境原声外发。收尾确认音量 63、输入 33、提醒 100、静音 true 恢复原值。
- 常规起播及暂停→恢复/再暂停、最近播放重选分别采 Mac 麦克风；常规代次 1、最近播放代次 2。常规窗播放与暂停的中位电平差不足以确认曲音，重选窗也没近距可辨认声学指纹。播放器时钟与首次时钟不算扬声器证据。现场把手机停在测试曲目暂停。
- 未接实体有线耳机/蓝牙、无现场接挂电话、无 `audio_interruption` 可回传。TV Home/Back/焦点需要点亮电视、实体遥控、另机麦克风；iPad USB、同一原生 Navidrome 跨端、真人 VoiceOver 与已授权播客/有声书仍待合适窗口。本轮不写样本到 NAS。
- 先前旧包 15 分钟定时已独立验证，到点同曲 03:21 暂停并至少 19 秒不推进，无时钟注入。截图另发；定时未有专用回调日志证据，也未证明物理静音。新包不重复该项。
