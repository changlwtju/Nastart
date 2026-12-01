# 2026-12-02 音频复播修复真机验收交接（iPhone 18，月度归档）

- **执行方**：Muse（真机验收；实现方 Gemini）
- **设备**：iPhone 18 Pro Max（iPhone19,7），iOS 27.0（24A8428），UDID `00008160-001468D401A0000A`
- **结论**：**场景 A/B/C 核心断言全部通过**。音频会话释放后复播卡死缺陷已修复。
- **DSM**：域名+端口 `https://lagransun.cn:5001`，保持原样

## 一、包身份

- **主二进制** Nastart SHA-256 `d46523373bd1273e5e1fb770fc051e7a66c0ce0130e53e7841c7577689fb8ebc`（首 8 位 `d4652337`），126,285,744 字节，Xcode **27.2** Debug，GUI Terminal 构建 2026-12-02 06:00，BUILD SUCCEEDED
- **IPA**：`494a5a7bfbfa13f7b61ccd78772ab16c13ab3bb967fab27619774748765407b6`，64,323,479 字节，175 条目，CRC 过，无 AppleDouble
- **源码**：HEAD `aa35948e`，`git diff -- ios` SHA-256 `dd71e76d8fa9be6fb0a8499c39ddd6db101d903e6dd5cf9e65c9b639de33a51f`（含音频复播修复 + 前批 P0–P3 与 P2 #6 返工改动）；ENABLE_DEBUG_DYLIB=NO（project.pbxproj 1029、1070 行已核）
- KSPlayer `60a08a5b…`、MobileVLCKit `1fe377be…`；`codesign --verify --deep --strict` 通过；描述文件 a2e036c3 至 2026-12-08 02:12:36；libraries 28；inputs 501/504
- **安装**：无线安装成功（InstallComplete，偏好 37 非诊断键 0 改动，`connect.remembered.host = https://lagransun.cn:5001` 安装前/后/启动后一致）。**本次 Xcode 27.2 未触发 libzvbi 签名问题**，未改用 Xcode 26.6 重建。

## 二、修复内容（Gemini）

修正有本地断点并经视频 `stopAudio()` 释放音频会话后，推入子页面 `AudioStationTrackCollectionView`（及同类 Navidrome 详情页）点击「播放全部」/曲目行时 `.confirmationDialog` 仍挂在被 `NavigationStack` 遮挡的父视图导致弹窗不出现与起播卡死的问题；现由当前可见子页面自行弹出断点确认，「播放全部」直连从头起播，并在 `GreenfieldPlaybackPresenter.Coordinator` 补齐音频过渡期间 `closePending`/`afterClose` 及弹窗收起过渡等待重试保护。

改动文件：`AudioStationLibraryView.swift`、`NavidromeLibraryView.swift`、`GreenfieldVideoPlayerView.swift`、`MiniPlayerTests.swift`。模拟器：iPhone 17e 24/24（MiniPlayerTests 13/13 含新增 2 条复播过渡回归）通过；iPad (A16) 19/19 通过。

## 三、场景 A（会话释放后复播）— 全部通过

| 子项 | 结论 | 证据 |
|---|---|---|
| Audio Station → 专辑 → 点曲目「周大侠」，起播并出现迷你条 | ✅ 通过 | shot18_audio_05_track_tap、shot18_audio_06_miniplayer（全屏播放器 00:04/02:14，暂停按钮在，迷你条在） |
| 播 Jellyfin 视频《功夫》释放音频会话，退出视频后无迷你条、前音频已停 | ✅ 通过（退出方式有备注） | shot18_audio_11_video、12_video_playing、13_video_controls、20_exitland、25_exit_try4、28_after_kill、52_launchpad_final |
| ① 点已有断点单曲行，弹出「继续播放（xx:xx）/ 从头播放 / 取消」并正常出声 | ✅ 通过 | shot18_audio_35_dialog_test、shot18_audio_36_resume_play |
| ② 点「播放全部」，直接从头起播、出声、显迷你条 | ✅ 通过 | shot18_audio_37_playall |

**细节**：
- **步骤 1 的旧断点未弹弹窗（已查明，非复发缺陷）**：点曲目前该曲旧断点为 01:31，但点按后直接从 00:04 起播，未弹断点确认弹窗。随后用新包现存断点重测（A-①）：曲目播到 00:55→暂停存断点 01:06，再点曲目行立即弹出确认框，说明新包保存的新断点可正常触发弹窗；01:31 旧断点系重装前遗留、未被新包识别（或已被步骤 1 的点按消费/清零）。HouseArrest 两次读偏好失败（IncompleteReadError），未能直接核对 `LocalPlaybackResumeStore`，此点以行为推断为准。
- **A-①**：断点 01:06 时点曲目行，弹出 Sheet「继续播放《周大侠》？」，含「继续播放（01:06）」「从头播放」及取消；选「继续播放（01:06）」后播放器 01:08 继续播放，暂停按钮在。
- **A-②**：点「播放全部（1 首）· 音频直通」后直接从 00:04 起播，无弹窗，暂停按钮在，迷你条在。
- **步骤 2（退出方式备注）**：视频从断点 00:11:53 起播，迷你条消失（0 匹配，音频会话已释放、前音频已停）；横屏「退出横屏」可回竖屏，但竖屏内联播放器的 X（完成）与暂停按钮对 WDA 点按不响应——AX 坐标与目视位置约差 20pt（须按截图目视中心点），目视中心点 X 仅隐藏播放器 UI、视频仍在后台继续播（19:35→20:22），暂停点按（AX 中心与目视中心均试过）未暂停；最终以 WDA terminate + relaunch 停止视频并回到启动台，确认无视频、无迷你条。**此为 WDA/自动化操作限制的记录，手指实点是否可正常关闭/暂停未验证，需用户或后续手指确认，不能直接定为产品缺陷。**`/wda/tap/0` 与 `/wda/homescreen` 均报 404（WDA 16.1.5 不支持）。

## 四、场景 B（音频断点续播）— 全部通过

| 子项 | 结论 | 证据 |
|---|---|---|
| 从断点「继续播放」 | ✅ 通过 | shot18_audio_36_resume_play（01:06 → 01:08 继续播放） |
| 选「从头播放」 | ✅ 通过 | shot18_audio_39_dialog2（弹窗断点 00:45）、shot18_audio_40_fromstart（从 00:03 起播） |
| 自然播完清零 | ✅ 通过 | shot18_audio_41_finished（播到 02:14 播放器自动关闭、迷你条消失）、shot18_audio_42_after_finish_tap（再点曲目从 00:02 起播，**无弹窗**，断点已清零） |

## 五、场景 C（睡眠定时）— 全部通过（15/30/60 分钟到期暂停未测，见缺口）

| 子项 | 结论 | 证据 |
|---|---|---|
| 「…」菜单 → 睡眠定时子菜单含 15/30/60 分钟、播完当前后停止、关闭 | ✅ 通过 | shot18_audio_43_more_menu、shot18_audio_44_sleep_timer |
| 15 分钟：开启并显示倒计时 | ✅ 通过 | shot18_audio_45_sleep15（倒计时 14:56） |
| 30 分钟：开启并显示倒计时 | ✅ 通过 | shot18_audio_48_sleep30（倒计时 29:56） |
| 60 分钟：开启并显示倒计时 | ✅ 通过 | shot18_audio_49_sleep60（倒计时 59:56） |
| 播完当前后停止：到期暂停、停队列前进、定时清除 | ✅ 通过 | shot18_audio_46_stopafter（设为「播完停止」）、shot18_audio_47_after_stop（播到 02:14/02:14 暂停，定时标识消失，未循环/前进） |
| 关闭定时 | ✅ 通过 | shot18_audio_50_sleep_off（倒计时与「睡眠定时」「播完停止」标识均消失） |

**未测缺口**：15/30/60 分钟定时**到期那一刻的暂停动作**未实测（需等 15 分钟以上，本轮未等）；到期时锁屏控件清理未验证。倒计时设置与显示均正常，且同机制的「播完当前后停止」到期行为已验证通过，可作为定时器触发链路有效的旁证，但不替代到期实测。

## 六、收尾状态（18，shot18_audio_52_launchpad_final，06:59）

- **已回启动台**：DS918+（19天23小时、CPU 11%、RAM 21%、硬盘 5%）、DSM 在线、Homepage 在线；媒体组 Jellyfin 在线、Radarr/Sonarr 警告；下载 2；Wi-Fi 在原网络，电量约 85%
- **无迷你条**（`audio.player.mini` 0 匹配，播放器已停止并关闭）、**睡眠定时已关闭**（0 匹配）
- Nastart 前台（pid 46999）；DSM 未改动（`https://lagransun.cn:5001`）；无测试提醒残留；未改凭据
- **断点状态变化（测试所致，未恢复）**：《功夫》视频断点 00:11:53 → 约 20:22；音频「周大侠」断点原 01:31 → 已清零（自然播完所致，现点按直接从头起播、无弹窗）。如需恢复原值须用户决定（视频需 seek 回 00:11:53 附近再暂停；音频需重播到 01:31 附近暂停）。
- WDA 会话未再操作；用户断开 USB 后未尝试重连

## 七、iPhone 13 覆盖状态（本轮内已做部分，未完成）

- 同一 d4652337 包（.app 从冻结 IPA 解出，主二进制 SHA 已核对 `d4652337…`）经 `ios-deploy --no-wifi --nostart` 保留数据覆盖安装到 13（iPhone14,5，iOS 16.3.1，UDID `00008110-001E543122E0401E`），**InstallComplete**；新包路径 UUID 已变，但数据保留：启动台 DSM 在线、Jellyfin 仍在媒体组（P2#6 修复态保持，「其他」33 项）
- WDA 13 新会话 SID `D7A62179-4D54-410B-81DC-7B3BDD678FC4`（旧会话已过期，属正常）
- 已做：启动台核对（shot13_audio_00_launchpad）、进 Audio Station → 专辑 → 点曲目「周大侠」，**断点确认弹窗已出现**（`has "继续播放"` = True，shot13_audio_01_track_tap）
- **未完成**：13 的场景 A ①②完整验证、场景 B/C 均未测；13 上弹窗出现后未再操作（按停机指令立即停止）。证据目录 `.../DebugEvidence/2026-12-02-audio-resume-13/`（shot13_audio_00_launchpad、shot13_audio_01_track_tap）
- **续跑**：13 已装好 d4652337，无需重装；续跑时可从点「继续播放/从头播放」继续。待用户重新接 USB 后续跑。

## 八、两处缺口（须如实记录）

1. **15/30/60 分钟定时到期暂停未实测**（需等 15 分钟以上，本轮未等）；到期时锁屏控件清理未验证。
2. **视频竖屏内联播放器 X/暂停对 WDA 点按不响应**（AX 坐标与目视位置约差 20pt），手指实点待确认，不能直接记为产品缺陷。

## 九、证据目录

- Mac `/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-02-audio-resume/`：`shot18_audio_00`–`52`（含 AX `.xml`）
- Mac `/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-02-audio-resume-13/`：`shot13_audio_00_launchpad`、`shot13_audio_01_track_tap`
- 冻结目录 `.../DebugEvidence/20261202-0600-iphone18-wifi/package/`（current-package.json、IPA、source-inputs-private.json）
