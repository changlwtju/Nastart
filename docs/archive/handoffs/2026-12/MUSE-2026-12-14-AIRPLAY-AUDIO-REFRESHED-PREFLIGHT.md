# 音频 AirPlay 杂音：更新候选、原故障机与基线窗口

延续 [首次预检](MUSE-2026-12-14-AIRPLAY-AUDIO-DEVICE-PREFLIGHT.md) 与 [A/B 验收方案](GEMINI-2026-12-14-AIRPLAY-AUDIO-STATIC-DIAGNOSTICS-AND-AB.md)。2026-12-14 09:09（北京时间）在 `9f6f095c` 加完整工作树上重建 iOS arm64 Debug，含最新栈列音乐集合源文件；与 08:24 输入清单不同。签名前已确认本轮 tracked 差异和 untracked 清单未变。无 reset/clean、源码修改或设备配置变更。

- 严格验签、ZIP 内主程序及两项哈希校验通过。ZIP SHA-256 `471f0d6f4159d35dc757497fa1bf49b83654d64617596df322747e7217561e3a`；主程序 SHA-256 `1fdd77565d587dc833057f332827a2fcfcb75270bd6ab136f72a7466c083ad3d`。
- 用户确认原故障机是 iPhone 18 Pro Max，当前不在家；既有配对仍显示 paired，但读取应用报 CoreDevice 4016，无 USB 或已验证的无线安装会话。按用户安排，下一现场窗口改为 iPhone 13 对照基线，不能用其结果代表原机。iPhone 13 / iOS 16.3.1 既有 USB 配对已验证，实读安装路径 UUID `9FC6DDCC…`，与 08:24 回执不同，不沿用此前实装哈希。
- 同一台 MacBook Air 的扬声器仍静音。Mac 未识别独立近距录音输入，未确认另机录音。依前置条件未齐先保存现场：未覆装、未启流、未切路由。未取得覆装偏好比对、AAC SHA-256、播放代次、网络流、录音或对应诊断；不判复现或修复。
- 下次窗口先核活跃设备、非静音外放和独立近距录音，再核当前源码及有效签名。iPhone 13 跑本地 VLC、同 AAC 系统 AVPlayer、授权网络原始流。视频 PX-17 不混测。
