# Nastart 第 3 批收口：TV 双栏与双端休眠日志部署回执

**2026-12-08，北京时间。** 本轮仅在 Apple TV 4K、iPhone 13 安装新 Debug 以备补丁专项验收。产品源码及其他工作树改动保留，不修改 NAS、正式歌单、评分、账号、端点、证书或播停策略。iPad 保留 Navidrome 联测基线，iPhone 18 不重配、不采屏、不操作。CarPlay 与 TV Release 的 CloudKit 门槛均保持。

- 源码：`9f6f095ceeb536ad1a2071d2000c45e148f57093` + 完整未提交工作树。构建前后核对 tracked diff 与 untracked 清单；tracked diff SHA-256 `100f5a3a3b9533d2c56731df33e90aa1e831dc043155adadb62a5ad1745387ab`，untracked 文件校验清单 SHA-256 `cd585e05fe2059457430d6e9185a0092e0298015cdde0d628e4512fd5be4a279`。
- 配置：双端 arm64 Debug 设备构建，沿用有效描述文件手动签名，严格验签及 ZIP 条目交叉核验。TV 保留 `UIBackgroundModes=audio`。构建分别为 TV 22:02:45–22:03:09、iOS 22:03:13–22:03:31。SHA-256 对应签名候选及其覆盖安装回执，不宣称从设备重新提取二进制。
- 补丁依据：[代码与离线回归交接](GEMINI-2026-12-08-TV-ALBUM-DETAIL-AND-SLEEP-TIMER-LOGS.md)。签名二进制内容静态见 iOS `diagnostics.media.audio_sleep_timer_pause`、TV `sleepTimerPause` 和 `TVAlbumDetailSplitContainer`；不是运行时证据。

| 设备、连接 | 保数据覆盖安装与普通启动 | 偏好 plist |
| --- | --- | --- |
| Apple TV 4K 3 代 / tvOS 27.2 / LAN / UDID 00008110-000235903E99801E | 22:03:52 安装完成，22:03:54 无参数启动，App 路径变化、进程确认、设备捕获 3840×2160 的 Nastart 启动台。描述文件至 12-14 10:06:33。 | 覆装后、启动后均与安装前整文件字节一致，22 键。 |
| iPhone 13 / iOS 16.3.1 / USB / UDID 00008110-001E543122E0401E | 22:04:09 InstallComplete，22:04:10 无参数启动，App 路径变化、PID 与启动台截图确认。描述文件至 12-14 10:29:16。 | 整文件不同：45 键里仅 `diagnostics.entries.v1` 在安装窗口滚动。其余 44 键以同格式序列化比较字节一致，安装后与启动后无新增差异。 |
| iPad A16 / iPadOS 26.6 / LAN | 未更新，保留既有 `b7307389…` 联测基线；本轮无 iPad USB。 | 未读取或改动。 |
| iPhone 18 Pro Max | 不更新、不操作，保留既有 `98fd6e99…`；未重新配对。 | 未读取或改动。 |

iPhone 13 滚动日志摘录（脱敏）：22:03:45.931 / 22:04:01.733 两条 `diagnostics.certificate.pin_mismatch`，`stage=dsmClient`，`requestID=19CC057B` / `E030B7A7`；属安装期间旧进程窗口，另淘汰两条旧记录。随后启动台可见 NAS 状态正常，不据此判断上述请求成功或证书校验绕过。没有修改校验或配置。

| 签名内容 | SHA-256 |
| --- | --- |
| NastartTV-signed.zip | `318f7ae409387f0ae813797844aa37d602f86ea62c16985e77b0155e1f319c15` |
| NastartTV 主程序 | `8c1a751dbcd46815ec0a79133bc79c4ba6274bb9f63aae48dc8bf6132347bc6f` |
| NastartTV.debug.dylib | `f4098a7af420999a36cea41e68ae084681ed74c9f1e46731d9f31f8789367730` |
| Nastart-signed.zip | `142be9b8b17054e567aaa65764887aea9d499eda2310f6aa3b099cb763d488d9` |
| Nastart 主程序 | `70a4515dfc265b3eff810201a08fe88875f047662071b8378e2d168000629dc4` |

候选保存在 Mac 本机证据目录 `/tmp/nastart-sleep-album.WByKj9/{tv,ios}/signed/`；含原始偏好的文件不对外共享。

## 未验项目与现场窗口

- Apple TV 开发通道可用；外接 TVOut 仍报告 backlight off，不能由设备截图替代实体屏幕确认。待用实体遥控分测 Audio Station/Navidrome 左右切栏、12+ 首、长标题和队列切换后 Back 回原行。Home 测试确认实际进入 tvOS 主屏；另用一次 Back 确认 App 内最小化。两条分别取独立近距离 ≥30 秒音频。
- 不重跑旧包已验证的定时画面与时钟。新包在真实分钟级到点时分别采 iPhone 13 DiagnosticLogStore 的 `diagnostics.media.audio_sleep_timer_pause`、TV 会话统一日志的 `event=sleepTimerPause`（关联同一播放代次），并同步采实际扬声器从有声到静音。未启动计时、媒体流或录音。
- 待 iPhone 18 本机手动配合 iPad，同账号原生 Navidrome 以测试项验证双向写入和星标正例。四首一张有效图须独立逐图验证真实封面、占位与回退，不复用四图正例。AirPlay、断连、来电与真人 VoiceOver 仍待现场。
