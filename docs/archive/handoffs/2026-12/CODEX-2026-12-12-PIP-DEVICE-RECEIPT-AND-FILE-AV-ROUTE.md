# 移动画中画回执与设备文件 AVPlayer 路线

## 本包登记

- 签名 Debug `b01c18eac…`。iPhone 13 Jellyfin《国王大道》`42D3333C` 为 KSPlayer 原画，系统小窗暂停、继续、暂停与播放两态恢复全屏均通过，横屏选中值前后一致。独立系统 X 在 154.633 秒关闭，原详情回读后以 `0C93153D` 从该位置继续出画。
- iPad A16 Jellyfin《雪诺大人》`ABB41DAC` 为固定 12 Mbps、AVPlayer／localHLS。系统暂停、继续、两态恢复全屏均通过。独立系统 X 在 151.432446 秒关闭，详情显示 02:31，普通入口以 `6FDCEC4C` 回读该位置并出画，重开实际使用 Auto／KSPlayer。
- iPad 设备文件《斗破苍穹剧场版 双帝之战》`1A94E94E` 的 KSPlayer 小窗恢复回原项已通过。设备文件 AVPlayer 仍待验。SpringBoard 主屏小窗已通过系统 Home 命令取证，实体手势另留。远程屏底上滑仅记录该输入通道未到达主屏。HDR／Dolby、真实字幕、物理实声、PX-17 保持各自窗口。 [Muse 真机回执](MUSE-2026-12-12-PX05-PX07-PIP-DEVICE.md)

## 设备文件 AVPlayer 补验入口

用此前已授权且实测过的 S19《指环王1：护戒使者》加长版，设备文件原片 128,795,641,934 字节。11-12 iPhone 13 实际由设备文件选到 `verifiedJellyfinHLS` 10 Mbps，播放 trace `BF2DFD97`，该轮实际显示未证。更早的 10-17，同一 S19 从设备文件选到该路线 4 Mbps 后有实际出画，也出现后续冻结。本轮只以这些回执核可选路线，当前可读性和出画仍需现场确认。 [11-12 选流](../2026-11/CODEX-2026-11-12-PLAYBACK-POLICY-T2-4G-V7-V10.md) · [10-17 实画](../2026-10/2026-10-17-DUAL-ENTRY-CELLULAR.md)

当前源码中，iPhone 13 普通 Greenfield Debug 从「设备 → 文件 → 已有 DSM 影视来源 → S19 目录 → 同版视频详情 → 播放／继续观看」进入。可用时采用已授权的蜂窝窗口。仅现有会话有效、设备文件与 Jellyfin 唯一同版匹配、探测判原片超出可用容量且 HLS 协商通过时，文件入口才返回 `.dsmFile` 的 `verified-file.m3u8`，其回环清单在规划中归 `localHLS`，选系统 AVPlayer。Wi-Fi 下的普通初始匹配分支跳过，蜂窝中的匹配或协商失败也可能回原片。码率由现有策略选择。 [文件预备](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift:1680) · [规划选引擎](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackPlanningPolicy.swift:2564)

Muse 先核本包对应的当前构建输入和现装身份，匹配时沿用。用普通文件详情入口，核同一播放 trace 的 `preview_stream_started transport=verifiedJellyfinHLS`、来源 `dsmFile`、`localHLS`、AVPlayer 及实际出画，再进行设备文件小窗补验。先取暂停回原项与位置、再取继续和播放回原项，独立用系统 X 关闭并回读书签。如果样本不可读、回原片、只见内部时钟或无法开启现有蜂窝窗口，保留具体阻塞并结束该窗。蜂窝窗结束即停止自有流量，恢复原 Wi-Fi，核原网络连接与状态栏图标。实体 Home 手势有现场时另取。
