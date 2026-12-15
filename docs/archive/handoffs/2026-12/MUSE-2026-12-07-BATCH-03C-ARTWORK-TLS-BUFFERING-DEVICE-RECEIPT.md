# 3C 补丁真机回执：转码封面、TLS 与缓冲暂停

2026-12-07 17:28–17:33（UTC+8）。基线见 [Gemini 交接](GEMINI-2026-12-07-BATCH-03C-ARTWORK-TLS-AND-BUFFERING-FIX.md)。不重做 [前次 3C](MUSE-2026-12-07-BATCH-03C-SEEK-DEVICE-RECEIPT.md) 已过定位、全曲库或 iPad 队列/输出。

- iPhone 13（iPhone14,5）iOS 16.3.1（20D67），USB UDID `00008110-001E543122E0401E`。main `9f6f095ceeb536ad1a2071d2000c45e148f57093` + 完整未提交工作树，编译前后校验一致。tracked diff SHA-256 `833391e4328c4094a8e653fb5e784fe147a63bfcfcc19aba7bce5915368070c2`，未跟踪清单 SHA-256 `083519b73414fcbd7a6617714efcefdb0598a69808b2970b274b8798b2e82151`。
- arm64 Debug 编译 17:28:52–17:29:47，未签主程序 SHA-256 `42593dd1a1e263caf03cb37235e547441e35b853bf678351480f2ac9c3b58d04`。校验 profile 覆盖该设备且未过期（UTC+8 12 月 8 日 10:12:36）。签名 ZIP `285ad4467adebf6fb3b3e27412ebd53f9cfe222e629a080616ea67b92cc84da8`，安装 IPA `aafc63823b7750281f5353455a5216892e2d4bc0d38262d9d78507e75aaa4213`，两包内签名主程序 `e0bff60946b4169bf247ea1021626966bd1991239ac14fc7b4eb2cc6161fb340`。安装 17:30:11 成功并确认安装路径更新，没有从设备独立读回二进制。构建归档在本机私有候选目录。
- 覆装后及收尾均无参数启动成功。44 个偏好键一致，完整文件不是字节相同，差异只有运行时的 `diagnostics.entries.v1`。默认 `transcodeMP3`、原连接与信任策略未改。17:33 小播放器「停止并关闭播放器」，终止自有采集，恢复普通启动。
- 《夜曲》320k：播放器大图、迷你条和 SpringBoard 锁屏样式媒体卡三处实屏有图。首次转码内嵌缺图，曲图 HTTP 404，专辑 URL 未生成；同曲同授权 `direct-embedded-prefix ext=flac` 呈现，重选同曲使用 `same-song-cache`。实际设备锁定时自动截图全黑/无标题，已恢复解锁，不能视为物理锁定后点亮的画面通过。证据只分享裁去通知的系统媒体卡。
- 《蓝色风暴》本窗首次起播：启动期日志最后报告 VLC enum=2，17:31:30 按暂停后 17:31:32/35 保持 00:00 且按钮为「播放」，点恢复后 17:31:40 到 00:03。本窗未清缓存，无法证明此前从未缓存；没有独立声学采样，未验实际扬声器。触控/设备日志不能用来推断毫秒级出声时刻。
- TLS：`dsmClient` → `pin_mismatch` `requestID=-`（origin-1）；《夜曲》`probe_succeeded` → HTTP 206 `requestID=62E77E8E`（origin-2），实际 MP3 44.1 kHz／双声道／320 kbps。脱敏主机相同而端口不同，可分开两类请求；失败端未带独立 ID，成功端未见 `probe_tls_decision`，不能作请求级完整关联或推断绕过。本窗 Wi-Fi 为 `routePrivate=no`，未切 4G；私网重选与蜂窝 TLS 继续待验。
- 17:29:02 Apple TV 与 iPhone 18 Pro Max 的现装 App 只读查询均报 `com.apple.dt.CoreDeviceError 4016 (0xFB0)`，未安装。Navidrome 原生会话无新可用证据，未用通用入口冒充原生；授权样本目录仍只有两个短 FLAC，真实冷门与长无损仍待。
