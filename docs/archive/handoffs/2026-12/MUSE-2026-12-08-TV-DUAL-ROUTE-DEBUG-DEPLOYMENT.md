# Apple TV 双口径路由 Debug 部署

北京时间 2026-12-08 19:13–19:15。基于 HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加完整工作树；tracked diff SHA-256 `449789f178f25afca2d6c5f0a1c99b019c193db7755b03770751a5029031a6b6`，untracked 哈希清单 SHA-256 `dec7dc4527a8a0fd1ccb727f07f57f831906b04c8c38812517e75823ca3c96e3`。与 [音频验收矩阵](../../../testing/AUDIO-ACCEPTANCE-MATRIX.md) 及 [四端前次核对](MUSE-2026-12-08-IPHONE18-SIGNED-UPDATE-AND-DEVICE-VERSION-CHECK.md) 接续，不改产品代码或过往证据。

- Apple TV 4K 三代（AppleTV14,1, `00008110-000235903E99801E`，tvOS 27.2 / 24K122，家庭网络）构建 arm64 Debug，复用当前有效、覆盖设备的描述文件（北京时间 12-14 10:06:33 到期）。构建 19:13:24–19:13:48；检查嵌入库、严格签名验证以及 ZIP 回读哈希均通过。TV Release 的 CloudKit 门槛保持；本包含 `UIBackgroundModes=audio`，不等于背景已实声验证。
- 签名 ZIP `65eac4a9a996e75753876e9b924cfa2453a01680c702727d9a463f6b16735c03`；签名主程序 `6d74cd9975a76280a13a4e04032fc6ee0f5678c4211918d1f39c0200d819e5f4`；签名 Debug dylib `b08da0f378b8df137d763e8ebd4e46816dbabc15ad447aaa1e6fe7fd7ec098b8`。通过归档与包内可执行文件核对、覆装回执与设备安装新路径确认身份，未从真机读回二进制。
- 不卸载，覆盖 `b1ef3039…`，无参数普通启动，真机捕获 3840×2160 启动台，DSM 在线；覆装前、覆装后、普通启动后共 22 键的偏好 plist 整文件字节一致。外接 HDMI 实际亮屏和人工操作遥控未取得证明；设备截图不能证明电视实声、Home/Back 或遥控焦点。
- 不重签或覆装 iOS。iPad A16（`00008120-000865400C920032`、iPadOS 26.6）可通过局域网识别，安装路径仍对应 `b7307389…`；本窗没有 USB 触控连接。iPhone 18 Pro Max（`00008160-001468D401A0000A`，上次 iOS 27.0，`98fd6e99…`）在用户取消 Device Hub 配对后仍不可达；未重新配对、未启动手机屏幕采集，原 DSM 域名和端口未触碰。Navidrome 双向写入/星标、4 首仅 1 有效图逐图负对照均未验，也未修改测试/正式歌单、评分或 NAS。
- 现场还未确认独立近距麦克风、耳机拔插、真实来电、真人 VoiceOver、授权有声样本或实体 Siri Remote；未开始新播放或采音，没有本窗 `playbackGeneration` 取证。电视 Home/Back 各 30 秒、暂停/定时不偷播和舞台/专辑焦点继续待现场。
