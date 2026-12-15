# Nastart 开发进度与 Gemini 临时接续

截至 2026-12-06（北京时间）。用户将近期开发暂交 Gemini。工作区 /Users/lagransun/workspace/Nastart 为 main@9f6f095c 加现有未提交与未跟踪内容。记录时 git status --short 有 173 条（118 条修改、55 条未跟踪）。交接以完整工作树为准。设备使用和安装按现有规则由 Muse／用户安排。

## 当前开发进展

| 模块 | 已有结果 | 仍需证据 |
| --- | --- | --- |
| Audio Station 首页及移动播放器 | 新首页、五类曲库入口、原生横滑架、宽屏和大字号已实现。隔离回归覆盖短拖、目录往返、歌词与队列。iPad 横屏和两台 iPhone 的首页滚动已有真机通过记录。 | 新首页在 iPhone 13 iOS 16.3.1 上的 18 pt 短拖、真实 VoiceOver 和真实封面。 |
| Audio Station 封面 | 同授权、同版且曲目时钟推进后，已解码内嵌图可回填。iOS/tvOS arm64 Debug 编译、34 项 iPad 音频测试、13 项共享客户端测试及 iPad 隔离重开缓存通过。 | iPad 候选 283e4e1f… 只完成阶段性回执。等待《阳明山》《七里香》同包及退出重开结果。 |
| Apple TV | 音乐构图、歌词与 ±15 秒跳转已有签名候选 8c224633…，定向 TV UI 5/5 通过。Jellyfin ISO 真机直放、+15、Menu 及切轨夹具 9/9 有通过回执。 | 新音乐候选的装机身份、实体 Siri Remote、连续跳转、画面与实际出声。ISO 暂停 PGS 真片及 DVD VOB 仍待证。 |
| 网络媒体库 | WebDAV 双库凭证恢复保留旧索引和原封面，已真机收尾。三条 TV 密码遥控、移动剧集转场及 FTP 代表样本有通过回执。[FTP 实机证据](GEMINI-2026-12-03-FTP-REVERIFY-AND-UI-PASS.md) | 真实 WebDAV 缺图、SMB／FTPS／SFTP 的生产边界与实际服务端覆盖，以及其他原生媒体服务实库连调。 |
| 同步与发布 | 本地 Cloud 同步及 NAS Agent 阶段已验收。StoreKit 购买与恢复已有代码和本地测试，iOS/tvOS 无签名 Release 归档通过。 | 正式签名 Release、生产 CloudKit、真机 Sandbox、TestFlight 和 App Store 仍受付费计划及发布决策约束。 |

## 优先解决的问题

1. **Audio Station 专辑缺图**。File Station 显示《十一月的肖邦》和《七里香》均有 Cover.jpg。《十一月的肖邦》在候选 283e4e1f… 上专辑图返回 404，原始专辑艺人 0/12、五组候选版次 ID 均无值，严格匹配未发起。《夜曲》内嵌图已实机显示。《七里香》此前返回 200、480×480 JPEG，图片来源及同包重开待核。先在授权窗口对照 JPG 预览、群晖网页专辑页和 Nastart 的脱敏参数／HTTP／缓存。网页缺图优先查群晖的专辑封面关联。网页有图而 Nastart 404 时比对请求。
2. **Apple TV 音乐与 ISO 真机验收**。近期 Apple TV 保持现状。待用户安排独占窗口，先由 Muse 逐台核对当前构建、签名、已装身份及普通启动，再验实体遥控、封面、焦点、跳转和实际声音。分别记录画面、遥控事件和声音，保留真片暂停 PGS 的既有失败。DVD VOB 沿用授权样本边界。
3. **实际来源和移动端边界**。已授权 WebDAV 缺图走 Debug 单父目录只读诊断。iPad 的 TLS −1202 用原连接复核，维持证书校验。移动新首页补 iOS 16 和 VoiceOver。其他真实媒体服务、通知送达及跨端同步按原计划分设备补验。

## 待开发与后续里程碑

- 先关闭有复现证据的核心播放问题。Jellyfin／设备文件按同片、同轨、同字幕、同位置和同网络比较首帧、再缓冲及深 seek，弱蜂窝单列。再补 PiP 往返、HDR／字幕、跨端轨道与断点偏好。
- 视频播放器后续能力含本地字幕导入、播放器内选季选集、章节、片头片尾、在线字幕和投屏。Dolby Vision／Atmos 按实际输出验收。手动清晰度入口按用户决定暂缓。
- 网络媒体库继续核真实大型目录与授权边界、只读扫描、图片缓存和错误恢复。正式签名 Release、生产同步及商店提交流程留到条件具备后。

## 接续入口与交付

先读根 AGENTS.md、[当前进度](../../../../PROGRESS.md)、[当前交接](../../../handoffs/CURRENT-PLAYBACK-HANDOFF.md)、[播放调试规范](../../../handoffs/PLAYBACK-DEBUG-RUNBOOK.md)和本轮[封面诊断](CODEX-2026-12-06-AUDIO-STATION-ALBUM-IDENTITY-DIAGNOSTICS.md)。验收和完整待办见[功能矩阵](../../../testing/PLAYBACK-FUNCTION-MATRIX.md)、[播放需求总账](../../../project/PLAYBACK_EXPERIENCE_PRIORITIES.md)、[大目标路线](../../../project/BIG-TARGETS-ROADMAP.md)及[发布待办](../../../project/PLUS-RELEASE-BREAKDOWN.md)。

首批做封面定位和证据支持的最小修补。保留所有现有工作树内容和回填身份限制。真机证据未到时可核对请求构造和现有隔离夹具。生产代码有改动时跑受影响模块编译、定向测试和文档检查。按实际包身份、完成范围、测试结果、失败和剩余缺口写月度交接。真实连接、凭据、原始响应与设备资料留在本机私有证据区。
