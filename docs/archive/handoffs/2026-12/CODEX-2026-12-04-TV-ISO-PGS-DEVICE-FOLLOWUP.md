# Apple TV 真片暂停 PGS、定位与音轨接续

## 真机回执

2026-12-04，Apple TV 4K 第三代，tvOS 27.2（24K122），`main@9f6f095c` 加完整工作树，arm64 Debug。签名 ZIP SHA-256 `496cd942117318d22dc4ae0c7fa7b49274245b9a2047290fc51414a26925610b`，主程序 SHA-256 `dbbfdc455bff6996ba73ffd11d1f6bff66f7779fa2c38a9146ae91ef94de2113`。已保数据覆装并恢复普通启动。

- Jellyfin《变形金刚3》ISO 保持 `ksPlayer + directPlay + localRangeProxy`、约 `2:34:22`、`0:01 → 0:16` 和 Menu 返回。射电天文台外景显示 `2:11–2:12` 时，首条 zho 已上屏后暂停。关闭成功，关闭后切回 zho、eng 切回 zho 共两轮勾选更新而字幕缺席。起始、关闭、重开三张图中央非字幕区像素一致。eng 与切回 zho 的中央画面一致，两组对应不同画面。原回执只有界面秒数与像素锚点，准确 PTS、回读、解码和呈现仍需取证。
- `--offline-ui library` hosted XCTest 在 `2.000 s` 的两轨开关与重绘、`3.750 s` 无旧位图通过。随后从 `5.359 s` 发起 `+15`，底层 seek 返回 0，实际时钟停在 `5.406 s`。同窗有硬解报错，需按解码配置分别测首个输出帧和时钟。
- 夹具首个新轨 PCM 在恢复后 53.3 ms、选择后 80.0 ms 出队。真片暂停切英轨的选中标记约 2.59／11.35 秒，播放中切回 AC3 一轮 12 秒未勾选，另一轮约 1.17 秒。一次恢复后时钟停住，另一次正常推进。真实音频内容、HDMI 或扬声器端到端输出待验。

两条 WebDAV 与文件夹遥控用例沿用已通过记录。[上轮交接](CODEX-2026-12-04-TV-WALL-FOCUS-AND-ISO-PLAYBACK.md)

## 离线诊断与候选

使用现有 `paused-pgs.m2ts`（容器起点 `1.400 s`），同一个 hosted XCTest 分别请求默认硬解与强制软解，强制软解限测试本身。模拟器的默认配置记录 `ffmpegVideoToolboxEligible`，本窗视频帧记录 `hwFrames=false`。两组都须检查 +15 时钟及首个目标预览输出，不能借配置推断 Apple TV 上实际硬解情况。

| 实验 | 暂停 +15 时钟 | 首个目标预览帧 |
| --- | --- | --- |
| 基线，允许硬解 | `5.323 → 5.344 s`，底层返回 0 | 无 |
| 基线，强制软解 | `5.344 → 20.344 s` | 无。定位后的首批视频包没有关键帧，直到 EOF 未产出目标视频 |
| 提前回读，旧音频时钟仍可写入 | 两种配置均退回约 `5.33–5.37 s` | 两种配置均已提交目标预览。日志同时记录旧音频回调在 demux 成功后写回约 `5.3 s` |
| 提前回读及音频时钟检查，允许硬解 | `5.344 → 20.344 s`，26.8 ms 首次读到目标时钟 | 52.3 ms 提交，归一化 PTS `20.339 s` |
| 提前回读及音频时钟检查，强制软解 | `5.355 → 20.355 s`，26.8 ms 首次读到目标时钟 | 52.2 ms 提交，归一化 PTS `20.339 s` |

显式的 tvOS 暂停定位在时间戳 seek 路线上提前读最多 5 秒，再按原目标过滤音视频输出。以默认配置为例，目标 `20.344 s`，请求从 `15.344 s` 开始读，实际首个音频包 `15.136 s`（虚拟流字节 `218496`）、首个视频包 `15.339 s`（字节 `216576`），采样读至 `21.422 s`（字节 `299328`）。音频时钟只接受当前正在输出的回调，暂停和 seek 前一轮残留时间戳被丢弃。预览完成以渲染 API 接受帧为准。现有 Jellyfin 路由与播放态普通跳转路径保持原有逻辑。

暂停 PGS 复用同一暂停位置、同一轨已经在画面上显示过的位图。关闭立即清除，回到该轨不用重新定位。切到未显示过的轨还会回读显示集，但不提交新的视频预览。实际时间轴变动、恢复播放或调整字幕延迟会使此前的暂停位图失效。合成夹具的第一次切轨可见 `1.255 s` 位图、`3.255 s` 清除集和 `5.255 s` 后续位图。回到同一暂停位置已显示过的轨时无新 seek，托管视图采到对应色块。`3.750 s` 检查没有旧位图发布，恢复后下一活动区间正常呈现。

夹具的黑底固定。最终对照中各次 `2.000 s` 字幕操作的 `submittedVideoPTS` 均为 `1.405333 s` 原始时标。该段证据验证字幕查询点、暂停画面保持和覆盖层像素，目标视频首帧由后段 +15 的 `previewSubmitted` 单独核验。真片需用录屏同时对齐实际画面与引擎时标。

音轨合成片在 `3.750 s` 暂停切轨，默认配置选择至 seek 完成及选中状态约 2.1 ms，恢复后 36.5 ms 首个新轨 PCM 出队。播放中切回，菜单在 seek 确认时更新（13.8 ms），首个新轨 PCM 在选择后约 32.9 ms，时钟继续推进。真实 ISO 的长等待、是否卡在音频 flush 或原盘读取，以及实际 HDMI／扬声器输出仍待取证。

### 源码与证据

- `TVNASViews.swift` 接入同帧已呈现 PGS 的恢复以及暂停定位入口。`KSMEPlayer.swift`、`MEPlayerItem.swift` 与 `MetalPlayView.swift` 负责提前回读、隔离音频时钟回调、确认预览输出。两个真机通过的遥控用例继续沿用原结果。
- `TVUnifiedPlayback.swift`、`KSOptions.swift`、`Model.swift`、`MEPlayerItemTrack.swift` 及上述播放文件提供 Debug 调试事件。`TVClientTests.swift` 执行同一夹具的硬解允许及软件配置，对照时钟、预览、PGS 像素和 PCM。
- tvOS 27.2 模拟器最终 `NastartTVTests` 91 项通过，包含两种解码配置与原 Jellyfin ISO 路由单测。iOS 27.0 模拟器 `NastartTests` 884 项通过，设备端点及画中画 2 项按环境跳过。最终源码另复跑 iOS 原片代理、暂停预览和 PGS 4 项，均通过。项目文档链接与差异检查通过。
- `/tmp/nastart-tv-disc-20261204.RZFJsh` 保存 `baseline.log`、`candidate.log`、`fenced.log`、`final-tv.xcresult`、`full-ios.xcresult` 与 `final-ios-focused.xcresult`。源代码增量 `tv-iso-followup-source.patch` 可应用到本轮开工时完整工作树，SHA-256 `b0b2abecb8812d43391ebf243d71f2ff8e70e047721f92e5d5075b7580322ec4`。

## 调试日志与 Muse 复验

1. 从 `/Users/lagransun/workspace/Nastart` 完整工作树构建并签名 tvOS arm64 Debug。核对现场 Apple TV、源码、包哈希与主程序哈希，保留数据覆盖安装。继续沿用两条 WebDAV／文件夹遥控通过记录。
2. 在测试宿主启动加 `--offline-ui library`，分别执行 `TVPausedPGSPlaybackTests/testRealPGSRedrawsPausedSurfaceAndNewAudioWaitsForResume` 和 `testSoftwareDecodePausedPGSAndSeek`。保留 `TVSeek`、`PGS fixture`、解码器日志与截图。核对 `2.000 s` 的开关和双向切轨、`3.750 s` 空档、恢复后 PGS、+15 的目标时钟与首个预览帧。记录是否实际进入硬解、原始 PTS 与实际画面；两种模式各保留证据。
3. 真片普通入口加 `--tv-seek-trace`。用授权 Jellyfin ISO 找到首条 zho 正在呈现的天文台外景，暂停后用同帧截图与 `subtitleSelected` 的时钟及 `submittedVideoPTS` 定锚。复做关闭→zho 和 eng→zho。先记目标、`seekRequested` 的代次，用 `demuxSeek` 的 `generation` 转到原生 `id`，该 ID 下保存 `firstPacket`／`readWindow` 的 PTS 和虚拟字节范围、`subtitlePacket`、`subtitleEnqueued`、`subtitlePrerollReady`。对齐 `subtitleQuery` 的调整后时间和位图区间，再记截图或 HDMI 录屏中的首次呈现。命中 `pausedBitmapReused` 的轮次记录同一暂停锚点及首次呈现。至少保留一次新轨回读样本。核对 ISO 路由、约 `2:34:22`、`0:01 → 0:16` 和 Menu 退出。
4. 音轨在暂停和播放各切一次。用同一单调时钟记录 `audioSelected`、`demuxSeek`、`audioFlushStarted/Completed`、`seekCompleted` 的菜单选中状态、`playIntent`、`firstPCMDequeued` 及随后的时钟进展。用带音频的 HDMI 采集或可辨识的实际声音另记端到端时刻和轨道内容。回传失败阶段、设备和包身份、脱敏日志及截图。结束恢复默认启动。
