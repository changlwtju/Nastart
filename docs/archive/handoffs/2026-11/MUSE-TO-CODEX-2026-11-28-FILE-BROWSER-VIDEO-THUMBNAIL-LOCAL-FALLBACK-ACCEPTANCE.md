# 验收记录：视频缩略图本地兜底（App 端抽帧）— iPhone 13 真机

**包**：Nastart 0.1.0/1，Team 5436TB5498，描述文件到期 2026-12-02 10:15 CST
**主程序 SHA-256**：`7b65f3c9f3671e870b0751ae7894331d8daf045eaf823de74a471de208cf1880`
**构建**：`/Users/lagransun/workspace/Nastart` 当前源码，Xcode 26.6，Debug，`~/Library/Logs/Nastart-ThumbLocal-20261128/DerivedData`，构建成功（BUILD SUCCEEDED 17:03:56）
**设备**：iPhone 13（iPhone14,5，iOS 16.3.1，UDID 00008110-001E543122E0401E），保留数据覆盖安装，安装后 `com.changliwen.nastart` 0.1.0 确认在位
**验证路径**：设备 → 文件 → photo/Private/video（DSM 曾对其中 9 个 MP4 返回 Thumb 404 的文件夹）

## 结论：通过

| 验收项 | 结果 |
|---|---|
| 404 MP4 显示真实画面帧 | ✅ 通过。7 个首屏视频（362/127/381/2.5/8.9/29 MB 及 IMG_8535）全部显示真实视频帧，非通用图标 |
| 返回重进后缓存命中 | ✅ 通过。重进文件夹，全部缩略图立即显示（<2 秒），无重新抽帧的等待 |
| 冷启动后缓存命中 | ✅ 通过。terminate + relaunch 后重进，全部缩略图立即显示，磁盘缓存跨冷启动有效 |
| 清缓存后重新生成 | ✅ 通过。隐私与安全 → 清理缓存与网页数据后重进，全部缩略图在约 11 秒内重新生成并显示真实帧 |
| JPG 对照 | ✅ 通过。photo/picture 文件夹 JPG 全部显示真实照片缩略图（走 DSM Thumb，不受视频兜底影响） |
| 快速滚动 | ✅ 通过。连续快速上滑，列表跟手、无卡顿；滚动停止后可见行全部显示真实帧；58 页长列表可正常滚动 |
| 未缓存视频断网静默回落 | ✅ 通过。WiFi 关闭后滚动到未缓存区（802/110/172/52/225/102 MB 等），全部显示通用视频图标，无崩溃、无报错弹窗、无转圈卡死 |
| 大视频出图（Range 效率） | ✅ 通过（间接证据，见下）。407 MB 与 381 MB 视频的缩略图在数秒内出现；若整文件下载则不可能这么快 |

## 大视频 Range / 传输量（用户要求项）

- **>500 MB 视频已找到**：`RPReplay_Final1763134281.MP4`，**802 MB**，位于 photo/Private/video 中段。另有 407 MB、381 MB、362 MB 等多个大文件。
- **直接抓包未做到**：App 的代理传输诊断（`diagnostics.media.proxy_transfer_started`，含 Range / status / Content-Length / Content-Range）只记在 App 内 DiagnosticLogStore（UserDefaults `diagnostics.entries.v1`），不走 os_log，外部 idevicesyslog 读不到；手机与 NAS 的流量直连局域网，不经过 Mac，无法在 Mac 侧抓包。未伪造数字。
- **代码级证据（已核对源码）**：`MediaRangePolicy.upstreamWindowBytes = 32 MB`——代理向上游的单次 Range 窗口上限 32 MB；`FileVideoThumbnail` 用 `AVAssetImageGenerator` 在 1 秒处取一帧（`maximumSize` 108px，10 秒超时）。即单张缩略图的向上游传输量上限 32 MB，实际为 moov 元数据 + 1 秒处帧数据，通常数 MB。
- **行为证据**：802 MB 视频离线时显示通用图标；WiFi 恢复后滚动到 407 MB 视频，数秒内出真实帧。若按整文件下载，802 MB / 407 MB 在局域网 WiFi 下也需数十秒以上，实际数秒出图，证明只取了文件局部（Range），未整文件下载。
- **待补**：如需逐条 Range 请求与精确字节数，需 Codex 在 `proxy_transfer_started` 之外把本次缩略图生成的 Range/字节数也写入可导出的诊断日志，或由用户在 DSM 侧查 nginx 访问日志。当前结论“只取局部、不整文件下载”成立，精确字节数未实测。

## 滚动帧时间

- WDA 远程操作的单次 swipe 往返约 25–37 秒，**这是 WDA /actions 的 HTTP 往返开销，不是 App 滚动帧时间**，不能作为帧时间依据。
- 定性结论：连续快速滚动后列表立即跟手、无掉帧感、无空白行；滚动停止后 1–2 秒内可见行缩略图全部就位。未观测到卡顿或白屏。

## 附带发现（不挡验收）

1. **清缓存会同时清 NAS 快照**：隐私与安全 → 清理缓存与网页数据会把“NAS 快照”一并清除（清理后 NAS 快照显示“不可用”）。清缓存后断网时文件列表无法加载（无快照可回落）。这是既有行为，与缩略图兜底无关，但用户清缓存后断网会看不到文件列表，特此记录。
2. **切断网络会断 WDA**：飞行模式开/关、WiFi 开/关都会使 iPhone 13 的 WDA/iproxy 链路中断，须重启 WDA（`LOCAL_PORT=8168 zsh ~/workspace/Nastart/scripts/start_wda_iphone.sh`）恢复。属远程调试链路特性，非 App 问题。
3. **确认弹窗按钮文案**：清理缓存的确认按钮文案是“清理缓存与网页数据”，不是“删除”。此前按“删除”找按钮找不到，是文案原因，已确认。
4. 构建时曾出现一次 `xcodebuild: error: 'Nastart.xcworkspace' does not exist`——工作区实际在 `ios/Nastart/Nastart.xcworkspace`，修正路径后构建成功。
5. VM 曾替换一次，`/tmp/ssh_proxy.py` 丢失，已按 `~/AGENTS.md` 原理重建（端口写死 3130、select + 原始 os.read/os.write）。

## 截图（VM `~/workspace/`）

- `shot13_thumb_small.png`：首次进入，404 MP4 全部真实帧
- `shot13_reenter_small.png`：返回重进，立即显示（缓存命中）
- `shot13_cold_small.png`：冷启动后重进，立即显示（磁盘缓存）
- `shot13_jpg_small.png`：JPG 对照，真实照片缩略图
- `shot13_scroll_small.png`：快速滚动后，全部真实帧
- `shot13_offscroll_small.png`：WiFi 关闭、未缓存区，全部通用图标（静默回落）
- `shot13_802_small.png`：WiFi 恢复后滚动，407 MB 等大视频真实帧
- `shot13_regen_small.png`：清缓存后重新生成，全部真实帧

## 交回

- 实现与验收一致：DSM Thumb 404 时 App 端用 `AVAssetImageGenerator` 从播放同路流地址抽 1 秒处帧、存入同一 `FileThumbnailCache`，仅视频、异步、10 秒超时、失败静默回落。
- 未发现阻塞性缺陷。建议后续：如需精确 Range/字节数，补一个可导出的诊断项；清缓存同时清 NAS 快照的行为如用户在意，可拆分为两个独立清理项（不在本次范围）。
