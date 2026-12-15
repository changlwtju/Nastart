# 2026-12-06 Gemini 阶段交接：Audio Station 空 `album_artist` 专辑封面 404 定位与最小修补

## 1. 范围、基线与保留边界

- **工作区**：`/Users/lagransun/workspace/Nastart`
- **基线**：`main@9f6f095c` 加既有完整工作树（未执行 reset、clean、覆盖或回退其他批次改动）。
- **保持不变项**：
  - Apple TV（`tvos/NastartTV`）源码与真机均保持现状；本批未安装或更新任何真机（iPad / iPhone / Apple TV）。
  - NAS 原文件、目录、群晖索引、用户凭据、DSM 连接地址与证书策略保持原样。
  - 既有 Audio Station 封面回填规则（同授权、同版次严格校验、404 回填隔离、200 原图优先、跨授权拒绝与重启磁盘缓存）全部保留。

## 2. 群晖授权窗口对照调查（只读）

使用既已授权的 Safari 会话（`https://nas.example.invalid:5001`，未改动任何凭据或配置）依次核对 File Station 与 Audio Station 网页端：

1. **File Station JPG 预览**：
   - 在 `/video/downloads/music/周杰伦[2000-2022]录音室专辑+EP合集/2005-十一月的肖邦` 目录中确认存在 `Cover.jpg`（`134.4 KB`，修改时间 `2026-12-02 06:34:18`，同目录另有 12 首 FLAC）。
   - 使用群晖 Universal Viewer 打开 `Cover.jpg` 可正常预览显示，排除原图损坏或权限不可读问题。

2. **Audio Station 网页端专辑列表**：
   - 同授权打开 Audio Station → `按专辑分类`。列表共 20 张专辑，其中 8 张（《哎呦，不错哦》《跨时代》《魔杰座》《十二新作》《十一月的肖邦》《依然范特西》《周杰伦的床边故事》《最伟大的作品》）的“演出者”列为空。
   - 切到封面网格视图后，上述 8 张无演出者专辑**全部正常显示真实专辑封面**，排除群晖侧未索引或封面未关联。

3. **Web 检查器与同授权 `cover.cgi` 实测对照**：
   - `SYNO.AudioStation.Album` `method=list` 返回字段为 `["additional", "album_artist", "artist", "display_artist", "name", "year"]`（无 `id`/`album_id`/`version_id`/`edition_id`/`release_id`）；上述 8 张专辑的 `album_artist`、`display_artist` 与 `artist` 均为空字符串 `""`。
   - 检查网页端 `audio-utils.js`（`getCgiImgMapping` 与 `processAlbumArtUrl`）：网页端拼装 `SYNO.AudioStation.Cover` `method=getcover` 时固定携带 `album_name` 与 `album_artist_name`（取 `encodeURIComponent(b.album_artist)`，即使 `album_artist` 为 `""` 仍显式传 `&album_artist_name=`），另带 `library=shared`、`is_hr=true`、`output_default=true`。
   - 在同一已授权 Safari 会话下使用现成会话 Cookie 与 `SynoToken`（细节已脱敏，未落盘进仓库）对比 `cover.cgi` GET 响应：

| 目标专辑 / 对照 | 请求变体 | HTTP / 类型 / 字节数 | 说明 |
| --- | --- | --- | --- |
| 《十一月的肖邦》 | 省略 `album_artist_name`（修补前 Nastart 逻辑） | `404 / text/html / 11939` | 复现真机 404 |
| 《十一月的肖邦》 | 仅加 `library=shared`（仍无 `album_artist_name`） | `404 / text/html / 11939` | 非 `library` 问题 |
| 《十一月的肖邦》 | `album_artist_name=周杰伦`（回落 `displayArtist` 类假设值） | `404 / text/html / 11939` | 传入非空艺人反致 404 |
| 《十一月的肖邦》 | `album_artist_name=`（空串，不带 `library`/`output_default`） | `200 / image/jpeg / 35139` | 与带 `library=shared` / 网页参数图一致 |
| 《哎呦，不错哦》 | 省略 `album_artist_name` / 仅 `library=shared` / `album_artist_name=周杰伦` | 均 `404 / text/html / 11939` | 同类无 `album_artist` 专辑一致 |
| 《哎呦，不错哦》 | `album_artist_name=` | `200 / image/jpeg / 129480` | 正常返回 JPEG |
| 《七里香》（`album_artist="周杰伦"`） | 全部 6 组变体（含省略与传入） | 均 `200 / image/jpeg / 73354` | 与此前真机 200 一致 |
| `__NO_ALBUM__` 负对照 | 未传 `output_default=true` 的 5 组变体 | 均 `404 / text/html / 11939` | 真实缺图保持 404，保留播放回填触发条件 |
| `__NO_ALBUM__` 负对照 | 携带 `output_default=true` | `200 / image/png / 17094` | 会返回群晖默认占位 PNG，不能启用 |

- **根因结论**：Nastart 原先在 `albumArtist` 为空时省略了 `album_artist_name` 参数；群晖 `SYNO.AudioStation.Cover` `method=getcover` 对缺失 `album_artist_name` 的请求直接返回 `404`，而显式传入 `album_artist_name=` 即可命中群晖侧记录为空 `album_artist` 的专辑封面。同时不得回落传 `displayArtist`（会 404），也不得传 `output_default=true`（会把真实 404 伪装成占位图 `200`）。

## 3. 代码与测试改动

1. [AudioStationClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift#L749-L760)
   - 修改 `albumCoverURL(_:album:)`：固定追加 `URLQueryItem(name: "album_artist_name", value: album.albumArtist ?? "")`（不再在 `albumArtist` 为空时省略该参数，也不回落到 `displayArtist`），继续保留 `_sid` 与端点版本解析；`tvos/NastartTV` 的 `TVAudioStationView.swift` 共用同一方法，无需另改。
2. [AudioStationClientTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/AudioStationClientTests.swift#L361-L383)
   - 新增 `testAlbumCoverURLAlwaysIncludesAlbumArtistParameterMatchingWebClient`，覆盖 `albumArtist == nil`、`仅 displayArtist 有值（仍保持 album_artist_name=""）` 与 `albumArtist` 非空三种情况。

## 4. 分层验证结果（均在最终改码后执行）

### 4.1 离线 SwiftPM 单元测试

- `swift test --package-path ios/Nastart/Packages/NetworkMedia --filter AudioStationClientTests`
  - **14/14 通过，0 失败**（`0.043s`）。
- `swift test --package-path ios/Nastart/Packages/NetworkMedia --filter "AudioStation|Subsonic|WebDAV"`
  - **52/52 通过，0 失败**（`3.013s`，涵盖 `AudioStationClientTests` 14、`MediaServiceDiscoveryTests`、`SubsonicClientTests`、`WebDAVMediaHTTPTests` 18、`WebDAVMediaResourceTests` 4）。

### 4.2 iPad 模拟器单测与 UI 回归

- 命令：`xcodebuild test -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -configuration Debug -destination 'id=8FC6EDD7-D863-4111-8574-A3BE21617F83' -only-testing:NastartTests/AudioLyricsTests -only-testing:NastartUITests/OfflineMediaUITests/testAudioStation404AlbumUsesPlayedArtworkOnCardsAndReopensFromDisk`
- 模拟器：`Nastart Audio Experience iPad Fixture`
- `NastartTests/AudioLyricsTests`：**34/34 通过，0 失败**（`2.626s`，含隔离 404 回填、200 原图优先、跨授权拒绝与重启磁盘缓存单测）。
- `NastartUITests/OfflineMediaUITests/testAudioStation404AlbumUsesPlayedArtworkOnCardsAndReopensFromDisk`：**1/1 通过，0 失败**（`37.105s`）。
- 测试结果包：`/Users/lagransun/Library/Developer/Xcode/DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/Logs/Test/Test-Nastart-2026.12.06_14-51-29-+0800.xcresult`。

### 4.3 通用真机架构编译与包身份

- **iOS（Debug / `generic/platform=iOS`）**：`xcodebuild build -workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -configuration Debug -destination 'generic/platform=iOS'` **BUILD SUCCEEDED**。
  - 二进制路径：`/Users/lagransun/Library/Developer/Xcode/DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/Build/Products/Debug-iphoneos/Nastart.app/Nastart`
  - 二进制 SHA-256：`550009072f44cdd66aedb42cddba46a60ed80eafcdb60bcb1745620976772b13`
- **tvOS（Debug / `generic/platform=tvOS`）**：`xcodebuild build -project tvos/NastartTV/NastartTV.xcodeproj -scheme NastartTV -configuration Debug -destination 'generic/platform=tvOS'` **BUILD SUCCEEDED**（本地无 tvOS 模拟器 runtime，仅完成编译确认共用的 `NetworkMedia` 改动未破坏 tvOS 构建）。
  - `NastartTV` SHA-256：`33d1312f55fc2104a1aa1527e2f3d976a6e39f4ca785b07adbc89c7658307821`
  - `NastartTV.debug.dylib` SHA-256：`7f190b5ebd12361047f82d53d072a749f044a007843079d22a63fec9b8976bde`

### 4.4 真机状态与未完成项

- **未执行真机安装或真机回归**：本轮未改动 iPad、iPhone 或 Apple TV 上已装应用；真机侧当前仍只有上一轮候选 `283e4e1f…` 的部分证据，尚未由新构建复测。
- **待 Muse / 用户在真机补验项**：
  1. 在 iPad 覆盖安装对应本批源码的最新签名包后，复测《十一月的肖邦》与此前缺图的无演出者专辑（如《哎呦，不错哦》等）专辑列表与详情封面是否直接 HTTP 200 出图，以及退出重开后的磁盘缓存展示。
  2. 补收同授权窗口下的《阳明山》《七里香》实机取图与退出重开后详情、曲库卡及缓存结果（`283e4e1f…` 原计划待补项仍未完结）。
  3. 对真实无封面的 404 专辑保留原有同授权、同版次播放回填验收。
  4. Apple TV 实机更新与验收仍待后续单独设备窗口安排。

## 5. 上游接续参考

- 前序分析交接：[2026-12-06 Audio Station 专辑身份与缺图诊断](CODEX-2026-12-06-AUDIO-STATION-ALBUM-IDENTITY-DIAGNOSTICS.md)
- 已播放专辑封面回填约束：[2026-12-06 Audio Station 播放封面回填说明](CODEX-2026-12-06-AUDIO-STATION-PLAYED-ALBUM-ARTWORK.md)
- Codex 至 Gemini 总接续单：[CODEX-TO-GEMINI-2026-12-06-DEVELOPMENT-HANDOFF.md](CODEX-TO-GEMINI-2026-12-06-DEVELOPMENT-HANDOFF.md)
