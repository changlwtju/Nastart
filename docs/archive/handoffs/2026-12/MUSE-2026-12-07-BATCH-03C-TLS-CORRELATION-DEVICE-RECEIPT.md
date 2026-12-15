# 3C TLS 请求关联与实机锁屏回执

2026-12-07 18:33–18:37（UTC+8）。承接 [本批交接](GEMINI-2026-12-07-BATCH-03C-TLS-CORRELATION.md)。不重复已通过的 iPad、全曲库、媒体卡及缓冲意图回归。

- iPhone 13 iPhone14,5、iOS 16.3.1 (20D67)、USB UDID `00008110-001E543122E0401E`。HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` + 完整工作树；tracked diff SHA-256 `5080c85eb4b8f9dee6c8c0509decc5f1967a54f8d96f80592c57b65b11c2e804`，untracked 清单 `86b35dee10666a1066dc7042f1f364fe222c395c2af2890e5b1c268c737a4693`，编译前后相同。
- Debug arm64，构建 18:33:22–18:34:28，未签主程序 `60324bbfa46e01a6bae2a979ee715bee3987ada275721f14e5f2164854edd41f`。签名 ZIP `03d3ed312ad851d848c0104045c3f88932c17791b9e4e14c770bb081823af864`，安装 IPA `d8d342e683477573db883cfdc38be30f0cba5116525022837f574a4347893c0e`，ZIP 和 IPA 内同一签名主程序 `669f6910ed71aa6648a268646b8fdbede72c0194a6900c2a2f4b85d60d7e344d`。签名、有效期与设备覆盖核过，18:34:51 InstallComplete、新路径与无参数启动核过，不冒称从设备读取了二进制。
- 覆装前/覆装后/普通启动偏好文件 44 键且字节一致。完成后再停播并无参数启动，差异仅 `diagnostics.entries.v1`。未改用户保存端点、凭据、NAS 文件、真实歌单和证书策略。
- TLS：18:35:07.928、13.820、29.693 在 `dsmClient` 同一目标拒绝日志分别带 8 位 `B228F6B3`、`37AC63FA`、`D7974A48`；源码保持不符时取消证书质询，实机未见被拒 ID 转成功。18:35:38.773《夜曲》`mediaProbe` 的 `C54C38ED` 记录 `decision=notObserved reason=noChallengeFromURLSession`，38.774 同 ID、同目标记录 `206 audio/mpeg tlsCallback=notObserved`。两条路径脱敏主机一致但端口不同；不把没观察到回调说成校验通过或绕过。
- 实际真机锁屏通过：18:35 框架锁状态 false→true，短唤醒后仍为 true，SpringBoard 实屏显示《夜曲》、周杰伦和封面，确认后解锁恢复。不是下拉通知媒体卡。
- 物理出声未确认：独立 MacBook 内建麦克风 8 秒播放→暂停对照无可靠歌曲/声学差异，未分享环境录音。需要手机靠近独立麦克风或现场有声录像。不能以系统媒体卡 / 播放时钟替代。
- `routePrivate=no`，未切 4G。18:34:12 Apple TV 的 App 查询仍报 `com.apple.dt.CoreDeviceError 4016 (0xFB0)`，iPhone 18 Pro Max 本次已连通、App 列表可读（iOS 27.0 / 24A8428），留给独立窗口覆装。两台均未安装。原生 Navidrome、真正私网切 4G 和冷门格式条件未变。
