# 清流启动台、事项、音频设置：真机回执

2026-12-15，北京时间。延续[开发交接](GEMINI-2026-12-15-SIX-SCREENS-POLISH-CLOSEOUT.md)，HEAD `9f6f095c` 加全部未提交工作树；核构建、验签与嵌入描述文件。唯一 iOS arm64 Debug：ZIP `12f3db30b326475435a49d870bacbd41edf1965407ef59e707b71f80f775837c`，主程序 `f5d6cfc4999b69a6d61781538c16c803a3bf8d6b51a53a67036a7610fbbe7a74`，描述文件至 12 月 20 日 10:03:29。

| 设备 | 普通装机与启动 |
| --- | --- |
| iPhone 13，iOS 16.3.1，390×844 pt | 20:35 保数据覆盖并普通启动；前、后与启动后三份偏好 48 键逐字节一致。 |
| iPad A16，iPadOS 27.2.1，竖屏 820×1180 pt | 20:34 保数据覆盖并普通启动；前、后与启动后三份偏好 39 键逐字节一致。 |
| iPhone 18／Apple TV 4K | 未更新；iPhone 18 当时不在可用链路。 |

## 已证

- **清流启动台**：[iPhone 13 脱敏实屏](six-screens-polish-device-evidence/iphone13-launchpad.jpg)。物理 iPhone 13 与 iPad 以隔离数据验证，两张卡片实际着色外沿同为 16 pt；按直边像素采样，不把 NAS 文本组合的 x32 AX 框误作卡片边界。零告警保留「服务分组」、无叹号。iPhone 13 恢复失败显示「离线」而非「在线」。有两项告警时叹号的 Button 标签为「需关注 2 项」；进入 Navidrome 服务详情，Back 再关闭列表，收藏保持折叠，分组原位置 y305→305 pt。
- **事项**：[iPhone 13 脱敏实屏](six-screens-polish-device-evidence/iphone13-tasks.jpg)。证书、域名、Agent 配对、存储空间四行均到只读页，无「保存提醒」；隔离值分别为剩余 19 天、尚未配置主域名、未配对、占用 78%。监测页说明默认闭合、可展开。历史列表没有时间，进入后显示夹具真实记录的归档时间；原行 y192→192 pt；历史行 AX 值为「服务不可达」。夹具没有真实已配置域名、已配对 Agent 或无归档时间历史样本，未冒充这些分支的现场验证。
- **音频设置**：[iPad A16 脱敏实屏](six-screens-polish-device-evidence/ipad-audio.jpg)。物理 iPad 使用进程内标准字号与 AccessibilityXL：较大字号标题左对齐，完整选值另起一行；「蜂窝转码（MP3）」在直通显示，进程内选择 MP3 策略的只读覆盖下隐藏；规则说明默认收起，可以打开。尺寸和文本来自实屏与 AX，两者均不是原生 VoiceOver。

本轮使用隔离 UI 夹具模拟零告警与断连，没有断开真实 NAS；也未测真实播放行为。字号变化是单次进程参数，不冒充系统更改。原生 VoiceOver、系统字号实际切换、iPad 双 App Split View 和 Apple TV 实体 Siri Remote 仍单列。

## 未闭环与收尾

- [iPhone 13 音频标准／AX10 实屏](six-screens-polish-device-evidence/iphone13-audio-ax-incomplete.jpg)：标准字号下直通开关可见、说明能展开。AX10 已观察到歌词值与上下曲长值另起一行；在 390×844 pt 继续自动上划到蜂窝行未取得可点证据，末次画面停留在 Audio Station 策略区（末屏回到了原 MP3 状态，非直通支路），驱动返回 LookupError mine.players.audio.cellular_mp3。不能据此定性为产品控件丢失，也未把完整大字号流程标通过。iPad 单独完成直通／非直通显隐及展开说明下半段的观察。
- 结束两台均恢复无参数普通启动；iPhone 13 最终只变更诊断条目，iPad 仅诊断与 StoreKit 本机检查时间戳变化，未改用户偏好。未采真实媒体播放输出。未改源码、NAS、端点、证书、配对或用户系统字号。
