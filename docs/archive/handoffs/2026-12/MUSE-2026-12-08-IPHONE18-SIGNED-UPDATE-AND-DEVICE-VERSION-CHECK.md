# iPhone 18 保数据覆装与四端版本核对

2026-12-08 北京时间 18:56–19:00。依据 [音频验收矩阵](../../../testing/AUDIO-ACCEPTANCE-MATRIX.md)、[iOS 重签回执](MUSE-2026-12-08-IOS-PROFILE-RENEWAL-AND-AUDIO-PREFLIGHT.md) 与 [双口径路由回执](MUSE-2026-12-08-DUAL-AUDIO-ROUTE-DEVICE-RECEIPT.md)。仅更新 iPhone 18、查询其余三台；用户跳过录音。HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加完整工作树，和 12:10 现装 iOS 功能源码基线无差异；不改源码、NAS、配对或证书策略。

- **iPhone 18 Pro Max** (`00008160-001468D401A0000A`, iOS 27.0 / 24A8428, USB)：按实际目标构建，Xcode 通过现有开发账号取得覆盖该机的描述文件，北京时间 **2026-12-15 18:57:45** 到期，也覆盖 iPhone 13 与 iPad A16，未重配。自动签名包覆装成功、但系统启动返回 CoreDevice 10002 / FBS Security（具体原因未确认）。使用同源、已正常启动过的 Debug 产物，换入新描述文件并逐个重签嵌入框架后保数据覆装；严格验签，复核 ZIP 与从 ZIP 解出的主程序哈希。实际安装为第二次新路径，无参数启动命令成功且正常进程存在。未打断用户操作强切前台，不作为本轮启动台实屏通过。
- 最终签名 ZIP `ee8f18087858f8397b9efc915dc02cad829716935c8313c990a19c0b5112b379`；主程序 `98fd6e99d9066d69dfbdea9c91817ee4b65519080d4110c17d4431d29a52e842`。主程序为签名归档的可执行文件，未从设备直接读回。最初安装前、首次覆装后和最终普通启动后，42 键 plist 整文件字节一致；原 DSM 域名和显式端口保持。不以保存地址等同于网络路由实测。
- **iPhone 13** iOS 16.3.1 与 **iPad A16** iPadOS 26.6：安装路径分别与 12:10 的上轮已验证路径一致，`b7307389…` / `ecf9d8c5…`。功能源码与此批 iPhone 18 一致；签名包不同，原描述文件至 12 月 14 日 10:29:16。未重复覆装。
- **Apple TV 4K** tvOS 27.2：App 路径与此前签装一致，Debug `b1ef3039…` 有效至北京时间 12 月 14 日 10:06:33，但其源码早于当前 tvOS 双口径路由日志改动（`TVAudioPlayerView.swift` 和共享 `AudioSessionObservability.swift`）。不是当前 tvOS 功能源码对应包；本次只检查，未更新。TV Release 仍要求含 CloudKit 的合法签名；CarPlay 仍未启用。
