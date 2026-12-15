# 真机复验交接：Codex A/B/C 修补与媒体库验证（2026-12-03）

## 1. 构建标识与四端安装核对

从当前完整工作树（`HEAD 9f6f095ceeb536ad1a2071d2000c45e148f57093` + A/B/C 未提交修改 + Codex 39 文件修补）完成真机重签与检查：

- **iOS/iPadOS Debug（`Nastart.app`）**
  - 路径：`/Users/lagransun/Library/Developer/Xcode/DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/Build/Products/Debug-iphoneos/Nastart.app`
  - 构建时间：`2026-12-03 11:00:11`
  - 校验：`codesign --verify --deep --strict` 通过；`scripts/verify_playback_linkage.py` 通过（`embedded KSPlayer has isolated FFmpeg bindings; legacy VLC remains independent`）
  - Profile：`a2e036c3-11a9-445b-b4a1-8cf8d2baddfe`（有效期至 `2026-12-08 02:12:36 +0000`）
  - 主程序二进制 SHA-256：`08976ceb6a61fe0952461c8bd453d7bd12350e004edccc3bda25d4ae1c97cc72`

- **tvOS Debug（`NastartTV.app`）**
  - 路径：`/Users/lagransun/Library/Developer/Xcode/DerivedData/NastartTV-bwxeuboltzwurngdhttuhszukhdv/Build/Products/Debug-appletvos/NastartTV.app`
  - 构建时间：`2026-12-03 11:00:49`
  - 校验：`codesign --verify --deep --strict` 通过；`scripts/check_tvos_embedded_libraries.py` 通过
  - Profile：`ff45eac4-b164-4f7d-b041-2989752d7354`（有效期至 `2026-12-08 02:08:15 +0000`）
  - 二进制 SHA-256：
    - `NastartTV`：`c82a86470283bbf6095bcb7b7793a65519af7839562eaea211e7261f9530c0d4`
    - `NastartTV.debug.dylib`：`1b030db4e1474c3b20402de72171d7c526591fd34e65cb492c3dbf2b02acdf34`
    - `UDFRead`：`625289d2de3c0570b2da1dcda576305845d6b512d1068a7b3c5bf867cf561862`

- **设备核对与保留数据覆装（证据目录 `/Users/lagransun/DebugEvidence/20261203-codex-verify/`）**
  - `常立文的iPad`（UDID `00008120-000865400C920032`，`iPad15,7`，iPadOS `26.6`，`connected`）：已保数据覆装 `08976ceb…`，非诊断偏好 `28 -> 28`（`diff=[]`），无参拉起至 PID `8107`（WDA `8170` 实屏确认解锁且正常运行）。
  - `Appletv`（UDID `00008110-000235903E99801E`，`AppleTV14,1`，`available (paired)`）：已保数据覆装 `c82a8647…`，非诊断偏好 `19 -> 19`（`diff=[]`），拉起至 PID `7022`（`11:27` 核验进程仍在位）。
  - `iPhone 13`（UDID `00008110-001E543122E0401E`，`iPhone14,5`，iOS `16.3.1`）：`ios-deploy` 保数据覆装 `08976ceb…`，非诊断偏好 `37 -> 37`（`diff=[]`），无参拉起 PID `32034`（WDA 会话下为 PID `32038`），主屏状态正常（`iphone13-launch.png`）。
  - `iPhone 18 Pro Max`（UDID `00008160-001468D401A0000A`，`iPhone19,7`）：`10:59`、`11:02`、`11:26`、`11:36` 现场多次复核均处于 `unavailable` 且无 `_apple-mobdev2._tcp` 广播，未触碰，原 DSM 域名＋端口配置原样保留。

## 2. 真机实测通过项

- **`iPhone 13`（iOS `16.3.1` / `08976ceb…`）**：
  - **大型 SMB 库（`我的 SMB`，`2,410` 文件，含 `2,381` 个特殊字符路径）**：海报墙加载正常；《百变星君》Cinema Hero 详情与 TMDB 演职员头像（叶伟民/周星驰/梁咏琪/吴孟达）展示正常；《爱情公寓》（`1 季 · 21 个视频文件`）选季页正常；`更多 -> 刷新 -> 取消扫描` 保留既有海报无误；KSPlayer 起播实况流达 `7.3 MB/s`（`03:16 / 1:30:23`）并可正常退出。
  - **大型 WebDAV 库（`media`，`2,292` 文件）**：海报墙与《百变星君》详情加载正常；KSPlayer 起播达 `7.8 MB/s`，支持关闭后点「从头」重播；`更多 -> 刷新 -> 取消扫描`（`network.library.cancel.inline`）保留全部海报；「修改文件夹」弹窗可正常打开并取消；退后台再切回前景海报墙与状态保持完好。
  - **大型 FTP 库浏览（`我的 FTP`，`2,292` 文件，含 `2,263` 个特殊字符路径）**：海报墙、《百变星君》与《火影忍者》（多季 `第 2 季`/`未分季`、声优头像及含方括号/日文特殊字符路径第 21 集《必须赌上性命的修练》）详情浏览与海报展示正常。
  - **Audio Station P1**：载入 `163` 曲 / `5` 歌手 / `22` 专辑 / `2` 歌单，直通/转码设置已收敛至顶栏 `···` 菜单，搜索与专辑漫游可用。
  - **`FileBrowserView` P2 多媒体网格**：`设备 -> 文件` 顶栏 `devices.files.view_mode.toggle` 可流畅切换「列表 / 缩略图网格」并还原；进入 `/photo/Private` 与 `/photo/Private/picture` 可见 4 列图片与视频缩略图及 `全部 / 图片与视频 / 仅图片 / 仅视频` 筛选胶囊。
- **`常立文的iPad`（iPadOS `26.6` / `08976ceb…`）**：
  - `存储与媒体` 图标风格统一；`我的 SMB`（`2,292` 文件）海报墙与《百变星君》宽屏 Cinema Hero 正常；KSPlayer 实况播放正常且可通过「完成」退出。

## 3. 真机实测失败项与视觉缺陷（已附脱敏日志与截图定位）

### [阻塞] 1. `我的 FTP` 全片起播失败（`networkMedia.staleFile`）且「刷新」报「连接未完成」
- **涉及设备与包哈希**：
  - `iPhone 13`（`iPhone14,5`，iOS `16.3.1`，`08976ceb…`）
  - `常立文的iPad`（`iPad15,7`，iPadOS `26.6`，`08976ceb…`）
- **失败时间点与步骤**：
  1. `iPhone 13` `11:21:11`：打开 `我的 FTP -> 百变星君 -> 播放`（`5,632,330,104` bytes），播放器报错弹窗「无法播放媒体：无法打开这个视频。请检查网络连接，并确认 NAS 上的文件和账号权限正常」。
  2. `iPhone 13` `11:21:46`：打开 `我的 FTP -> 火影忍者 -> 第 2 季 -> 必须赌上性命的修练`（特殊字符文件名 `.mkv`，`554,432,442` bytes）点击「播放」，报同一错误。
  3. `iPhone 13` `11:35` & `11:36`：在 `我的 FTP` 点击 `更多 -> 刷新`，卡片立即提示「操作提示：连接未完成，请检查网络和地址后重试。上次的整理结果已保留。」（海报已保留，见 `wda-13/84_ftp_scanning.png`）。
  4. `常立文的iPad` `11:38`：打开 `我的 FTP -> 百变星君 -> 播放`，同样弹出「无法播放媒体」提示（`wda-ipad/09_ipad_ftp_play_result.png`）。
- **脱敏日志摘录**（完整文件存于 `/Users/lagransun/DebugEvidence/20261203-codex-verify/iphone13-diag/live-playback.log`）：
  ```text
  Dec 3 11:21:11.154108 Nastart[32038] ERROR 媒体播放 - diagnostics.playback.next.playback_failed | addressKind=privateIP, contentKind=video, enginePolicy=ksPlayer, playbackTraceID=DD09A9DE, routeKind=localRangeProxy, sourceKind=webDAVFile, stage=ksPlayerFinished:KSPlayerErrorDomain:2:avformat can't open input, target=http://127...0.*.*:50441
  Dec 3 11:21:11.154695 Nastart[32038] INFO 媒体播放 - 媒体兼容传输已结束 | deliveredBytes=0, errorKind=networkMedia.staleFile, expectedBytes=5632330104, range=bytes=0-5632330103, result=readerError, stage=readerTransferFinished, status=502, terminalKind=readerFailure, totalReaderWaitMs=128
  Dec 3 11:21:46.660800 Nastart[32038] INFO 媒体播放 - 媒体兼容传输已结束 | deliveredBytes=0, errorKind=networkMedia.staleFile, expectedBytes=554432442, range=bytes=0-554432441, result=readerError, stage=readerTransferFinished, status=502, terminalKind=readerFailure, totalReaderWaitMs=188
  ```
- **代码定位**：[FTPLibrarySource.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/FTPLibrarySource.swift#L250-L253) 中 `FTPMediaResource.stream` 每次拉流都严格校对 `current.size == byteCount && current.modify == modified && (unique == nil || current.unique == unique)` 否则直接抛 `.staleFile`；两台设备 `我的 FTP` 上次扫描分别在 `2026-11-07 18:47`（`iPhone 13`）与 `2026-11-08 07:35`（`iPad`），均早于本次 NAS 约 21 天前的重启（`unique` / 索引失效或 FTP `刷新` 连接未完成导致用户既无法重扫也无法播放，且失败文案未提示「文件索引已过期请刷新」）。

### 2. UI 布局与视觉细节缺陷（真机目视确认）
1. **Audio Station 无封面的黑胶底座穿透占位图**：`wda-13/19_audiostation_top.png` 与 `20_audiostation_shelves.png` 中，`AudioFeaturedAlbumCarousel` 和 `AudioVinylAlbumShelfCard` 后方黑色 `Circle()` 黑胶碟会透过半透明 `AudioStationCoverThumb` 占位卡直接显露在封面中央；应在封面容器底部垫实色底（如 `Color(uiColor: .secondarySystemGroupedBackground)`）。
2. **Audio Station「文件夹」按钮双行折行**：[AudioStationLibraryView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift#L773-L779) 「我的歌单」右侧胶囊按钮缺少 `.fixedSize()`，在 `390pt` 宽度下折成两行「文件\n夹」。
3. **Audio Station 共享歌单暴露原始键名**：`20_audiostation_shelves.png` 首张歌单显示原始字符串 `__SYNO_AUDIO_SHARED_SONGS__`，未作友好本地化映射。
4. **`FileBrowserView` 网格占位文案遮挡与顶栏计数截断**：`wda-13/54_private_grid.png` 中无缩略图的视频卡片居中文案与右下角 `▶ 大小` 胶囊重叠；`54`/`55_picture_grid.png` 顶栏筛选条右侧 `14 张照片 ·` / `191 张照片 ·` 被右缘裁切。
5. **亮图顶部返回文字与多音轨描述胶囊对比度/折行**：`wda-13/70_webdav_detail.png` 在浅绿/黄底封面左上角 `< media` 赤陶色文字对比度偏低；`Mandarin AC3 5.1 / Cantones / e AC3 5.1` 折成 4 行拉高了规格胶囊。

## 4. 未能真机验证项与边界说明

- **ISO9660 / UDF 快切、退后台、退出及从头播放**：`iPhone 13` / `iPad` 已索引库中均无 `.iso` 文件（`6` 部 `.iso` 原盘仅存于 `Appletv` `我的 WebDAV` `3,408` 文件索引中），且 `iPhone 13` 通过 DSM `FileBrowserView` 进入 `/video/media/movie/*` 均显示 `暂无文件`，因此未能在这两台 iOS 设备起播 `.iso`；`Apple TV 4K` 本机无可用交互控制通道（`pyatv/atvremote` 在 Python 3.15 下报错 `asyncio.get_event_loop`），未完成 tvOS `.iso` 交互实测。
- **Apple TV 遥控焦点与详情选季、编辑删除非空白库**：`Appletv` 已完成保数据覆装并验证 PID `7022` 运行，但焦点与选季交互、以及会删改用户真实媒体的破坏性删除验证未在电视屏幕执行。
- **`iPhone 18 Pro Max`**：全程 `unavailable`，未触碰，原 DSM 域名＋端口未受影响。
