# 2026-12-07 iPad 横屏 AirPlay 与 iPhone 13 蜂窝起播：真机回执

前置离线报告：[Gemini 交接](GEMINI-2026-12-07-IPAD-AIRPLAY-AND-CELLULAR-ROUTE.md)。未重复测试第 3 批已通过的全曲库、专辑边界。

## 安装

- 当前完整工作树 `main@9f6f095ceeb536ad1a2071d2000c45e148f57093`；构建前后 tracked diff SHA-256 `29139a28431efcb01605fcb8a52f0cc01e40459da673a98495193749827f4239`，未跟踪文件哈希清单 SHA-256 `b49e500438487cfc0d98f071505c9bde69897f494afb38e1fb342ec7d0a96b2d`。iOS arm64 Debug，最低 iOS 16.0，10:12:09–10:13:36（北京时间）。使用 Debug 采集 Release 不输出的 AudioStationPlayback 日志；不是 Release 的真机结果。
- 主程序 SHA-256 `c61008e23bb123f6141a9f5cc1ab72fa803003dba3ca886f709b4fe56fb293ed`，实际没有分离的 Nastart Debug dylib。签名 ZIP `5aa65417972d855028369cb2a8a10e07fcd6fde1880ed9294326d52c26b903c7`；iPhone 13 实际使用的同主程序 IPA `5af5c3835f95dc1ed2049c4f92d923da1e71668510de0074fd65caeb30b7cf90`。签名、描述文件覆盖两机和主程序拆包校验通过；描述文件到期 12 月 8 日 10:12:36（北京时间）。
- iPhone 13 iOS 16.3.1 (20D67)，iPad A16 iPadOS 26.6 (23G71)，均经 USB 保数据安装并无参数启动，安装路径发生变化。安装前、安装后、无参数启动后偏好文件字节一致；分别 44、35 键。iPhone 13 保留原 HTTPS 域名及 5001，iPad 这台原本保存的是 HTTP 局域网 IP 及 5000，未改动；未改真实文件、歌单、凭据和证书策略。

## iPad 实测

- 《夜曲》横屏顶栏依次显示歌词、队列、AirPlay、更多。横屏与竖屏快捷 AirPlay 均弹出原生音频输出列表，没有切换实际输出设备。横屏封面、歌词、队列间切换，播放、上下曲及进度条坐标保持；同曲时钟推进。
- **队列旋转失败 2/2**：横屏打开队列 → 旋转竖屏，队列 sheet 仍显示同曲 → 不点关闭，旋回横屏，队列按钮取消选中、面板消失。播放与暂停各一次，暂停对照同曲及 02:01 保持。歌词面板转到竖屏仍显示。可疑原因待验证：`AudioPlayerView.swift` 的竖屏 sheet 回写在横竖容器交接时清除了共享 `queuePresentation`；真正用户关闭应仍能清除队列状态。
- 横屏「更多」能打开选项面板，首屏可见收藏、歌单、±15 秒；这一轮滚动尝试未找到「音频输出」行，未将「更多 → 音频输出 → 系统列表」标为通过，也不能据此断言没有该入口。
- 测试曲目已暂停。AirPlay 设备名称从分享截图中隐去。

## iPhone 13 实测

- 先在 Wi-Fi 打开 Audio Station 和《十一月的肖邦》；控制中心断开 Wi-Fi，原生状态与播放器状态栏确认 4G；10:16:20 点击《夜曲》。10:16:23/26/30 播放时钟 00:00 → 00:03 → 00:06，实屏随后 00:07。无证书或连接错误出现，既有信任策略未更改。
- 同一应用进程，Wi-Fi 的 `dsm-session` / 已验证目录与 4G 的 `vlc-stream` 是同一脱敏 origin。切换窗口未发出 `route-reselection` 或 `playback-route-reselection`。实际起播、探针、解码日志为 `routePrivate=no`，其脱敏 HTTPS 域名和端口与保存值匹配。验证了 4G 正常走保存公网端点；未覆盖“Wi-Fi 已用私网会话，切换后实际换地址”分支。
- `MediaPlaybackProbe`：206，`audio/mpeg`，`Content-Length: 2`，`Content-Range: bytes 0-1/9040000`，无 `Accept-Ranges` 响应头，`originChanged=no`。长度 2 对应探针请求的两个字节，不是整首流的实际接收长度。
- `audio_stream_decoded`：MP3／44,100 Hz／双声道／320,000 bps，来源 `decoderTrack`，独立于 320k 请求策略。无独立声学采集，不能用解码与时钟确认扬声器出声或出声延迟。
- 10:16:31 暂停，随后终止本轮已核实的目标 App 进程；10:16:52 原 Wi-Fi 的网络名、连接状态及信号已确认恢复。停止本轮自有 Runner、转发、采集；最后普通启动并观察首页及 Wi-Fi 状态栏。原保存地址和信任策略在切网后再次核对未变。

iPhone 18、Navidrome 服务端喜欢和歌单边界、长无损及冷门真样本、Apple TV 保持待验。
