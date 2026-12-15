# 音频 AirPlay 杂音：原故障机和近距录音预检

2026-12-15 15:18（北京时间）。当前 Nastart HEAD `9f6f095c` 加完整工作树，源码未改。承接[三轮实声方案](GEMINI-2026-12-14-AIRPLAY-AUDIO-STATIC-DIAGNOSTICS-AND-AB.md)与[采样修复签名回执](MUSE-2026-12-14-AIRPLAY-AUDIO-CHECKPOINTS-SIGNING.md)。

| 项目 | 本次直接观察 |
| --- | --- |
| iPhone 18 Pro Max（原故障机） | 既有设备登记仍在，系统 iOS 27.0 (24A8428)。CoreDevice 列表不可用，读取 Nastart 安装身份返回 `4016 (0xFB0)`，缺受信调试连接；旧登记不能证明可安装。未改配对。 |
| iPhone 13（仅基线） | USB 已可读取，iOS 16.3.1。Nastart 现装路径 UUID 以 `A3E149DA` 开头，与[此前保数据装机回执](MUSE-2026-12-15-UI-CONSISTENCY-P2-FINAL-CONTRAST-DEVICE.md)一致；该回执主程序为 `09edf29456fb48a70351e5022cdb45e790d0c63655c07140c82dde7034377194`，本轮未重新读出设备二进制或认定其对应最新源码。 |
| MacBook Air | 当前输出为内建扬声器，系统 mute 标志未开启，但输出音量为 **0**。可见输入为内建麦克风和连续互通 iPhone 麦克风项；没有确认独立近距录音设备或已有外部录音。接收服务监听不代表产生声音。 |

按用户顺序，两项前提未齐，本轮**未重建、未签装、未起播、未切路由、未录音**。无本轮新包 SHA-256、AAC 样本哈希、播放代次、切换编号、网络流规格或 WAV 索引；不能判复现、未复现或已修复。未改音量、采样率、缓冲、播放器、NAS、账号、端点、证书或原 DSM 域名与显式端口；未触及 PX-17。

恢复原配对链路并确认 MacBook 外放非零、独立近距录音可用后，核当前源码及两台设备各自有效签名，保数据更新。按同机、同音量、1× 依次录本地同 SHA-256 的 AAC（VLC／系统 AVPlayer），再录授权网络原始流。每轮保存切换后 0–2 秒与稳定 30 秒的 WAV 窗及声学起点，按 `playbackGeneration`、`transition`、`startAfter1s`、`startAfter30s` 对齐，附会话、输出和流解码脱敏诊断。iPhone 13 与原故障机独立记结果，结束停播并恢复原路由。
