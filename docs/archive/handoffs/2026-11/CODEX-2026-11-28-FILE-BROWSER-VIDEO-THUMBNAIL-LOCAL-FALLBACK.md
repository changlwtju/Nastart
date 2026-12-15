# 2026-11-28 文件列表视频缩略图本地生成

Muse 用有效 File Station 会话两轮确认 `photo/Private/video/` 的 9 个 MP4 对 `SYNO.FileStation.Thumb` 返回 HTTP 404、`text/html`，同会话 JPG 正常。本批以此为基线。 [Muse 输入](../../../handoffs/MUSE-TO-CODEX-FILE-BROWSER-VIDEO-THUMBNAIL-LOCAL-FALLBACK-2026-11-28.md)

## 实现

- `AppDataStore.loadFileThumbnail` 只给视频注册生成闭包。地址取当前认证会话的 `DSMSession.fileStationOpenURL(path:)`，即播放器使用的 `SYNO.FileStation.Download` 构造入口。`AuthenticatedMediaStreamProxy.registerOriginalStream` 沿用现有 Range 和自签名证书处理。 [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)
- `FileVideoThumbnail` 在后台并行等待抽帧或 10 秒计时，从打开代理到生成都计入预算。用 `AVURLAsset` 和 `AVAssetImageGenerator` 按需读取，取约 1 秒处的一帧，时长不超过 1 秒取中点。应用视频方向，最长边为 108 像素。完成或取消时释放临时代理；到期取消资产加载及生成。 [FileThumbnailCache.swift](../../../../ios/Nastart/Nastart/Core/Stores/FileThumbnailCache.swift)
- `FileThumbnailCache` 仅在 DSM 返回 `nil` 后执行生成闭包。结果沿用源、账号、路径、修改时间、大小组成的键与原有 PNG 存储。同文件同会话共享请求，全局同时最多 3 个；生成失败按原 60 秒冷却留通用图标。图片继续只用 DSM Thumb。 [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)

## 离线验证

- 本轮源码基于 `aa35948e` 加工作区已有修改。Xcode 27.2 工具链直接编译完整 App 源码并链接 arm64 iOS Simulator Debug 动态库，Mach-O 的最低版本为 iOS 16.0。4 个 iOS XCTest 源文件通过类型检查。16:52 构建产物 `ios-build/Nastart.debug.dylib` 的 SHA-256 为 `bfdf4f1a954d6241a857b4d94a6a97addda43578eb794d0f566057934ee288d1`。标准 workspace 构建未进入源码编译，项目依赖解析另报默认 `SourcePackages` 无写权限。
- Mac XCTest 共 26 项，23 项通过，3 项未通过。其中 Thumb、缓存、下载 URL 和相关回归 22/22 通过。新增四项覆盖 404 响应夹具触发、并发去重和磁盘重读、生成失败冷却、DSM 优先及超时取消。
- 原生 AVFoundation 夹具 1/4 通过。音频和无效文件均返回空并释放流；普通 H.264 MP4、短片及带稀疏填充的 520 MiB MP4 在本会话未能抽帧。独立 AVFoundation 探针对 H.264、Motion JPEG、未压缩 RGB 和 ProRes 均能读取时长，解码返回 `AVFoundation -11821`，底层 `VideoToolbox -12911`。FFmpeg 在本机能解码三份 MP4。
- 当前会话 CoreSimulatorService 连接被拒，且本机回环 TCP 绑定被拒。App 模拟器运行、真实 NAS 样本、远程大文件的实际传输量及界面帧时间均未验证。未请求设备窗口，覆盖安装 0 台，目标 iPhone 13 的实装哈希及测试时点待 Muse 现场记录。
- 本机证据在 `/tmp/nastart-video-thumbnail.a4doqZ`。`tests.log` 保存全部 26 项结果，`av-diagnose.log` 保存独立探针原文，`workspace.log` 和 `simctl-26.log` 保存本轮构建、模拟器阻塞。

## Muse 真机验收

1. 在 `/Users/lagransun/workspace/Nastart` 按当前源码签名构建。按项目规则 fresh 核对 iPhone 13 和安装身份，保存必要现场后保留数据覆盖，记录源码版本及 dirty、构建配置与时间、包位置、主程序 SHA-256、安装回执和默认启动。设备标识、凭据和会话信息留本机。
2. 到「设备 → 文件 → photo/Private/video」，记录 Thumb 仍为 404 的一个 MP4 是否出现真实画面帧。同窗拍图并对照一个正常 JPG。选择一个大于 500 MB 且支持 Range 的视频，记录首图前的实际 Range 请求与传输量。
3. 返回后重进目录核对即时出图，再冷启动重进核磁盘缓存。对照同一次生成的原流代理日志，确认复开无新抽帧请求；复开时文件大小和修改时间应一致。
4. 在同一目录实际上下滚动并保存可见位移和帧时间。让一个未缓存视频遇到受控的连接失败，核通用图标、无弹窗以及列表可继续滚动。若失败，回传脱敏样本、画面、Thumb 与 Download 的 HTTP 状态、Range、耗时、证书路线及 AVFoundation 错误。按手册恢复原网络并停止采集。
