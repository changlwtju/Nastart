# AirPlay 音频杂音：真机候选预检与实声缺口

承接 [A/B 收口交接](GEMINI-2026-12-14-AIRPLAY-AUDIO-STATIC-DIAGNOSTICS-AND-AB.md)。2026-12-14 08:24（北京时间）从 `9f6f095c` 加当时完整工作树重建 iOS arm64 Debug。签名前重新比对 tracked 差异和 untracked 内容清单，均匹配。未改产品源码、端点、证书、系统音量或配对。

- 签名 ZIP：`644949c8f8a326462d21071132507e4f4ea97eca76d9102e817fde09d60a44c5`
- 签名主程序：`894920127af25eb94f74884dcca737bcac61119796217d55410def7776d4127f`。此构建没有单独的 Debug dylib。整包及 ZIP 内主程序复核通过，有效描述文件覆盖 iPhone 13 和 iPhone 18 Pro Max，期限 12 月 15 日 18:57:45（北京时间）。
- iPhone 13 / iOS 16.3.1 已通过既有 USB 配对验证；实际安装路径 UUID `D13AEC17…` 与上一轮安装回执相符，仍为先前的 `987889d1…`。iPhone 18 Pro Max 的当前开发连接显示 unavailable，没有核验现装或重配。原出现杂音的手机未确认，本轮未覆装，故无覆装前后偏好比对。
- MacBook Air 接收服务在监听，扬声器静音；未识别到独立采集麦克风，未启用接力麦克风，也没有开始录音或播放。接收服务存在不等于实声证据。

## 待验

本地 VLC、同样本 AVPlayer 与授权网络原始流三轮的 0–2 秒、稳定 30 秒及停播后切回均未采。无真机 AAC 指纹、播放代次、实际流规格和本轮会话日志；不判断修复/复现，也不对视频 PX-17 下结论。

原机与非静音近距录音窗口就绪后，核对候选仍对应当前产品输入、签名仍有效，再保数据覆装。三轮分别留基线、MacBook 录音及代次匹配的 `audio_session_operation` / `audio_output_snapshot` / `audio_vlc_output` / `audio_stream_decoded`；同一文件做两个引擎对照，不更改缓冲或采样率。结束停播并恢复原路由。视频继续分窗。
