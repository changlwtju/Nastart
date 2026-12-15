# PX-05～07 系统画中画真机回执（2026-12-12）

接续 [Codex 实现与本地验证](CODEX-2026-12-12-PX05-PX07-PIP-LIFECYCLE.md)。沿用 10 项定向回归、无签名 iOS Release，未改产品源码。

## 构建和签装

HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加完整工作树：tracked diff SHA-256 `c53ceaae1d4e54984023f5dc026b0149931e2933d83e78653be72800a2f99917`；untracked 内容清单 `bbef35c35ffb6f4b26b3531a25cf8ca19708d3b20e617597dd58c326fbf74ca4`。北京时间 18:43:32–18:44:12 编译 arm64 Debug；两台同包保数据覆盖并普通启动。深度验签通过；描述文件覆盖两台，有效至北京时间 12 月 14 日 10:29:16。ZIP SHA-256 `cfc44179db54eb17095ff0e28d36fdca2582cbde30c9eb8830a9d4f821a20620`，主程序 SHA-256 `b01c18eac6a1f50b77a999d7682fb7bc87969c8ad5ca23850e90626c1823e712`，来自已验签安装输入，由安装路径与回执关联。

- iPhone 13（iPhone14,5 / iOS 16.3.1 / 20D67，USB、UDID `00008110-001E543122E0401E`）：18:44:39 安装、18:44:41 无参启动，新 UUID `D7F140A7-4853-4A80-8059-B02CE3BBBA47`，48 个偏好只更新诊断环。
- iPad A16（iPad15,7 / iPadOS 27.2.1 / 24B156，USB、UDID `00008120-000865400C920032`）：18:44:25 安装、18:44:26 无参启动，新 UUID `5749B10D-0A62-4537-A187-FD34BEB29E25`；38 个偏好键及整文件安装前后、启动后字节一致。

## iPhone 13：Jellyfin KSPlayer 原画

《国王大道》S01E02，trace `42D3333C`，plan `138427DE` / route `756EEB97`，KSPlayer / directPlay / localRangeProxy。已核系统小窗实际画面与系统控件，不把应用按钮当作系统控件。

| 小窗会话 | 真机结果 |
| --- | --- |
| 1，暂停回全屏 | 58.761 秒请求、59.380 秒小窗成立；18:46:58.077 系统暂停，requested/actual 均 false，82.356 秒。恢复请求、成功、停止均为 82.356 秒，wantsPlayback=false，前后真实图与暂停姿态一致。更多面板前后均是 `playback.orientation.landscape` 选中（AX value=1）。第一次尝试继续时控件未显，未计入成功。 |
| 2，继续与播放回全屏 | 重新以原 82.356 秒暂停态入小窗。屏底触摸上滑未到系统主屏（仍 Nastart，作为输入通道未证）；WDA 系统 Home 命令另证 SpringBoard 主屏与暂停小窗。点系统播放键后 requested/actual 变 true，从 82.356 秒推进。正在播放时小窗恢复成功于 106.249 秒，停止小窗时 106.953 秒，继续有真实活动画面。主屏截图遮挡无关个人图标与文字。 |
| 3，系统关闭与书签 | 另一次打开小窗，用系统 X 关闭，18:49:46.848 `pip_stopped(restoring=false)`，154.633 秒。Jellyfin 接受同位置 stopped，上层详情仍为原集。在详情点继续，新 trace `0C93153D` 提交 154.633 秒，内部首帧时钟 154.761 秒，实际画面约 02:36。此次非用 App 全屏 X 关闭。 |

## iPad 设备文件：补充原项证据，不当作 AVPlayer

设备 → 文件 → 影视目录的《斗破苍穹剧场版 双帝之战》MP4，trace `1A94E94E`，plan `CEB476E7` / route `4E6BFB62`；真实入口虽为设备文件，实际走 KSPlayer / directPlay / localRangeProxy。系统小窗保留该文件项，恢复成功 165.0045 秒，停止小窗为 165.6235 秒，实屏回同一部且时钟继续。历史 S08 文件夹当前无可读文件，另外该 MP4 也未选择 AVPlayer。不可用这两条观察冒充设备文件 AVPlayer。

## iPad AVPlayer 补充对照：来源为 Jellyfin

《雪诺大人》S01E03 从 Auto 手动切 12 Mbps，18:52:08.113 提交 `10AF6EEA → ABB41DAC`；实际为 AVPlayer / localRemux / localHLS，plan `EFB6C7ED`，route `716E213B`。小窗、系统按钮和全屏均有前后实屏；不能用该结果关闭设备文件 AVPlayer 项。

| 小窗会话 | 真机结果 |
| --- | --- |
| 1 | 96.948 秒进系统小窗。系统暂停后静止，18:52:46.946 恢复成功，位于 111.909543 秒、wantsPlayback=false。全屏仍暂停，片集与画面未切走。 |
| 2 | 原 111.909543 秒暂停入小窗，点系统继续后小窗确实更新。18:53:15.260 播放中恢复成功 115.425472 秒、wantsPlayback=true，结束小窗时 116.037950 秒，恢复全屏继续有画面。 |
| 3 | 132.686525 秒进小窗，独立系统 X 关闭，`pip_stopped(restoring=false)`，151.432446 秒，Jellyfin stopped 同值获接受。原集详情显示 02:31。从普通入口继续时实际自动回 KSPlayer（`6FDCEC4C`），请求 151.432446 秒，内部首帧时钟 151.522 秒，真实出画见 02:35。通过的是书签回读，不是重开后固定画质或 AV 引擎保持。 |

本轮不验 HDR／Dolby、真实外置字幕和物理实声；PX-17 仍等两个合格 MP4 与接收器。待补为确实进入 AVPlayer 的设备文件一条，以及实体 Home 手势（系统主屏小窗已有 Home 命令证据）。未改真实 NAS、证书、配对；两台已关闭自有播放／Runner，恢复无参普通启动，手机转发 8198 已关闭。
