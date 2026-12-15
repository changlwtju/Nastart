# iPhone 18 Pro Max 第 3 批收口 Debug 部署同步（2026-12-08，不改源码）

## 1. 本轮部署核对结论（来自 Muse 回执）

依据 [MUSE-2026-12-08-IPHONE18-SLEEP-TIMER-BUILD-SYNC.md](MUSE-2026-12-08-IPHONE18-SLEEP-TIMER-BUILD-SYNC.md) 与同源码前次部署回执 [MUSE-2026-12-08-TV-ALBUM-AND-SLEEP-TIMER-DEPLOYMENT.md](MUSE-2026-12-08-TV-ALBUM-AND-SLEEP-TIMER-DEPLOYMENT.md)，同步登记至 [AUDIO-ACCEPTANCE-MATRIX.md](../../../testing/AUDIO-ACCEPTANCE-MATRIX.md)（**未修改任何产品代码，不重做已过项，不把部署或普通启动外推为功能通过**）：

1. **iPhone 18 Pro Max（`iPhone19,7` / `iOS 27.0 (24A8428)` / USB / UDID `00008160-001468D401A0000A`）**：
   - 用户明确允许 iPhone 18 配对与更新；安装前由用户手动确认系统相机正常。**安装未启用屏幕镜像、采屏、远控或相机采集，安装后相机未独立复验**。
   - 使用与 iPhone 13 同源码（`9f6f095ceeb536ad1a2071d2000c45e148f57093` + 完整第 3 批收口工作树）的 arm64 Debug 签名产物：`/tmp/nastart-sleep-album18.Xqq6pa/ios/signed/Nastart-signed.zip`（ZIP SHA-256 `fb2393f216e503f03de9b21c202ce575e6e506f2eea5b7b60f2a6d6439ca6f1b`，主程序 SHA-256 `9b37c01323010d1caacca7fe24f95656feb4bceaead83f7639ccff3b295a8779`，描述文件有效至 `2026-12-15 18:57:45` 北京时间）。
   - `22:27:09` 保数据覆盖安装完成，`22:27:10` 无参数启动成功（新安装路径及 `Nastart` 进程已确认）；安装前、安装后、启动后偏好 plist 整文件字节一致（`42` 键）；原保存 DSM 域名和显式端口保持（未实测媒体请求实际会话路线）。
2. **其余三台真机状态核对（未在本窗口重装）**：
   - **Apple TV 4K**（`tvOS 27.2` / `00008110-000235903E99801E`）：保留 `22:03:52` LAN 保数据覆装之同源 Debug `8c1a751d…`（ZIP `318f7ae4…` / dylib `f4098a7a…`，描述文件至 `12-14 10:06:33`，`22` 键一致，无参数启动 `3840×2160` 启动台，外接 `TVOut backlight off`）。
   - **iPhone 13**（`iOS 16.3.1` / `00008110-001E543122E0401E`）：保留 `22:04:09` USB 保数据覆装之同源 Debug `70a4515d…`（ZIP `142be9b8…`，描述文件至 `12-14 10:29:16`，44/45 键一致且仅安装窗旧进程 `diagnostics.entries.v1` 滚动）。
   - **iPad A16**（`iPadOS 26.6`）：继续保留既有 `b7307389…` 联测基线。

## 2. 明确不关闭的待验边界

- **休眠定时**：不关闭 `iPhone 13` / `iPhone 18` / `Apple TV` 真实分钟级到点专用回调日志（`diagnostics.media.audio_sleep_timer_pause` / `sleepTimerPause`）与物理扬声器从有声到静音及定时后路由/来电不偷播。
- **物理实声与中断**：AirPlay ≥30s 外放实声、暂停/断连零漏音、拔有线耳机/断蓝牙（`audio_route_change`）、真实来电恢复（`audio_interruption`）、真人 VoiceOver 及 Apple TV Home/Back ≥30s 实声与新版双栏专辑遥控焦点（含左右切栏、12+ 首、长标题、队列切歌 Back 回原行焦点）均维持待验。
- **Navidrome 跨端联测**：保留为 `iPhone 18`（本机手动操作，若联测时启用任何设备相机/屏幕需先获用户现场确认）配合 `iPad` 核验双向写入、测试星标跨端正例与「4 首仅 1 张有效图」逐图负对照，不因本次装包关闭。
- **既有约束**：CarPlay 继续禁用；TV Release 继续要求有效 CloudKit 描述文件；不改真实 NAS 文件/歌单/评分/账号/端点/证书与播停策略。
