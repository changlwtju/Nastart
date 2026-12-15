# iPhone 18 同源对齐与四端版本核对同步（2026-12-08）

依据 [MUSE-2026-12-08-IPHONE18-SIGNED-UPDATE-AND-DEVICE-VERSION-CHECK.md](MUSE-2026-12-08-IPHONE18-SIGNED-UPDATE-AND-DEVICE-VERSION-CHECK.md)，仅同步四端装包状态、解锁的下一步真机验证任务与 Apple TV 版本升级前提；**本轮不修改源码**（保持 iOS 三台已签名设备与当前功能源码完全对齐，避免无谓重签）。

## 1. 四端当前源码对齐现状

- **iPhone 18 Pro Max**（`00008160-001468D401A0000A`，`iOS 27.0 / 24A8428`，USB）：
  - 新描述文件有效至 **2026-12-15 北京时间 18:57:45**（亦覆盖 iPhone 13 与 iPad A16）；于 `18:56–19:00` 保数据覆装同源 Debug `98fd6e99…`（ZIP `ee8f1808…`，自动签包启动报 CoreDevice `10002` / FBS Security 后换入新描述文件并逐框架重签同源 Debug 产物完成）。
  - 第二次新安装路径、无参数启动命令成功且进程存在（未强切前台，不标本轮启动台实屏通过）；`42` 键偏好 plist 整文件三方字节一致，原 DSM 域名与显式端口保持。
- **iPhone 13**（`iOS 16.3.1`）与 **iPad A16**（`iPadOS 26.6`）：
  - 维持 `12:10` 同源 Debug `b7307389…`（ZIP `ecf9d8c5…`，描述文件至 `12-14 10:29:16`），**功能源码与 iPhone 18 本批完全一致**。
- **Apple TV 4K**（`tvOS 27.2`）：
  - 仍为 Debug `b1ef3039…`（描述文件至 `12-14 10:06:33`），**源码早于当前 `TVAudioPlayerView.swift` 与 `AudioSessionObservability.swift` 双口径路由日志改动，非当前 tvOS 功能源码对应包**；TV Release 维持有效 CloudKit 描述文件门槛；CarPlay 仍未启用。

## 2. 下一步可直接推进的工作

1. **已直接解锁（无需重编/重签 iOS）**：
   - **Navidrome 双向写入、实时刷新与测试星标跨端正例**：利用已对齐同源基线的双原生终端 **`iPhone 18`（`98fd6e99…`） ↔ `iPad A16`（`b7307389…`）**，通过 `Muse Nav UAT 1208 0602` 等测试项联测跨端双向写回与星标同步（不动正式歌单与评分），并补 `4 首仅 1 张有效图` 逐图负对照。
   - **iPhone 13 / iPad / iPhone 18 独立近距实声与中断**：独立近距麦克风手机扬声器（起播/重选/定时静音）、非静音 AirPlay `>=30s` 与暂停回切零漏音、拔有线耳机/断蓝牙、真实来电恢复 `audio_interruption`、真人 `VoiceOver` 与（仅限已有授权样本的）播客续播。
2. **Apple TV 4K 先升级同源包再测**：
   - 使用当前工作树重构建/重签 Apple TV Debug 包并保数据覆装，替代滞后的 `b1ef3039…`，再验实体遥控 `Home/Back` `>=30s` 实声与舞台/专辑详情焦点。
3. **代码侧收敛计划（待本轮三端 iOS 对齐窗采集完或发现故障再合并）**：
   - 在下一编码批为 `AudioPlayerView.swift` / `TVAudioPlayerView.swift` 的 `pauseForSleepTimer()` 补齐 `playbackGeneration` 专用定时回调日志（本轮暂不改动 iOS `.swift`，以免打破刚对齐的三机源码一致态）。
