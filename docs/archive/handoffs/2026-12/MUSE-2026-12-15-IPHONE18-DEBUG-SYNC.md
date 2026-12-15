# iPhone 18 Pro Max 最新 Debug 保数据更新

2026-12-15 19:20:45（北京时间）。仅更新 iPhone 18 Pro Max（iPhone19,7，iOS 27.0／24A8428，UDID 尾号 A0000A）。既有 USB 调试连接可用，无重新配对或屏幕／相机采样。

- 构建：HEAD `9f6f095c` 加完整未提交工作树，`Nastart.xcworkspace`／`Nastart`、arm64 iOS Debug。tracked 差异 SHA-256 `dafbe91efec54dbc559d2b3b35c6853d09aca05903877d07a6ff3bb455ed861c`，未跟踪输入清单 SHA-256 `022baf21b74f459a7c093fc0668450c362ffee64dc1487c5e07a2721d854a4a5`。安装前复核源码快照一致。
- ZIP SHA-256 `94d6b95763c055a97ca05f608d6471a057893a4d2d3cd66308ad47bac7d267f1`；签名主程序 SHA-256 `0b47563217c2c3dc965025d4016f4556e2cbd6c88f7537bee10e3b69c50c17c9`。开发描述文件覆盖目标机，有效至北京时间 12 月 20 日 10:03:29；严格验签及 ZIP 内主程序核验通过。
- CoreDevice 保数据覆盖成功，安装路径标识 `35446616` → `EC4E2EE0`，无测试参数启动成功。安装前、安装后、普通启动后的 42 键偏好 plist 字节完全一致；保存的 DSM 域名和显式端口未变。未复验活跃 DSM 会话、播放或 AirPlay 实声，其他设备未更新。
