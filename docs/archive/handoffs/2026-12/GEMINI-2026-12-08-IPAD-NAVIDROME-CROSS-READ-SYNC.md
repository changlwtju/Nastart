# iPad A16 USB 与 Navidrome 测试歌单跨端读取登记（2026-12-08）

依据 [MUSE-2026-12-08-IPAD-USB-NAVIDROME-CROSS-DEVICE-RECEIPT.md](MUSE-2026-12-08-IPAD-USB-NAVIDROME-CROSS-DEVICE-RECEIPT.md)，仅同步文档与验收状态，不改源码、不重跑已过项、不改正式歌单/评分/端点/证书策略或播停策略。

## 1. 本次真机验证结果与严格边界

- **设备与包身份**：`iPad A16`（`iPad15,7`，`iPadOS 26.6 / 23G71`，`00008120-000865400C920032`）已恢复 USB/wired 触控（复用现装触控 Runner），于北京时间 `08:03:55` 保数据覆装同源 Debug 候选（ZIP `f3c9760d82d782f5a2f9b819b26d5d263f35821cab6edd441b166c9d3de60d1d`、签名主程序 `ecd835836d72c6f0115b45a4fe37dc5a906da1ece91382152d1ddeb920d8b516`），`08:03:56` 无参数启动；覆装后与首次启动后各 `35` 个偏好键 plist 整文件字节一致。
- **已关闭项（仅歌单跨端读取）**：在原生 Navidrome 歌单列表读到 iPhone 18 建立的测试歌单 `Muse Nav UAT 1208 0602`：列表显示 `4 首`、`10:39` 与 `2×2` 封面，打开详情见「曲目（4）」。
- **明确不关闭项**：
  1. **双向写入与实时刷新**（本轮未在 iPad 新增账号或写入/修改歌单，不外推双向写入）。
  2. **服务端星标跨端同步**（iPad「我喜欢」显示 `0 首 · 服务端` 且可打开，仅为空态读取，不算星标跨端正例）。
  3. **全部现场音频项**（独立近距手机扬声器与 AirPlay ≥30s 实声、耳机/蓝牙断连、真实来电恢复 `audio_interruption`、Apple TV 实体遥控及 Home/Back 实声、真人 VoiceOver、合法已有播客/有声书续播）。

## 2. 验收表与文档同步

已同步更新 [AUDIO-ACCEPTANCE-MATRIX.md](../../../testing/AUDIO-ACCEPTANCE-MATRIX.md)（Section 一新增「Navidrome 测试歌单跨端读取（仅单向跨端读取）」并相应调整 Section 二）、[PROGRESS.md](../../../../PROGRESS.md)、[CURRENT-PLAYBACK-HANDOFF.md](../../../handoffs/CURRENT-PLAYBACK-HANDOFF.md)、[DEVELOPMENT_STATUS.md](../../../project/DEVELOPMENT_STATUS.md)、[PLAYBACK_EXPERIENCE_PRIORITIES.md](../../../project/PLAYBACK_EXPERIENCE_PRIORITIES.md) 与 [PLAYBACK-FUNCTION-MATRIX.md](../../../testing/PLAYBACK-FUNCTION-MATRIX.md)。
