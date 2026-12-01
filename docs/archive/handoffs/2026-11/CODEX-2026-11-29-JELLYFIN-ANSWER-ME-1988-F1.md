# Jellyfin F1 · Answer Me 1988 第一季源文件取证

2026-11-29 · 工作区 `/Users/lagransun/workspace/Nastart` · Git `aa35948e` 加现有工作区改动。

**归因为文件。** Jellyfin 服务器打开 S1E2 和 S1E3 的 NAS 原文件时，FFmpeg 均报告 `EBML header parsing failed` 与 `Invalid data found when processing input`。11 月 28 日 10:34 的媒体库扫描对两集已经报告 `ffprobe failed - streams and format are both null`，早于两份晚间验收包构建。

## 同样本对照

| 路径 | S1E2 | S1E3 |
| --- | --- | --- |
| iPhone 13，签名 Debug `38d1ffb0…` | 播放器无法打开，无画面 | 点下一集报无法准备，无画面 |
| iPhone 13，签名 Debug `79d9a4f5…` | 00:00/00:00、0 KB/s，无画面 | 当轮未单测 |
| Jellyfin Web，11-29 07:04 | 播放失败；服务端 FFmpeg 读 EBML 头失败 | 播放失败；服务端 FFmpeg 读 EBML 头失败 |
| Mac 从同一 NAS 文件各读 256 KiB | 首四字节 `c6e10d77`，`ffprobe` 退出 1、0 轨 | 首四字节 `98849a1a`，`ffprobe` 退出 1、0 轨 |

同一共享的《冰与火之歌》S01E01 MKV 对照样本以 `1a45dfa3` 开头。用相同字节预算探测，`ffprobe` 退出 0，识别为 Matroska，读出 HEVC 视频、AC-3 音频和字幕轨。另抽查 Answer Me 1988 第一季 20 个 MKV 的前 32 KiB，均找不到 EBML 头签名。损坏发生环节未知，整季逐集播放未验。

11-29 浏览器已有会话能读库、搜索和进入两集，片源解析已进入服务器 FFmpeg。服务器日志中这两次媒体来源为本地文件，时长空、`MediaStreams` 为空。SMB 对原文件的读取复现同一容器解析错误。当前证据足以把 F1 定到源文件，与手机端构建、播放 URL 和账号令牌分别独立。当前 iPhone 13 与 iPhone 18 的 DeviceId 未重新比对。

[第 1 件 Muse 结果](./MUSE-TO-CODEX-2026-11-28-PLAYER-BASICS-PIECE-01-QUEUE-ACCEPTANCE.md) · [第 2 件 Muse 结果](./MUSE-TO-CODEX-2026-11-28-PLAYER-BASICS-PIECE-02-LOOP-SHUFFLE-QUEUE-ACCEPTANCE.md)

## 恢复与验证

- 产品源码、NAS 原文件以及应用配置维持现状。本批只记诊断、进度及验收跟踪。Mac 核对两份现有签名包主程序 SHA-256，与 Muse 回执一致，两个 Debug 动态库也确为不同产物。
- 只读查现有下载目录、共享回收站及 qBittorrent 在位任务，未发现对应的可恢复副本。现有定时备份排除影音。DSM 旧会话要求重新登录，服务端快照尚未核实。
- Xcode 27.2 的 iOS Simulator arm64 主目标编译链接和完整 iOS 测试源码类型检查通过。Debug 离线构建调试动态库 SHA-256 为 `2e8e5af7bc01c889e695d653786aeb8b9529b604c779ec2e1aeb5dee4ed4db7c`。
- 8 项现有 Jellyfin 定向 XCTest 在 macOS 隔离环境通过，覆盖真实 HTTP 状态、会话拒绝、播放准备错误和 LAN 同服务器验证。S1E2、S1E3 与正常 MKV 的三组容器对照断言通过。
- 本批真机安装、操作均为 0。S1E2/S1E3 的新真机出画待片源恢复后验证。Muse 可用健康连续两集先独立验收上一集和下一集；原两集需等找到健康副本，确认 `ffprobe` 有视频及音频轨、Jellyfin Web 已出画，再在 iPhone 13 复验同名两集。

原始 Jellyfin 和 FFmpeg 日志留 Mac 本机。验收回传使用包哈希、样本、网络、实际引擎、首帧及进度、同窗脱敏日志。
