# Apple TV 真机复验：连接详情布局、401 海报墙焦点与 Jellyfin ISO 实播诊断（2026-12-04）

## 1. 设备与安装包身份核对（现场确认）

- **目标设备**：`Appletv`（`AppleTV14,1`，Apple TV 4K 3rd gen），`tvOS 27.2`（`24K122`）
- **设备标识**：UDID `00008110-000235903E99801E` / CoreDevice Identifier `0319BAB6-B9CB-5FD8-B89E-993FEFEF9350`（`connected` / `paired` / `localNetwork`）
- **源码与签名构建**：
  - `/Users/lagransun/workspace/Nastart` 当前完整工作树（`HEAD 9f6f095ceeb536ad1a2071d2000c45e148f57093` + 已有本地修正），`Debug` (`generic/platform=tvOS`)
  - 签名与嵌入库核验：`codesign --verify --deep --strict` 通过；`python3 scripts/check_tvos_embedded_libraries.py` 返回 `Embedded non-system @rpath libraries are present.`
  - **二进制 SHA-256**：
    - `NastartTV`：`b2c700698426be515a827bd97ddb70dba6da0794f63fb1f5de7febc7f063d6da`
    - `NastartTV.debug.dylib`：`f39b5de4a8e01c78c75e5138de206ed48176230bb17f9aa007c9dfe696ac1ed6`
    - `Frameworks/UDFRead.framework/UDFRead`：`7db409e256ec6bd5851b2c3c3cc348a4226c80b940cdaf5b10723367cf64fdf8`
- **保数据安装与收尾**：
  - 先备份 `before-appletv.plist` 与 `Caches` 至 `/Users/lagransun/DebugEvidence/20261204-tv-verify-and-iso/`，终止旧进程 PID `7507` 后通过 `xcrun devicectl device install app` 覆盖安装，前后非诊断偏好 `18 -> 18`（`diff=set()`, `changed=[]`）。
  - 全部测试结束后还原 `tvos/NastartTV/UITests/TVLaunchTests.swift`（`SHA-256` `59942d7b92247108b2aaee633314f1c31887ccbe48e63ea9034389a4347d237d`），核对 `18 -> 18` 非诊断偏好无变化（`playback.localResume.v1` 除外），普通启动 `com.changliwen.nastart.tv` 至 PID `7687`。

## 2. Apple TV 实屏回归与 UI 发现

1. **连接删除与关联库回归 — 通过**：
   - `testOfflineDeletedConnectionDisappearsFromAddFolder`：**通过**（`33.435s`，0 failures）。
   - `testOfflineDeletingLinkedConnectionConfirmsScopeAndKeepsOtherLibrary`：**通过**（`23.622s`，0 failures）。
2. **「连接管理 -> 我的 WebDAV」详情页全宽布局复验 — 通过**：
   - 对应此前用户反馈的窄竖条压缩弹窗截图，实屏复测（`glassDeck` 暗色，`connection-removal-linked`）确认：`viewport=(0, 0, 1920, 1080)`，`network.connection.edit` 宽 **`1487.0 pt`**（高 `121.5 pt`），`network.connection.addFolder` 宽 **`1436.0 pt`**，右上角 `network.connection.done`（「完成」）为 `(1654.0, 84.0, 56.0, 56.0)`，向上按可聚焦「完成」且 `.menu` 返回连接列表无压缩/重叠。
3. **两项实屏发现的 UI / 用例缺陷（待交 Codex 修补）**：
   - **`wall-webdav-recovery` 顶部 401 提示初始被 `LazyVStack` 延迟**：实屏运行 `testOfflineWebDAV401OpensOnlyTheAffectedLibraryConnection` 在进入海报墙后首次查询 `network.library.error` 失败（`8.732s`）；随后实测按一下 `.up` 聚焦 `network.category.movies` 时，`network.library.error` 立即出现（`"服务器未接受 WebDAV 账号或密码（HTTP 401）..."`）。原因为 [LibraryPosterWall.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryPosterWall.swift#L78-L82) 外层使用 `LazyVStack` 且 `.task` 将焦点直接设到海报卡片 `focusedPoster`，导致 `tvOS 27.2` 真机初始未实例化顶部 `header` / 401 提示区。
   - **文件夹编辑器遥控下移取消路径过时**：`testOfflineFolderEditorRemoteSaveCancelAndReturnToBrowse` 在 `TVLaunchTests.swift:253` 从底部 `network.folderEdit.save` 按 `.down` 查找已移至页面顶栏的 `network.folderEdit.cancel`，真机按预期超时（`12.321s`）。

## 3. Jellyfin 入口 ISO 实播复验与根因诊断

- **前序容器日志回溯（2026-12-03 18:35–20:16 `before-appletv.plist`）**：
  - 记录显示昨晚用户在 Jellyfin（`http` 内网 `8096`）播放 `29,256,185,856` 字节（`/BDMV/STREAM/00000.m2ts`，`indexFormat=udf`）时命中 `ksPlayer + directPlay + localRangeProxy`；另在 `18:37:58` / `18:38:11` 记录过两次 `routeKind=serverHLS, decodeEngine=systemAVPlayer, playMethod=serverTranscode` 回退。
- **今日真机实播采集（`变形金刚3：月黑之时`，`31.1 GB .iso`，Jellyfin `封装=TS` / `154 分钟`）**：
  - 详情页实见 `Transformers：Dark.Of.The.Moon.2011...MiniBD1080P-CMCT.iso`、`封装、TS`、`31.1 GB`。
  - 起播日志确认 `ISOPlaybackAdapter.prepare` 耗时 `899ms`（`udf` 选中 `/BDMV/STREAM/00000.m2ts`，`virtualBytes=31091767296`），进入 `ksPlayer + directPlay + localRangeProxy`。
  - UI 时钟与快进：在有 Jellyfin `RunTimeTicks`（`154 分钟`）时显示 `0:01 / -2:34:21`，按 `前进15秒` 从 `0:08` 跳至 `0:23`（`+15s`）；音轨与字幕面板可打开并在 UI 状态切换（`音轨 2 -> 音轨 1`、`关闭字幕 -> eng`）。
- **结合源码定位的四处 ISO 兼容与响应延迟根因（待交 Codex 修补）**：
  1. **`ISOHTTPRangeReader.read(offset:length:)` 逐字节异步读取瓶颈**（[ISOPlaybackAdapter.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/ISOPlaybackAdapter.swift#L190-L198)）：对每个 512 KB Range 分块使用 `for try await byte in bytes` 逐字节拼接（每块约 524,288 次异步迭代），在 FFmpeg `avformat_find_stream_info` 尾端估算时长、+15s 二分 `av_seek_frame`、切音轨同步 seek（`selectAudioTrackForSeek`）及 PGS 位图字幕切轨重解码（`seekToAbsolute`）时会显著拉高 CPU 与切换延迟，而 UI 勾选标签会先于实际音频/字幕重同步变更为“已选择”。
  2. **Jellyfin ISO 识别与静默回退 HLS 缺陷**（[TVJellyfinClient.swift](../../../../tvos/NastartTV/Sources/TVJellyfinClient.swift#L331-L339)、[TVUnifiedPlayback.swift](../../../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift#L113-L126)）：`TVJellyfinClient.route` 仅匹配 `container == "iso"` 而未检查 `Path` `.iso` 后缀并强解包 `source.Container!`；一旦遇到无 `Container="iso"` 且不在 `originalContainers` 的 ISO，或 `ISOPlaybackAdapter.prepare` 抛错，`TVUnifiedPlayback` 第 121 行直接静默回退到 `serverHLS` 转码（常见表现即为总时长为 `0`、不可快进、切音/字幕重开转码无响应或极慢）。`Emby`/`Plex` 适配器也尚未接入 `.iso`。
  3. **缺少 `.vob`（DVD ISO）与蓝光 `.mpls` 时长兜底**（[PlaybackKSOptionsPolicy.swift](../../../../ios/Nastart/Nastart/Playback/Core/PlaybackKSOptionsPolicy.swift#L19-L35)、[NastartUDF.c](../../../../ios/Nastart/Packages/UDFRead/Sources/UDFRead/NastartUDF.c)）：`PlaybackKSOptionsPolicy` 未将 DVD `vob` 纳入 `ffmpegInputFormatName`（`mpeg`）与时长/seekable 参数；当上游无 `RunTimeTicks`（或本地网盘首播 `.iso`）且 FFmpeg PTS 估算失败时，尚无 `.mpls` 播放列表时长兜底，导致展示 `-0:00`。
  4. **tvOS 字幕切轨缺少暂停位图失效清理**（[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift#L2116-L2146)）：与 iOS `GreenfieldKSPlayerRenderer.swift` 相比，缺少 `invalidatePausedImageSubtitle()` 及切换/seek 过程中的明确等待状态关联。

## 4. 私有证据位置

- `/Users/lagransun/DebugEvidence/20261204-tv-verify-and-iso/`：`before-appletv.plist`、`after-install-appletv.plist`、`after-probe7-appletv.plist`、`after-probe8-appletv.plist`、`post-test-appletv.plist`、`xcodebuild-tv-build.log`、`xcodebuild-tv-offline-ui.log`、`xcodebuild-tv-probe2.log`、`xcodebuild-tv-probe7.log`、`xcodebuild-tv-probe9.log`、`xcodebuild-tv-probe11.log`、`TVLaunchTests.swift.orig`。

## 5. 可直接转交 Codex 的代码修正指令

```text
请阅读根 AGENTS.md、PROGRESS.md、docs/handoffs/CURRENT-PLAYBACK-HANDOFF.md 与 docs/archive/handoffs/2026-12/GEMINI-2026-12-04-TV-CONNECTION-LAYOUT-AND-ISO-DIAGNOSIS.md。在保留当前 /Users/lagransun/workspace/Nastart 已有全部未提交改动的基础上，完成以下两批精准代码修正与离线/模拟器测试（不要占用真机）：
1. 修复 Apple TV 真机复现的 UI/测试问题：
   - 在 LibraryPosterWall.swift 中将 tvOS 海报墙外层 LazyVStack 改为 VStack（保留内部 MediaPosterGrid 的 LazyVGrid），或确保顶部标题栏与 NetworkLibraryWallStatus（HTTP 401 提示与「更新 WebDAV 凭证」按钮）在 focusedPoster 聚焦海报时仍留在初始视图与辅助功能树中，保证 testOfflineWebDAV401OpensOnlyTheAffectedLibraryConnection 真机与模拟器一致通过。
   - 修复 TVLaunchTests.swift 的 testOfflineFolderEditorRemoteSaveCancelAndReturnToBrowse（取消按钮已移至页面顶栏，更新焦点导航方向验证，不再从底部保存按钮向下移动）。
2. 优化 ISO 播放时长识别、快进与音轨/字幕切换响应（对应用户反馈的 Jellyfin/ISO 兼容与卡慢问题）：
   - 在 ISOPlaybackAdapter.swift 将 ISOHTTPRangeReader.read(offset:length:) 从 for try await byte in bytes 逐字节拼接改为整块 Range 响应（session.data(for:) 并严格校验 206 状态、Content-Range 与长度），大幅降低 FFmpeg seek、selectAudioTrackForSeek 与 PGS 位图切轨解码的代理耗时。
   - 在 TVJellyfinClient.swift 与 TVUnifiedPlayback.swift 安全识别 Path 为 .iso 的片源（去除 Container! 强解包），修正回退分支与参数，避免本可直接挂载 ISO 代理的影片误落入无时长/不可快进的 HLS 转码；并补充 DVD .vob 在 PlaybackKSOptionsPolicy.swift 中的格式与 seekable/PTS 时长策略。
   - 在 TVNASViews.swift 的 TVKSPlaybackControls 补齐与 iOS 对齐的暂停位图字幕失效清理，并梳理切音/切字幕在 seekToAbsolute 完成前的状态反馈。
请补充对应隔离单测与模拟器回归后提交修改清单和验证结果，供 Antigravity 随后上 Apple TV 真机复验。
```
