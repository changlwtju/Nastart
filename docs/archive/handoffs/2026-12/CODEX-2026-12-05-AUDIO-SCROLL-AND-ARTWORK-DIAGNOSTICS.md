# Audio Station 滚动回归与图片诊断

## 真机回执

- iPad 新版横屏的 Audio Station 首页，在侧栏展开和收起时，从正文和推荐封面向上拖均可露出「我的专辑」，也可回到顶部。横向专辑架及完整 20 张专辑列表通过。iPhone 13 和 iPhone 18 正文上拖通过。iPad 竖屏的系统侧栏属于覆盖层，打开时底层保持静止。收起后真实库的「我的专辑」已经在首屏，首屏可见时不要求出现额外位移。
- iPad、iPhone 13、iPhone 18 的 WebDAV 剧集夹具，动态背景开和关共 6 组通过。首次确认选季控件为 0.97–1.22 秒，首次整屏确认绿色横幅为 0.98–1.43 秒。本轮真机未复现模拟器慢转场，旧慢转场的具体根因仍开放。保留点击、前台、选季、整屏像素四段证据。再次慢转场时并行保存模拟器独立整屏录像和短栈。
- Apple TV 新增 WebDAV、编辑已保存连接改密、401 恢复的三条遥控用例沿用本轮真机通过回执。本次未另行签名、覆装或占用设备，没有新真机播放验收。回执未提供本次签名哈希或分机时表，已记录的结果归属本次用户回执。

## 隔离诊断

| 阶段 | 海报和横幅的记录 | 对照依据 |
|---|---|---|
| WebDAV 命名匹配 | `listing-match` 分别记录 `poster`、`backdrop` 及剧集／季级角色。结果是匹配及图片哈希、目录无支持图片，或目录有图但未匹配 | 本机 Depth 1，中文、空格和 `%` 均保留字面路径。无引用的旧索引不足以判断源目录无图 |
| 图片 GET | 以图片哈希和角色记录 HTTP 响应码，`read` 单列读取失败 | 冷缓存的两类图片各验证 200、401、403。被拒绝时没有进入像素解码 |
| 缓存与解码 | `cache` 记录命中、缺失、损坏或无版本。`decode` 记录校验结果 | 原图暖缓存不发 GET；两类图均验证 HTTP 200 后坏数据拒绝。失败整理保留隔离库原索引 |
| UI 呈现 | `render-ready` 记录图片交给视图，`presentation=view-mounted` 记录视图挂载。整屏颜色在 XCTest 单独确认 | 横幅回退、占位和渲染解码失败有各自事件。视图挂载只证明加入视图树 |
| TMDB 搜索 | HTTP、解析结果数、是否选择，使用同进程可关联的盐化 ID | 三个合成标题变体保持既有匹配规则 |
| TMDB 详情 | HTTP、竖图与横图字段分别为有效、缺失或非法 | 同一个合成结果有横幅，详情没有竖版海报 |
| TMDB `/images` | DEBUG 显式诊断比较无过滤与 `zh,en,null`，记录独立 HTTP、海报与背景计数、可用路径及中性语言数量 | 隔离夹具无过滤有一张其他语言海报，所选语言为零。两次均有两个背景，其中一个中性；另测 403。正常匹配原路径只调用搜索和详情 |

日志只输出角色、状态、计数和脱敏关联 ID。真实连接、凭证、真实索引、媒体文件与公开 TMDB 服务均未访问或修改。`1599184` 仅用于 Muse 在获准会话内作现场比较。真实缺图片仍待按授权范围核同目录，仅针对明确片名做 Depth 1。现有《百变星君》《爱情公寓》作为正对照，第二张缺图卡等明确片名或截图。[定点检查顺序](CODEX-2026-12-05-WEBDAV-SERIES-TRANSITION-AND-DEVICE-ROLLOUT.md#真片定位顺序)

## 改动与本机证据

- `AppTheme.swift` 将隔离 Audio Station 夹具增至 40 张专辑，保留真实首页的预览上限及原有导航。`OfflineMediaUITests.swift` 验正文和封面起手实际纵向位移、反向回到零位、横向移动时外层纵向偏移，以及完整列表从首项到末项再返回。竖屏滚动使用明确溢出的隔离视窗，横架单测使用横屏。
- `LocalArtwork.swift`、`LibraryIndex.swift`、`LocalArtworkCache.swift`、`LibraryViews.swift`、`LibraryPosterWall.swift`、`OfflineWebDAVArtworkScene.swift` 增加按角色整理、读取、缓存、解码和显示诊断。文件选择顺序和落盘格式沿用原规则。
- `TMDBMetadata.swift` 增加搜索、详情的日志及独立图片清单诊断。`LocalArtworkTests.swift`、`TransportIntegrationTests.swift`、`TMDBMetadataTests.swift` 分别核命名、HTTP 读图和 TMDB 阶段隔离。
- 本机原始结果存于 `/tmp/nastart-webdav-followup.1olLoO/`，新一轮文件以前缀 `dec05-` 标识。iPad 首轮横架用例在竖屏页面未溢出时错误断言必须有位移，模式已改为横屏并单列复验。同轮侧栏展开和收起的正文／封面位移均为 251／99 pt，竖屏溢出用例为 265／99 pt。两条 iPad 剧集分别在 1.56／1.86 秒确认选季并取到绿色整屏。
- `dec05-ipad-final.xcresult`，iPad A16 模拟器 3 条滚动回归通过，横架的整页纵向偏移差在 5 pt 内。`dec05-network-final.log`，macOS `NetworkMediaTests` 共 433 项，427 通过、6 项 SMB 环境跳过。`dec05-tv-final.xcresult`，tvOS 模拟器 101 项单测通过、1 项 Keychain 环境跳过，另通过 1 条海报墙和详情像素用例。
- `dec05-iphone-final.xcresult`，iPhone 17e 模拟器 5 项通过。正文／封面纵向位移 290／103 pt，完整 40 张专辑列表可到 `JAY` 再回首项。电影、剧集海报和横幅均有整屏。剧集开／关动态背景的选季控件分别在 1.94／1.89 秒确认。两轮取证都未触发慢窗的独立整屏录像及短栈采集条件。
- `dec05-ipad-series-final.xcresult`，最终源码在 iPad 模拟器两条剧集用例均通过。动态背景开／关在 28.35／1.91 秒确认选季。开启时在合成点按后约 7 秒开始独立录像及 1 秒短栈。视频内 0.5、7、13 秒依然是剧集墙，18.5 秒已取到绿色横幅。短栈显示 QuartzCore 提交、AttributeGraph 更新和 `NetworkSeriesPage`／`NetworkDetailBackdrop` 的构建布局。证据在 `dec05-ipad-series-final-screen-evidence/WithBackdropMotion.{mov,png,sample}`。本次模拟器仍有慢窗，结合真机回执只标记正常路径已通过，慢转场的具体触发点保持待核。
