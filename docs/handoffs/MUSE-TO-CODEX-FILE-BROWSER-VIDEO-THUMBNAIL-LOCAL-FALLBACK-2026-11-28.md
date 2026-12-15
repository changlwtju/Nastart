# 交接：视频缩略图 App 端本地生成兜底（DSM 404 时）

**背景**：文件浏览器中视频无缩略图。Muse 已定性：App 请求正确，DSM 对 `photo/Private/video/` 内 9 个 MP4 全部返回 HTTP 404（`SYNO.FileStation.Thumb`，mime=text/html），即 DSM 未给这些视频生成缩略图。DSM 侧生成（Synology Photos 媒体索引）是正路；本交接是 App 端兜底：DSM 无图时，客户端自己从视频抽一帧当缩略图。

**前置结论（Muse 已验证，不用复查）**：
- App 请求正确：`DSMClient.fileThumbnail`（`SYNO.FileStation.Thumb` v2，`size=small`）+ 统一编码点 `formEncodedQuery()`（`+`→`%2B`）均正常；同会话 JPG 缩略图目视正常。
- 9 个 MP4 全部 404，两轮一致；App 的 fallback（无图时显示通用图标）行为正确，只是无图可显。

## 任务

当 DSM 缩略图请求对视频返回空（404 / 非图片 / 空数据）时，客户端用 AVFoundation 从视频流抽一帧生成缩略图并显示，复用现有 `FileThumbnailCache` 做持久化缓存。

## 现有代码（直接复用，不另起炉灶）

- 入口：`ios/Nastart/Nastart/Core/Stores/AppStateStores.swift`，`loadFileThumbnail(_:sourceID:)`（约 1778 行）。仅对 `item.kind == .image || .video` 调用；内部以 `FileThumbnailKey(endpoint:account:path:modifiedAt:sizeBytes:)` 调 `FileThumbnailCache.shared.image(for:sessionID:fetch:)`，其中 `fetch` 闭包调 `dataSource.client.fileThumbnail(session:path:videoBytesForDiagnostics:)`。
- DSM 请求：`ios/Nastart/Nastart/Core/Stores/DSMClient.swift`，`fileThumbnail(session:path:size:videoBytesForDiagnostics:)`（约 1175 行）。`SYNO.FileStation.Thumb` v2，`timeout: 4`，`retryTransient: false`；非 2xx / 空数据 / >2MB / 非图片 mime 一律返回 `nil`。
- 缓存：`ios/Nastart/Nastart/Core/Stores/FileThumbnailCache.swift`（156 行）。`image(for:sessionID:fetch:)`：内存 + 磁盘（`.png`）两级缓存；`fetch` 返回 nil 时记 `failedUntil`（60 秒内不再请求）；同一 key 最多 3 个并发请求，超出的排队等。
- AVFoundation 已在用：`AudioTrackMetadata.swift:74` 与 `LaunchpadView.swift:374` 已用 `AVURLAsset(url:options:)` 读媒体元数据；`AVAssetImageGenerator` 尚未使用。

## 实现要求

1. **触发点**：仅在 DSM 请求返回 `nil` 且 `item.kind == .video` 时走本地生成；图片仍只走 DSM（图片 DSM 侧正常，不做本地生成）。
2. **取帧方式**：用 `AVURLAsset` + `AVAssetImageGenerator`，取视频约 1 秒处一帧（若视频短于 1 秒则取中间帧）。视频地址用播放器给同一文件用的流地址/下载地址（DSM File Station 下载地址，与播放同一路，不要另拼一套 URL；注意自签名证书场景与播放器一致处理）。
3. **异步与性能**：
   - 生成必须在后台线程做，不得阻塞主线程与列表滚动；失败（超时、无视频轨、解码失败）时静默回落到通用图标，不弹任何提示。
   - 单次生成设超时（建议 10 秒）；同一文件正在生成时不重复发起（复用 `FileThumbnailCache` 的 in-flight 去重机制，不要另写一套并发控制）。
   - 大视频（>500MB）也要能出图：只取首帧附近数据，不下载整个文件；`AVAssetImageGenerator` 本身按需拉流，不要先把整个文件下下来。
4. **缓存**：生成的图存入同一 `FileThumbnailCache`（同一 `FileThumbnailKey`，磁盘 `.png`），与 DSM 图同等对待；文件 `modifiedAt`/`sizeBytes` 变化时 key 变化，旧图自然失效。
5. **不改动**：不改 DSM 请求本身（`fileThumbnail`、编码、超时、重试策略均不动）；不改 `failedUntil` 的 60 秒冷却语义（本地生成失败也按同一冷却处理，避免反复生成拖垮列表）；不改图片路径。

## 自验（交回前必须自己跑过）

- 准备：用 `photo/Private/video/` 内任一 MP4（如 127MB 的 `RPReplay_Final1682564730.MP4`）验证——该文件 DSM 返回 404，是本任务的目标场景。
- 断言：
  1. 文件浏览器中该视频出现真实缩略图（视频画面帧），不再是通用图标。
  2. 第二次打开同一文件夹时缩略图立即出现（命中磁盘缓存，不重新生成）。
  3. 普通图片缩略图不受影响（仍走 DSM，正常显示）。
  4. 滚动列表时不卡顿；生成失败（如断网）时不崩溃、不弹框，只显示通用图标。
  5. 单元/XCTest：至少覆盖“DSM nil → 本地生成被调用”“生成失败 → 返回 nil 且不抛异常”“缓存命中 → 不重复生成”三项。
- 交回：实现文件列表、改动点、测试结果（通过项数/总项数）、真机或模拟器验证记录。说明生成所用的视频地址来源（与播放器同一路）与超时值。

## 不做

- 不做 DSM 侧索引修复（那是 DSM 设置问题，不在 App 代码内）。
- 不做批量预生成/后台全量扫描（只在用户浏览到该行时按需生成）。
- 不改缩略图尺寸档位（仍用现有 `size=small` 的显示尺寸）。
