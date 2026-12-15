# 剧集队列、PX-03 与 SMB 第 1 轮设备回执

2026-12-09，北京时间。基于 [开发交接](GEMINI-2026-12-09-TV-VIDEO-QUEUE-PX03-AND-SMB-CONFINEMENT.md) 的当前工作树。仅覆盖安装，不卸载、不清数据、不改 NAS 文件、账号或证书策略；CarPlay 禁用，TV Release CloudKit 门槛未动。

- HEAD：`9f6f095ceeb536ad1a2071d2000c45e148f57093`。跟踪差异 `25e4ce4726c8c2bf2c35a352f4ff67d8549593d1ec963a7f77b8f10cdd4c2e32`、未跟踪清单 `22b400fe4357f1de28cffd327dc60947b5f788d699ebde01ff568f271fb17b61`（SHA-256，签名前与工作树比对）。
- 双端 arm64 Debug 设备构建，TV 07:51:45–07:52:10；iOS 07:52:15–07:53:04。核验签名、ZIP 及写入 ZIP 的主程序；主程序 SHA 来自已核验的签名候选，不是从容器重新提取。

| 设备 | 无参数普通启动 / 描述文件至 | 覆装前后偏好 |
| --- | --- | --- |
| iPhone 13，iOS 16.3.1，USB，00008110-001E543122E0401E | 07:53:31，进程与启动台；12-14 10:29:16 | 整文件不一致，仅诊断日志滚动，其余 44 键一致。 |
| iPad A16，iPadOS 26.6，USB，00008120-000865400C920032 | 07:54:49，进程与设备截图；12-14 10:29:16 | 覆装后与启动后均整文件字节一致，35 键。 |
| Apple TV 4K 3 代，tvOS 27.2，LAN，00008110-000235903E99801E | 首次 125 s CoreDevice 超时但容器路径改变；同包重试明确返回 success，URL 与复查匹配，07:55:22 普通启动并取设备截图；12-14 10:06:33 | 最终与首次覆装前整文件字节一致，22 键。 |
| iPhone 18 Pro Max，iOS 27.0，00008160-001468D401A0000A | 开发配对保留、本窗不可达，用户选择稍后更新。无新装或启动；旧包 9b37c013… 为上次回执。新候选已核签，至 12-15 18:57:45。 | 不读取、不修改、不采屏。 |

## 实际 App 路径

- iPhone 13：`/private/var/containers/Bundle/Application/65AC7C1B-C3CE-4D0D-90E4-42189AC9DDC2/Nastart.app`。
- iPad：`file:///private/var/containers/Bundle/Application/AA578D71-F27B-4B3E-987D-BEA953537ED9/Nastart.app/`。
- Apple TV：`file:///private/var/containers/Bundle/Application/AF45F922-5E44-4BB1-9221-086B30F60C4B/NastartTV.app/`。

## 签名 SHA-256

**iPhone 13 / iPad**（本机候选 `/tmp/nastart-video-px03.znqywL/ios/signed`）

- c1f5ea654d1025135e9ce4526fee697773ee4c1874add7a135da2e6f24666def  Nastart-signed.zip
- a1a43a65bcecc1d41536a0cda78ef01c8b8a213921607551f6a25c002002cd02  Nastart.app/Nastart

**Apple TV**（本机候选 `/tmp/nastart-video-px03.znqywL/tv/signed`）

- 3667940f6a630b27010fd3d173275936cab17a2219feeed818f48d248783e130  NastartTV-signed.zip
- 7078b07ef615efc5046a04788ac795e91bc8624590a2de0990d9e4d6c6d1a383  NastartTV.app/NastartTV
- 0280763fd3b9eaae8816916d18e5a8678126d2cb30e56b61161f281b07a50cbe  NastartTV.app/NastartTV.debug.dylib

**iPhone 18（仅待装候选）**（本机候选 `/tmp/nastart-video-px03.znqywL/18-candidate/ios/signed`）

- 66f7299bf485e30b5acf338e775a1e18664be5368d3c1ac64de2e1304f489705  Nastart-signed.zip
- 2f893998e39f32ab0def04f392fe6bf44477d915485668c2b8a64ae5e9f41c46  Nastart.app/Nastart

## 现场与回归

- SMB：用临时 Python 环境在本机 loopback 跑现有 6 项 SMB 服务集成回归和 1 项路径策略单测，7/7 通过。3,000,000 字节全读、中间范围、尾字节均按内容比对；不是实机 SMB symlink/junction 或生产 NAS 的大文件实证。
- Apple TV：设备截图可见启动台，外接 TVOut 亮屏仍未确认。尚未用实体遥控完成四来源剧集队列、三秒规则、片尾停播或 HDMI 画面与声音。
- 音频：独立近距实声、Navidrome 双向写入及测试星标、四首一图的逐图负对照仍未验。

### PX-03 iPhone 13（阻塞于受控窗口进入影片）

- 普通启动可通过 Jellyfin 媒体资源库搜索到《冰与火之歌S01》，并进入 S1E1《凛冬将至》详情。07:56–07:59 两次仅在 App 进程启用限速诊断（2.4 Mbps，媒体开始后 10 秒触发、持续 45 秒）。两次未能在限速启动后进入影片；第二次终帧搜索框仍是占位文案，未提交有效关键词，不据此判定服务端搜索失败。
- 第二窗 07:58:00.746 记录 Jellyfin 库端点核验通过（`stage=probeFinished reason=verifiedSameServerLAN`）；同窗另见 `stage=dsmClient` 的证书不匹配记录，未放宽信任。没有本轮视频播放代次、降档、恢复吞吐或升档事件，轨道保持、固定档位与防回荡均未验。
- 限速进程已结束，恢复无参数普通启动，USB WDA 采集及本机转发已停止；无自有媒体播放。下次优先用手动选片或已验证的入口进入同一集，先确保实际出现 HLS 降档，才开始计算恢复后的健康窗和驻留时间。
