# Nastart 第 3C 批 iPhone 18 与 Apple TV 真机覆装

2026-12-07 19:15–19:21（UTC+8），基于 [3C TLS 与锁屏回执](MUSE-2026-12-07-BATCH-03C-TLS-CORRELATION-DEVICE-RECEIPT.md)。main `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加当前完整工作树，tracked diff 校验 `599a5a48cb0da40d7795ffcc11f25e5cc730d03d6716ce4c9b9da8232898a2ac`，未跟踪校验清单 `1e6317b7a6caf671e88f75bd2e261c365403384a8b2df81c29079d2485262e25`。均为 arm64 Debug，未改源码、不重跑既有 iPhone 13 或 iPad 通过项。
 
- iPhone 18 Pro Max (iPhone19,7)，iOS 27.0/24A8428，UDID `00008160-001468D401A0000A`；初查 4016，USB 后恢复。19:17:38 保数据覆盖完成、安装路径更新、无参数启动。39 个偏好键及字节覆装前后、首次正常启动后一致；收尾仅诊断与两个 StoreKit 自动检查时间变化。保存 DSM 固定域名和显式端口原样，现场 DSM 会话、Audio Station 授权验证和媒体流为同一现场脱敏 origin；流探针匹配保存主机和端口，`routePrivate=no`。
- iPhone 18 签名 ZIP `4ae6b68e14ac61f46106372b638a5202abfbea46d7ddf322b921b45bafe63f92`；签名主程序 `332d61d85d42a84038891687d8efcf23b17774dfa454f6b4090bb5f33710c220`（安装包内核对，不主张独立从设备读回哈希）。原 profile 覆盖设备，到北京时间 12 月 8 日 10:12:36。
- 《夜曲》原设置直通 FLAC 44.1 kHz 双声道。定位从 00:05 到 00:35，播放推进 00:36。探针 `961A3F81` 同 ID 有 `probe_tls_decision=notObserved / noChallengeFromURLSession` 及 HTTP 206、`tlsCallback=notObserved`；未触发公网更替或失信证书分支。主播放器、迷你条及 SpringBoard 下拉系统媒体卡均有封面；实际锁定后自动唤醒返回 HTTP 500，已解锁，点亮锁屏未验。19:20:21.825 用 MacBook 内建麦克风录 9 秒，触控暂停/恢复返回为录制启动后约 3.279/6.744 秒，未得到可确认的手机扬声器声学对照，未分享环境录音。19:20:32 停播，最终无参数启动。
- 用户追加 Apple TV 保数据覆装，核 Apple TV 4K 三代/AppleTV14,1，tvOS 27.2/24K122，UDID `00008110-000235903E99801E`。19:18:31 保数据覆装完成、路径更新，普通启动且目标进程仍运行；20 个偏好键及字节全同。签名 ZIP `2b24b580de2983e1f6b83d857bd650b2019b85214d12d304e5a7fbae57069f84`，主程序 `0c2d7fdda06b0ae62cea7775a684dff3cbd43357ddeec1f0487ac247b7fa4eb4`，Debug dylib `a94849cf15bef948f36f1da7f188f2dda5d70aff9696cd8f94e778bba75719f8`。本次 TV 只更新及启动核对，未做遥控音频回归。
- 原生 Navidrome、自然私网至 4G、真实冷门及长无损未测；没有更改保存端点、信任策略或 NAS 文件/歌单。
