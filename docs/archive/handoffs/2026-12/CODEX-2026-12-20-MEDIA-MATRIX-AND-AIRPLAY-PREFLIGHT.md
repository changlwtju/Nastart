# 12 月 20 日媒体矩阵与 AirPlay 前置核对

本轮基于 MacBook 当前完整工作树，HEAD `840cbbfa85097fcba68008309717a32892939b79`。新增视频、音频与接收方式的取证索引，同现有两张验收表互链。覆盖 9 个视频入口及 1 个专项组、8 个实际音频入口／平台组合及 1 个不适用项、6 类投屏／接收检查。未改播放代码或签装，保留设备、NAS 与系统音频设置。 [媒体入口索引](../../../testing/MEDIA-ENTRY-EVIDENCE.md) · [视频矩阵](../../../testing/PLAYBACK-FUNCTION-MATRIX.md) · [音频矩阵](../../../testing/AUDIO-ACCEPTANCE-MATRIX.md)

## 真机前置

| 对象 | 本轮证据与边界 |
| --- | --- |
| iPhone 13 / iOS 16.3.1 | USB 已读到 Nastart 新路径与版本；控件中心实屏未在播放。11:48 既有安装日志的 InstallComplete 对应构建 5b801398…，该工具未把新路径写入回执。WDA 8168 无可用会话，未接管原 DS One 控制窗口。 |
| iPad A16 / iPadOS 27.2.1 | USB 现装应用路径匹配本日 CoreDevice 成功回执 2064，Debug 主程序 `5b8013984a952ef50fb60cde4b6bc85888425456934c8b2ffc598bc14579e020` 严格验签。实屏为系统主屏，原 Nastart 进程仍驻留，原有触控会话不可用。 |
| Apple TV 4K / tvOS 27.2 | 无线现装应用路径匹配本日 CoreDevice 成功回执 3032，Debug 主程序 `4571f80e232c64b16b5bf3caec79b0e77f2708f7ea40bb62b7416c4d5f421692` 严格验签。实屏停在系统 AirPlay 待机页，未操作实体遥控。 |
| MacBook Air / macOS 26.7 | 本机 AirPlay Bonjour 广告解析到当前 MacBook。CoreAudio 默认内建扬声器，系统报告标称 48,000 Hz、2 输出声道、音量 38%，未静音。接收器实际音频协商尚未发生。 |
| iPhone 18 Pro Max | 用户携机外出。未查询或远程使用设备，原 Jellyfin 外地蜂窝和 iPhone 18 → MacBook 的主诉场景本轮不可验证。 |

上述是真机或实际接收器的前置证据。当前三台家中设备缺可独占且就绪的控制或现场条件，本轮真实媒体起播、实际投送与实听各为 0。音轨与格式、持续首声、视频首帧及实际回源都未产生新实机数据。家中 Wi‑Fi 历史结论沿旧包登记。 [上一批已核安装](CODEX-2026-12-19-FOUR-DEVICE-2008-UPDATE.md)

## 文件侧诊断与离线验收

- 复用 App 源码生成一份 Mac 本地 AAC 对照文件，44.1 kHz、双声道、AAC-LC、120.070 秒，测得平均 101.7 kbps，编码目标为 128 kbps。整体解码 RMS −25.73 dBFS，加两层 4 kHz 二阶高通后为 −110.70 dBFS。低频夹具适于验证起声和连续性。检查「发闷」还需要确含中高频的同一份素材。
- 另生成私有 `reference-multiband-36s.flac`，48 kHz、双声道、16 位。三段分别为 500/750、2,000/2,300、6,000/6,500 Hz，在相同高通测量下 RMS 为 −91.57、−49.82 和 −28.65 dBFS。SHA-256 `a94bdd303edcc93e582b0a6100b04fbfaf3af878a194b9a181c56a79a032b5c9`。这些是文件侧解码基线，未经扬声器播放或采集。
- iPhone 13 模拟器 iOS 26.5 的本轮 Debug 主程序 `8653ada8…`。音频诊断/夹具/路由 11 项、视频 AirPlay 原片/回退/Seek 3 项和音频 VLC／AVPlayer A/B UI 1 项均通过。UI 通过播放器推进、暂停和停止检测，未连接 AirPlay 接收端。
- Apple TV 模拟器 tvOS 27.2 的 Debug 主程序 `2ef1fa2f…`。首跑 app 的 x86_64 编译与已生成的 arm64 依赖不兼容。显式以 arm64 复跑后，PCM／WAV Seek、Navidrome 转码定位及协议分派共 5 项通过。均为模拟器或合成资料。
- NetworkMedia 的 macOS 定向回环 6 项通过，实际交换本地 File Station 投影与 WebDAV 的认证范围响应，并覆盖 FTP、显式和隐式 FTPS、SFTP。字节范围与定位回归独立于真实 NAS、实际视频画面和投屏。

## 原故障机后续唯一现场动作

等 iPhone 18 回到 MacBook 所在网络，在两台设备都空闲时选一段能听出原问题的授权素材，或把上面的同一份 FLAC 复制到两端。保持同一个输出与音量，依次听手机本机、MacBook 本机、iPhone 18 通过系统 AirPlay 到 MacBook。记切换时间与 30 秒内的闷、失真、断续或音量变化。若现场已有获授权的独立回环，可同步保存同一窗口；人耳听测也可单独记录。用户暂不在家，无需现在操作。本轮证据尚不能归因到发送引擎、系统协商或接收输出。

原始环境及脱敏结果在本机私有目录 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-20-media-matrix/`。摘要为 `mac-airplay-readiness.json`、`deploy-preflight-summary.json`、`host-fixture-check.json` 与 `reference-multiband-check.json`。模拟器回执为 `airplay-offline.xcresult` 和 `tvos-media-arm64.xcresult`。协议回环为 `network-offline-test.log`。
