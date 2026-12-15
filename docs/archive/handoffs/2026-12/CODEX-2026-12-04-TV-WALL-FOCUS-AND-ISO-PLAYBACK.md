# Apple TV 海报墙焦点与 ISO 读取修正

2026-12-04，工作区 `/Users/lagransun/workspace/Nastart`，基线 `9f6f095c` 加开工时全部未提交修改。[真机诊断与原回执](GEMINI-2026-12-04-TV-CONNECTION-LAYOUT-AND-ISO-DIAGNOSIS.md)

## Apple TV 界面与遥控

- `LibraryPosterWall.swift` 在 tvOS 将标题和状态区固定在海报列表滚动区域之外。列表外层使用 `VStack`，海报格仍由 `LazyVGrid` 按需创建。只更换外层 `VStack` 的中间版本能在辅助功能树找到 401 提示，但初始海报焦点仍可能将其滚出屏幕。最终 `TVLaunchTests.swift` 先确认初始海报焦点，再检查 401 提示完整位于首屏且凭证按钮可点按，最后用遥控向上进入受影响的连接。
- 同一测试文件把文件夹编辑的取消路径改为从底部保存逐级向上，按下标题栏取消后再回到浏览。

## ISO 播放

- `ISOPlaybackAdapter.swift` 按 URLSession 数据分块填充单次 Range 响应。收取前核对 206、`Content-Range` 起止和总长、声明长度及编码，收取时按请求长度封顶，完成后核对实际字节数。忽略 Range 的 200 响应在收取正文前拒绝。`PlaybackNextCoreTests.swift` 使用回环 HTTP 验证 512 KiB 整块及错误响应。
- `TVModels.swift`、`TVJellyfinClient.swift` 与 `TVUnifiedPlayback.swift` 用所选版本的 `Path` 扩展名、容器和匹配的详情识别 ISO；为原盘构建 `stream.iso`。挂载失败会回收候选会话并显示错误。普通非 ISO 视频沿用兼容路线。
- `PlaybackKSOptionsPolicy.swift` 将 `.vob` 映射为 MPEG，ISO/本地范围路线允许 seek 与 PTS 时长估算。`TVNASViews.swift` 在 seek 时清除旧位图字幕，忽略过期定位结果。音轨或位图字幕需要重新定位时保留当前选中标记并显示切换提示，等当前定位结束再更新选择。`TVClientTests.swift` 覆盖这些策略与延迟完成、暂停意图。

本轮离线结果与真机复验分开记录。无 Jellyfin 时长且 PTS 仍不足的原盘、蓝光 MPLS 时长，以及真实画面、声音和 PGS 切换延迟需独立证据。iPad 双库凭据恢复及原封面验收此前已收尾。[iPad 回执与测试](GEMINI-2026-12-04-IPAD-WEBDAV-RECOVERY-AND-POSTER-TESTS.md)

## 离线证据

- `NetworkMediaTests` 428 项通过，含 392 项主套件、18 项 WebDAV HTTP 和 18 项传输，用本机 SMB 夹具与回环服务。
- `NastartTests` 884 项通过，设备端点和画中画 2 项按模拟器环境跳过。双库原封面、Range 完整块和拒绝异常响应、ISO 代理释放均通过。
- `NastartTVTests` 89 项通过，包含 Path-only ISO、匹配版本、挂载失败回收会话、DVD VOB 参数和过期 seek 回调。最终两条 `TVLaunchTests` 遥控路径在 tvOS 27.2 模拟器通过。
- 源码增量 `codex-source-only.patch` 和模拟器结果包 `tvos-pinned.xcresult`、`ios-final.xcresult` 位于 `/tmp/nastart-tv-iso-20261204.3XHseP`。已核对补丁可应用于包含开工前全部未提交修改的快照。SHA-256 为 `4761674d4322a0bd07f7e4e4ee6cac1123f5da7d6a15387614c4bcde94d48ec0`。

## 真机回执

Apple TV 4K 第三代，tvOS 27.2（24K122），`main@9f6f095c` 加本地改动，tvOS arm64 Debug。签名 ZIP SHA-256 `734be412fa796084f5e0f606cd5b85d73bdf84aa9b89058bdcd209c4735534d8`，主程序 SHA-256 `b30388db986ecacc20d779b9412ac99365cda98c797462e384de4150e671f2f2`。保数据覆装前后 19 项偏好一致，已恢复默认启动。

- `testOfflineWebDAV401OpensOnlyTheAffectedLibraryConnection` 与 `testOfflineFolderEditorRemoteSaveCancelAndReturnToBrowse` 均通过真机遥控复验。
- Jellyfin《变形金刚3》ISO 命中 `ksPlayer + directPlay + localRangeProxy`，显示约 `2:34:22`。前进 15 秒从 `0:01` 到 `0:16`，约 0.4 秒看到时钟跳转，Menu 返回详情。播放及暂停中音轨选中标记约 0.43–0.85 秒更新，首个新轨 PCM、实际出声、音轨内容及音频切换延迟待采集。DVD VOB 本轮无已授权样本，待验。
- 约 `2:12` 暂停，从字幕关闭向下两次选择首个 `zho`，约 0.83 秒看见勾选，时钟仍为 `2:12`，暂停画面未见中文。另一轮约 `2:10` 暂停后从 `eng` 切至 `zho`，恢复播放后在 `2:12` 捕获中文。两轮仅对齐至界面秒数，活动 cue、实际解码和首次呈现待离线定点诊断。

## 暂停 PGS 定向诊断

本次只使用模拟器和自生成的 24 秒 M2TS。`paused-pgs.m2ts` 有两条 H.264 背景之上的 PGS 轨（左黄、右红）和两条 AC-3 单音轨（440 Hz、880 Hz）。源时钟减去 `1.400 s` 容器起点后，两个显示区间约为 `[1.255, 3.255)`、`[5.255, 7.255)`。暂停点选 `2.000 s`，无 cue 对照为 `3.750 s`。夹具 SHA-256 `af3cc721a48bbab0ccff7b0270eaa00464706e3204e4b148b82ec8451df95d21`。生成脚本仅使用合成视频、音频和 PGS 数据。

1. 旧代码在 `2.000 s` 返回定位成功，但两轨都只解出了 `3.255 s` 的清除集和 `5.255 s` 的后续位图，漏掉应显示的 `1.255 s` 位图。单独补暂停覆盖层查询，定点仍不出图。此窗属于活动 cue 的显示集未进入解码队列。
2. 提前读到 `1.255 s` 显示集后，位图可能在定位完成前就入队。定位期间字幕模型会暂停查询，暂停后也没有播放进度回调。候选在 seek 完成或该次重读完成时查询已入队的位图，后续解码到达时也能刷新。首个呈现以实际托管播放器视图首次采到对应色块计，不以字幕模型变化或勾选代替。
3. `3.750 s` 对照会读到前一位图、清除集和未来位图。候选在读过目标时间前保持屏蔽，测试监听发布并检查画面，自始至终没有前一位图闪现。重读范围限于暂停切换 PGS 的路径，seek 目标及暂停意图保持。不同片源的长 cue 与复用顺序仍需实样验证。

模拟器时间以每次选择为 `0 ms`，同一单调时钟记录。`final-tv.log` 中保留逐条 PTS 和时间。首次可见像素是采样上界，数值仅属于本合成夹具。

| 情景 | 选择 | seek 完成 | 当前 cue 解码 | 首次呈现 |
| --- | ---: | ---: | ---: | ---: |
| `2.000 s`，关闭 → 左黄 | 0 ms | 44.0 ms | 12.2 ms | 80.6 ms |
| `2.000 s`，左黄 → 右红 | 0 ms | 13.3 ms | 2.4 ms | 51.7 ms |
| `2.000 s`，关闭字幕 | 0 ms | 无 seek | 无解码 | 10.7 ms 采到清空 |

音轨在 `3.750 s` 暂停切为轨 2，选择至 seek 完成 `1.8 ms`，暂停期间未消费新轨 PCM。恢复后 `37.3 ms` 在音频输出取样入口取得首个新轨 PCM（选择后 `64.5 ms`，帧 PTS `3.744 s`）。这项测量位于音频设备输出上游。恢复播放后 `5.355 s` 采到左黄，普通前进 15 秒时钟到 `20.355 s`。真实 ISO 的出声、轨道内容和 HDMI 输出延迟仍待测。

### 改动文件

- `TVNASViews.swift` 接入暂停刷新、重读结束与 seek 代次检查，字幕关闭仍立即清空。
- `FFmpegAssetTrack.swift`、`KSMEPlayer.swift`、`MEPlayerItem.swift` 识别内嵌 PGS、为暂停切轨提前定位解复用起点，同时间的重复请求按身份区分。
- `KSOptions.swift`、`MEPlayerItemTrack.swift`、`MEPlayerItem.swift`、`Model.swift` 提供仅 Debug 使用的实际位图入队和按轨 PCM 出队采样。
- `TVClientTests.swift`、`NastartTV.xcodeproj/project.pbxproj`、`Tests/Fixtures/make_paused_pgs.py` 与 `Tests/Fixtures/paused-pgs.m2ts` 提供 hosted XCTest、合成样本和测试资源。两条真机 UI 用例及相关生产页面未修改。

### 本次编译与回归

- tvOS 27.2 arm64 Debug 模拟器，`NastartTVTests` 90 项及原两条 `TVLaunchTests` 均通过。覆盖 Jellyfin ISO 源路由和无 HLS 回退、DVD VOB 配置、暂停 PGS 及音轨 PCM。实际 DVD 播放仍等授权样本。
- iOS 27.0 arm64 Debug 模拟器，`NastartTests` 884 项通过，设备端点和画中画 2 项按环境跳过，0 失败。`git diff --check`、项目文件和文档链接检查均通过。
- 后续单独复跑 `TVPausedPGSPlaybackTests` 通过，增加等待播放器回到暂停态再核对目标时钟的断言。本次读数 `5.323 → 20.323 s`。
- 证据在 `/tmp/nastart-tv-pgs-20261204.qclFz6`，包括基线 `baseline-local.log`、`final-tv.xcresult`、`final-pgs-settled.xcresult`、`final-ios.xcresult`、三个暂停截图及针对开工时工作树的 `paused-pgs-source.patch`。源码补丁 SHA-256 `24433396ec621218c9dfd9c0f410c920c178eea91ca64d89f99ce3cdcdbd55f2`。保留开工前全部非本轮改动，只使用了自有临时模拟器。

### 下一轮 Muse 复验

从 `/Users/lagransun/workspace/Nastart` 当前完整树构建 tvOS arm64 Debug。核对设备、包与主程序 SHA-256，保留数据覆盖安装。先给签名的 Debug 测试宿主加启动参数 `--offline-ui library` 隔离用户配置，执行 `TVPausedPGSPlaybackTests/testRealPGSRedrawsPausedSurfaceAndNewAudioWaitsForResume`，保留 `PGS fixture` 日志和图像。分别在 PTS `2.000` 核对关闭、两轨切换和始终暂停，在 `3.750` 核对无 cue 及没有旧位图。收集选择、seek 完成、位图解码、首次实际呈现；首个新轨 PCM 出队和实际音频输出分别记录。

再用授权 Jellyfin《变形金刚3》ISO，先找在目标 `zho` 轨有可见字幕的帧，记录实际 PTS 或帧锚点，从同一帧复做字幕关闭与 `eng → zho`。录下暂停画面和恢复后的字幕，按 `ksPlayer + directPlay + localRangeProxy` 核对时长、前进 15 秒和 Menu 返回。音轨用可辨识的双语片段或采集设备核对实际出声、内容和首个输出；仅有勾选时报告勾选时间。DVD VOB 继续等待已授权样本。失败时回传包哈希、动作和事件时序、录屏及脱敏日志，结束恢复默认启动。

## 原 Dot 真机复验指令

从当前完整工作树构建并签名 tvOS 候选，核对设备与包哈希，需要更新时保数据覆装。执行 `testOfflineWebDAV401OpensOnlyTheAffectedLibraryConnection`、`testOfflineFolderEditorRemoteSaveCancelAndReturnToBrowse`，记录初始海报焦点、401 文案和凭证入口，以及取消的实际焦点路径。随后使用原真机交接的 Jellyfin《变形金刚3》核对 `ksPlayer + directPlay + localRangeProxy`、时长、前进 15 秒、音轨和 PGS 在播放及暂停时的实际切换。另用可用的已授权 DVD `.vob` 原盘样本核对时长、定位与退出。记录实际路线、切换开始至画面或音轨生效的时间、失败阶段和脱敏日志，结束以默认参数恢复普通启动。
