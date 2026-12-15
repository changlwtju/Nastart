# iPhone 18 Pro Max 同步第 3 批收口 Debug

2026-12-08 北京时间。用户明确允许 iPhone 18 配对和更新；USB 配对已识别，用户在安装前手动确认系统相机正常。没有开启屏幕镜像、采屏、远控或相机采集；安装后相机未独立实测。

- iPhone 18 Pro Max / iPhone19,7 / iOS 27.0 (24A8428) / USB / UDID 00008160-001468D401A0000A。
- 复用 [第 3 批收口 iOS 构建](MUSE-2026-12-08-TV-ALBUM-AND-SLEEP-TIMER-DEPLOYMENT.md) 的 arm64 Debug 产物，签名覆盖本机且有效至 2026-12-15 18:57:45 北京时间。HEAD 与 tracked diff 不变，未跟踪清单仅新增前次部署回执。严格验签及 ZIP 内主程序字节哈希验证通过。
- 签名候选：`/tmp/nastart-sleep-album18.Xqq6pa/ios/signed/Nastart-signed.zip`。ZIP SHA-256 `fb2393f216e503f03de9b21c202ce575e6e506f2eea5b7b60f2a6d6439ca6f1b`，主程序 SHA-256 `9b37c01323010d1caacca7fe24f95656feb4bceaead83f7639ccff3b295a8779`。
- 22:27:09 保数据覆盖安装完成，22:27:10 无参数启动；新安装路径及 Nastart 进程已确认。安装前、安装后、启动后偏好 plist 整文件字节一致（42 键）；原保存 DSM 域名和显式端口保持，未实测媒体请求实际会话路线。
- iPad、iPhone 13、Apple TV 未动。本轮只验签装与普通启动，不外推定时日志、物理静音、相机安装后预览或 Navidrome 跨端结果。
