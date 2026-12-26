# 测试与验收

| 内容 | 入口 |
| --- | --- |
| 当前执行与正式范围 | [视频 19×4 与全入口矩阵](PLAYBACK-FUNCTION-MATRIX.md)：容量/格式代表集、全视频入口（DSM/File Station/Jellyfin/Emby/Plex/WebDAV/SMB/FTP/Apple TV/ISO）、视频 AirPlay 投屏、分段计时与收尾；[早期目标与边界](PLAYBACK_VALIDATION_TARGETS.md) |
| 音频与投屏验收 | [统一音频与 AirPlay 验收矩阵](AUDIO-ACCEPTANCE-MATRIX.md)：Audio Station/Navidrome/文件/网络库/Apple TV 全入口调试矩阵、AirPlay 音视频投屏与实声对照（含 iPhone 18 Pro Max → MacBook 杂音排查） |
| 媒体入口与证据 | [逐入口取证索引](MEDIA-ENTRY-EVIDENCE.md)记录设备包、真实路线、旧片源、模拟器和现场阻塞。 |
| 界面与导航 | [界面一致性路径验收](UI-CONSISTENCY-MATRIX.md)：主子页、返回、动态字号、跨窗宽与低频功能归位 |
| 设备观测 | [CLI 真机观测](CLI-DEVICE-OBSERVATION.md)、[竞品设备矩阵](COMPETITOR-DEVICE-MATRIX.md) |
| 测试样本 | [固定样本索引](samples/README.md) |
| 历次结果 | [按月结构化结果](results/README.md) |
| 如何执行 | [分层回归流程](../development/playback-development-workflow.md)、[真机规范](../handoffs/PLAYBACK-DEBUG-RUNBOOK.md) |

结果对应特定源码、安装包、设备及实际链路。历史通过不自动继承给当前构建，工具成功也不等于播放/流畅验收。
