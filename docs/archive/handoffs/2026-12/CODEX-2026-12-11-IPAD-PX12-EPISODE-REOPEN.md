# iPad PX-12 选集在换集准备期间保持可用（2026-12-11）

## 真机现场

iPad A16（iPadOS 26.6 / 23G71）Debug `18521273…`。固定 12 Mbps 出画，以及 S02E01 跨季后的 1.250 倍率和「锁定横屏」AX 选中值已验。历史 `153E8DA4` 的独立同段保留。 [Muse 回执与安装身份](./MUSE-2026-12-11-IPAD-PX12-DEVICE-OVERLAP.md)

旧包在 S02E01 出画后点 S02E02，07:27:35.676 尝试 3 开始。约 0.418 秒后向既有选集位置 (212,721) 发坐标触控。1180×820 pt 视口后续快照未暴露面板或 S02E03。尝试 3 于 07:27:39.042 结束，`DD7439DC → 955C0AAF` 是这窗唯一提交，实屏与 S02E02 在播标记一致。旧包没有按钮回调日志，精确落点和未唤起原因待真机补证。

## 复现与实现

- 空白 iPad 模拟器用真实播放器和本机回环 HLS 三集。在首候选受控准备期间，旧实现点选后立即从 AX 和可点击界面移除了第二目标。等一次较慢的目标查询后，在模拟器点原入口能够重新打开，因此旧真机坐标未命中的具体机制仍未证实。
- 移动端选集提交后保持面板、当前季和滚动位置。准备期间再次点选集入口保持打开，用户仍可用关闭键或面板外单击退出并再打开。选集面板进出用原地淡变，显式关闭时减少覆盖播放按钮的移动区域。换集采用新播放计划后，现有视图生命周期关闭面板。自动隐藏在选集准备完成后回到既有计时。 [播放控件](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) · [协调器接线](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)
- Debug 用 `episode_menu_activated` 记录按钮动作（`open`／`keepOpen`／`close`），`episode_panel_presented` 记录面板子树挂载及是否有选集回调，`episode_row_activated` 记录目标行实际触发。再按既有 `episode_selection_submitted`／`episode_attempt_finished` 关联两次请求。面板挂载用实屏和 AX 视口复核，行回调用协调器处置复核。维持原切换预算、缓冲门槛和候选提交规则。

## 已完成的模拟器复验

- 空白 iPad A16 模拟器（iOS 26.5 / 23F77），选择合成 S02E02 后 0.429 秒在原选集按钮位置点按，记录 `keepOpen`，S02E03 仍可点。随后显式关闭、重开，记录 `open` 和新的 `episode_panel_presented`。模拟器入口与真机分别从各自视口定位。
- 在首尝试 1 开始后 2.579 秒，S02E03 的行激活进入协调器，`replaces` 指向仍在途的尝试 1。之后尝试 1 `abandoned`，尝试 2 唯一提交 `VERIFIEDEP3`。UI 测试等新计划关闭旧面板后核对舞台标题，再重开验证仅 S02E03 标为 `Playing`。首候选受控延后只用于模拟器复现。复验的临时入口和 UI 测试已从产品工作树移除，原文件 SHA-256 一致。
- 产品源码的选集协调和 AVPlayer 中央输入定向测试 2 项通过。Xcode 27.2 的 iOS 通用 Release 构建通过（关闭签名），主程序时间 07:40:22，SHA-256 `1e805e5a739328e34483683aa70ac42c515d66b6af8d649d3ee41965b8124c7a`。
- 原始日志留本机私有目录 `~/Library/Logs/nastart-px12-reopen.ULHyUu`。

## 12-11 真机续验

`b7fab678…` 已通过真实 Jellyfin 双请求重叠。按钮在首请求后 0.821 秒保持面板，尝试 3 被取代，仅尝试 4 提交 S02E03 `B10EB681`。批量输入窗未形成首请求。约 0.42 秒真机仍未验，0.429 秒保留为模拟器结果。下次在已安装包上独立采真人中央单击与 VoiceOver 的 `controls_toggle` 和实屏，双请求沿用本次结果，历史 `153E8DA4` 保留。 [Muse 真机回执](./MUSE-2026-12-11-IPAD-PX12-REOPEN-DEVICE-RETEST.md)

## 首次交给 Muse 的验证步骤

1. 在 `/Users/lagransun/workspace/Nastart` 从完整工作树构建并签名 iPad Debug。现场核设备、安装身份及构建输入和二进制 SHA-256，保数据覆装后无参数启动。固定 12 Mbps、1.25×、锁横屏和跨季保持已有结果，本轮以该环境进入 S02E01 快连点窗口。
2. 确认 S02E01 在播，S02E02 和 S02E03 均位于当前选集可点区域。选 S02E02，约 0.42 秒后按当前视口核过的同一选集入口，再选 S02E03。分别记录菜单动作、面板暴露与行事件，按当时的 AX 和实屏核坐标与可点性。若已打开应看到 `keepOpen`，显式关后重开应看到 `open` 与 `episode_panel_presented`。回传新包窗口证据和脱敏日志，用旧回执作对照。
3. 两条 `episode_selection_submitted` 必须都存在，第二条 `replaces` 的 `inFlightAttemptID` 指向第一条尝试，且单调时钟早于首尝试结束。其后首尝试 `abandoned`，只允许最终目标 S02E03 的新 trace `committed`，用实屏、标题与「在播」标记作同窗核对。缺第二输入时保留三层事件和视口，不进协调器结果判定。
4. 分开从控制栏自动隐藏状态取真人中央单击与原生 VoiceOver 聚焦／双击，配对手持或旁白动作、`controls_toggle` 的输入来源与实屏。WDA 坐标触控作为独立资料。
5. TV 最新实查 `7af960a2…`，等外接屏亮后另取 F/R/D、分段耗时和实体遥控／HDMI。iPhone 13 双脉冲及 AX 长窗已验，保留同 cue PGS Off／恢复、真实 SRT、PX-15 四个真实来源及配对首帧。保留既有签名、证书、CarPlay 禁用、TV Release CloudKit 门槛及 iPhone 18 的原端点、配对和设备数据。
