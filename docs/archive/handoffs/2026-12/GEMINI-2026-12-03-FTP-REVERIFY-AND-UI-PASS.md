# 真机复验交接：FTP 旧索引重校、刷新重播、ISO 与 390pt UI 修正（2026-12-03）

## 1. 构建与四端保数据安装核对

从当前完整工作树（`9f6f095c` + A/B/C 与 Codex 修补包 [CODEX-2026-12-03-FTP-PLAYBACK-AND-COMPACT-UI.md](CODEX-2026-12-03-FTP-PLAYBACK-AND-COMPACT-UI.md)，离线前置验证 `NetworkMedia 418 / iOS 878 / tvOS 84`）完成真机重签与校验：

- **iOS/iPadOS Debug（`Nastart.app`）**：`2026-12-03 13:04:28`
  - `codesign --verify --deep --strict` 与 `scripts/verify_playback_linkage.py` 通过；Profile `a2e036c3-11a9-445b-b4a1-8cf8d2baddfe`（有效期至 `2026-12-08 02:12:36 +0000`）。
  - 主程序二进制 SHA-256：`299b404420abbc2d65a509e8033a684ba4283b5217f5ae0ecce0c5300866e34e`
- **tvOS Debug（`NastartTV.app`）**：`2026-12-03 13:04:51`
  - `codesign --verify --deep --strict` 与 `scripts/check_tvos_embedded_libraries.py` 通过；Profile `ff45eac4-b164-4f7d-b041-2989752d7354`（有效期至 `2026-12-08 02:08:15 +0000`）。
  - 二进制 SHA-256：`NastartTV` `f4fad5d0c9b3094979674bbeacca9a9534bb191763b456af440f21754c9e03dd`、`NastartTV.debug.dylib` `59cf0edb891d84e068813c32194adc3f9a5e2f10a6627fd3942340680d286590`、`UDFRead` `625289d2de3c0570b2da1dcda576305845d6b512d1068a7b3c5bf867cf561862`。
- **真机装机与偏好核对（证据目录 `/Users/lagransun/DebugEvidence/20261203-ftp-ui-verify/`）**
  - `常立文的iPad`（`00008120-000865400C920032`，`iPad15,7`，iPadOS `26.6`）：保数据覆装 `299b4044…`，非诊断偏好 `28 -> 28`（`diff=[]`），无参拉起 PID `8119`（WDA `8170` 在位）。
  - `Appletv`（`00008110-000235903E99801E`，`AppleTV14,1`，tvOS `27.2`）：保数据覆装 `f4fad5d0…`，非诊断偏好 `19 -> 19`（`diff=[]`），无参拉起 PID `7062`（运行中）。
  - `iPhone 13`（`00008110-001E543122E0401E`，`iPhone14,5`，iOS `16.3.1`）：保数据覆装 `299b4044…`，非诊断偏好 `40 -> 40`（`diff=[]`），无参拉起 PID `32206` -> WDA 会话 PID `32211`。
  - `iPhone 18 Pro Max`（`00008160-001468D401A0000A`，`iPhone19,7`）：`13:02` 与 `13:28` 均 `unavailable`，未触碰，原 DSM 域名＋端口保留。

## 2. FTP 旧索引试播 -> 刷新 -> 重播实测结果

| 设备 | 阶段与片目 | 关键动作与可观现象 | 实测时间与日志指标（已脱敏） |
| --- | --- | --- | --- |
| `iPad (26.6)` | 旧索引（`2026-11-08` `54U`）《百变星君》 | 未刷新直接起播，+15s 跳转至 `00:29 / 1:30:23`，点「完成」普通退出出现「继续观看 / 从头」 | `13:09:05` 起播；`stage=versionCheck result=uniqueRevalidated`；首帧 `firstFramePositionSeconds=0.120`，`tapToFirstFrameMs=1449` |
| `iPad (26.6)` | 旧索引（`2026-11-08` `54U`）《火影忍者》第 21 集 | 未刷新起播《必须赌上性命的修练》，+15s 跳转至 `00:29 / 23:08`，点「完成」普通退出 | `13:13:28` 起播；`stage=versionCheck result=uniqueRevalidated`；首帧 `0.056s`，`tapToFirstFrameMs=1093` |
| `iPad (26.6)` | `我的 FTP`「刷新」与重播 | `13:14:55` 触发 `network.library.rescan`，耗时 `129.6s`（`2,292 -> 2,304` 项，新增 3 部 `Transformers` `.iso`），海报墙保留正常；重播《百变星君》与《火影》21 集、+15s 跳转及退出均通过 | 重播首帧：《百变星君》`tapToFirstFrameMs=1271`（`0.120s`）、《火影》21 集 `tapToFirstFrameMs=1045`（`0.056s`） |
| `iPhone 13 (16.3.1)` | 刷新前《百变星君》& 第 21 集 | 本机此前于 `11:40` 已更新 `A4U`；两片均顺利起播、+15s 跳转（电影 `00:27/1:30:23`，第 21 集 `00:09/23:08`）并普通退出 | 首帧：《百变星君》`1829ms`（`0.094s`），`KSPlayer seek elapsed=0.422s`；《火影》21 集 `1603ms`（`0.094s`） |
| `iPhone 13 (16.3.1)` | `我的 FTP`「刷新」与重播 | `13:15:02` 触发 `network.library.rescan`，耗时 `44.7s`（`2,304 -> 2,304` 项）；重播《百变星君》与《火影》21 集、+15s 跳转及退出通过 | 《百变星君》重播跳转 `elapsed=0.112s`；第 21 集重播跳转 `elapsed=0.0002s`；注：Range 切换取消旧连接时可见 `operation=playbackRange stage=dataRead kind=dataConnectionUnavailable code=0/32/54`，不阻断播放 |

## 3. ISO9660/UDF 与 iPhone 13 390pt UI 修正复验结果

- **ISO9660/UDF（`常立文的iPad` `我的 FTP -> Transformers (2007)` `.iso`，`28.25 GB`）**：
  - `13:23:32` 起播命中 UDF 原盘流化（`diagnostics.media.iso_prepared | format=m2ts, indexFormat=udf, indexElapsedMs=2804, preparationElapsedMs=2809, selectedPath=/BDMV/STREAM/00000.m2ts, virtualBytes=28241829888`，`port=61707, proxyKind=iso`），首帧 `0.141s`（`tapToFirstFrameMs=2029`），实时流 `2.6 MB/s`；连续两次 +15s 快切跳转至 `00:38 / 2:23:27`；退桌面自动进入 PiP 恢复、普通退出返回详情页再点播放重入通过。
- **`iPhone 13` 390pt 视觉修正全部通过**：
  1. **Audio Station（`31_iphone13_audio_top.png`、`32_iphone13_audio_shelves.png`）**：黑胶占位封面垫实色背板后无穿透；「文件夹」胶囊单行正常无折行；原 `__SYNO_AUDIO_SHARED_SONGS__` 已正确展示为「共享歌曲」。
  2. **`FileBrowserView` 网格（`33_iphone13_photo_private_grid.png`、`34_iphone13_picture_grid.png`）**：无缩略图视频占位文字与右下角 `▶ 大小` 角标零重叠；统计计数（`14 张照片 · 123 段视频`、`191 张照片 · 0 段视频`）独立一行对齐无右截断（测完已还原列表模式）。
  3. **亮图详情页（`06_iphone13_movie_detail.png`）**：《百变星君》亮绿顶部启用深色导航条后 `< 我的 FTP` 白字清晰对比度充足，多音轨胶囊 `Mandarin AC3 5.1 / Cantonese AC3 5.1` 单行/两行收束规整。

## 4. 未能在真机执行项与环境阻塞说明

- **Apple TV 焦点与剧集选季**（设备 `Appletv`，`00008110-000235903E99801E`，tvOS `27.2`，包 `f4fad5d0…`，`13:25–13:28`）：`NastartTV`（PID `7062`）已正常保数据更新并运行，但 `NastartTVUITests-Runner.app` 无设备签名描述文件（`No UI runner profile`），且 `pymobiledevice3 developer dvt screenshot --tunnel` 报错 `Unable to connect to Tunneld`（需特权 `tunneld`），`atvremote` 在本机 Python 3.15 下报事件循环不兼容。**无可用 tvOS 遥控自动化或实屏回传通道，无法现场验证 Apple TV Audio Station 焦点与剧集选季（仅以离线单测 `84/84` 为前置基线，需人工看电视屏幕或补配 tvOS UI Runner 窗口后实测）。**
