# Apple TV 安装及 iPhone 13 Jellyfin 窗口

2026-12-19 15:10:43–15:10:51（UTC+8），Apple TV 4K 第三代（AppleTV14,1，tvOS 27.2，无线 CoreDevice）保数据安装 Nastart `0.1.0 (1)`，序号 `2936`。新包主程序 SHA-256 为 `b413b3bdf912d0b2a194f3993471620e8e0f9d78aecbdaa6c4c26eec33335ce2`。安装时核准原包路径、签名兼容和新包来源，新路径与回执匹配。应用组路径一致，系统分配了新数据容器路径，安装后偏好文件逐字节一致，正常启动后仍为原 22 项。新版本启动台显示 DSM 在线。实体遥控本窗未按。 [已装包交接](CODEX-2026-12-19-TV-TOOLBAR-POLISH.md)

私有回执在 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-19-tv-polish-install/receipt.json`，已脱敏记录安装状态和包身份。原始装机回执和启动台实屏停留在本机私有目录。

## iPhone 13 Jellyfin

iPhone 13（iPhone14,5，iOS 16.3.1）USB 在线且解锁。Nastart 查到现装版本 `0.1.0 (1)`，描述文件有效。现有 WDA 会话前台为 DS One，未收到窗口释放，尚无这次的 Jellyfin 实播或设备网络数据。窗口只读核对在 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-19-iphone13-jellyfin/window-check.json`。

既有样本的条件不同。《指环王：护戒使者》S19 已有家庭 Wi-Fi 下公网原画 Range 对照，实屏采样上界为首播 7.35 秒、重播 10.44 秒。《杀死比尔》V7 的历史家庭 4G 样本里，所选音轨触发 HLS 12 Mbps，内部首帧 15.897 秒。《变形金刚》2007 ISO 在历史家庭 Wi-Fi 窗口走 UDF、直通及本地 Range 代理，有实际出画。本轮须重新确认同名影片的实际版本、容器、音轨与字幕。 [S19](CODEX-2026-12-18-IPHONE13-JELLYFIN-PAIRED-RECHECK.md) · [V7](../2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-V7-V10.md) · [变形金刚 ISO](../2026-11/CODEX-2026-11-13-TRANSFORMERS-ISO-JELLYFIN-COMPARISON.md)

只需释放 13 的 DS One／WDA 窗口。之后沿已有 Jellyfin 入口确认 13 的终端网络和服务回源，三类样本使用相同起点和各自原有音轨、字幕。记点击、引擎就绪、首次可辨画面、首段或首 Range 首字节、有效正文吞吐、缓冲次数和停顿总长，走一次有界跳转并记录实际出画和正常退出。配对重播时保留起点和播放模式。报告分别列设备网络与实际回源。归零自有播放、采集及会话。 [有界采集](CODEX-2026-12-19-BOUNDED-SYSLOG-CAPTURE.md)
