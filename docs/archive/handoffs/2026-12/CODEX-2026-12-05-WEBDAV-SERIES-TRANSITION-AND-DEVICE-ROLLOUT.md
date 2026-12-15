# WebDAV 剧集详情转场与四端更新

三台移动真机的 6 组回执和后续图片诊断见[新一轮记录](CODEX-2026-12-05-AUDIO-SCROLL-AND-ARTWORK-DIAGNOSTICS.md)。

## 移动端呈现证据

回执中的 iPhone 与 iPad 已核合成密码、电影海报、电影横幅和剧集海报。旧剧集步骤按卡片后曾留在海报墙，随后 XCTest 报应用窗口截图 frame 为空。iPad 同窗还有一次未收到事件循环空闲通知。旧短采样确实包含 `NetworkSeriesPage.body`、`NetworkDetailBackdrop.body` 和 SwiftUI/AttributeGraph 布局，证明目标页面进入了构建或布局。该采样和 XCTest 截图错误不足以区分已提交的导航与可见实屏。

移动端回归拆开电影与剧集，分别保留开启和关闭动态背景的剧集用例。三段证据依次获取 App 前台状态、当前剧集详情才有的「选择季」按钮、前台整屏的绿色横幅匹配。采用同一原颜色条件。剧集墙先用紫色海报作为对照，进入后另证独立详情显示。剧集背景和海报继续走生产视图及隔离的 WebDAV PNG 数据。

| 模拟器 | 电影海报和横幅 | 剧集海报、选季控件和横幅 | XCTest 点击到能够确认选季控件 |
|---|---|---|---|
| iPad A16，iPadOS 27.0 | 通过 | 开启和关闭动态背景均通过，前台窗口 820×1180 pt | 开启 7.48 s，关闭 1.94 s |
| iPhone 17e，iOS 27.0 | 通过 | 开启和关闭动态背景均通过，前台窗口 390×844 pt | 开启 61.70 s，关闭 2.08 s |

计时包含 XCTest 输入和空闲等待。iPhone 开启动态背景的一次测试明确报告未收到事件循环空闲通知，等待超时后继续并取得详情控件和横幅。动态背景是对照条件，既有单次栈采样仍不足以判定循环根因。结果包见本机 `ipad-series-transition.xcresult`、`ipad-movie-transition.xcresult`、`iphone-series-transition.xcresult`。

另一次 iPhone 开启动态背景复跑同步从模拟器显示层取整屏。自动注入后约 1、6、11、19、29 秒仍显示剧集墙，约 32.70 秒 XCTest 才能够确认选季控件，随后取得绿色横幅。这段等待在屏幕上也能观察到。该批空闲通知、整屏图及测试报告见 `iphone-motion-witness` 和 `motion-witness/`。

诊断试验分别将重复动画限在背景视图、等控制器出现再启动动画、关掉剧集页的滚动视差。三轮开启动态背景时仍分别到 14.64 s、35.95 s 和 31.42 s 才能确认选季控件。关闭视差的试验中，前五张独立整屏仍是海报墙。等待控制器的同窗采到 QuartzCore 提交、AttributeGraph 更新及 `NetworkSeriesPage`/`NetworkDetailBackdrop` 布局，说明按键后确实创建了目的地。三个试验均已撤回。现有证据定位到创建页面后、显示提交前的移动端布局时段，具体循环触发点仍待核。对应本机结果为 `scoped-motion-iphone`、`appearance-motion-iphone` 和 `series-without-parallax`。

本次接续改动使用 `OfflineMediaUITests.swift` 拆分电影和剧集场景，用 `TMDBMetadataTests.swift` 核对搜索及详情的海报和背景字段。合成结果对原题、空格、全角冒号三个题名均命中同一电影。详细接口可只返回横幅，海报独立保留为空。TMDB 18 项与 WebDAV 增量 HTTP 夹具 1 项均通过，见 `tmdb-stage-check.log`。tvOS 四类实屏像素和 Navidrome 隔离授权沿用先前通过记录。[先前交接](CODEX-2026-12-05-WEBDAV-PASSWORD-AND-INDEXED-ARTWORK.md)

## 真片定位顺序

1. **只读索引与同目录清单。** 《斗破苍穹剧场版 双帝之战》旧索引是文件名来源、`unknown`，无 artwork、NFO、provider ID。TMDB 默认关闭。等原连接获得只读核验授权后，仅对这一影片所在目录执行一次 `PROPFIND`，设 `Depth: 1`。回传 207 或实际状态、同目录图片和影片的数量、是否有匹配的同名或展示名、扩展名及必要的路径哈希。没有图片归为无本地供图。已有图但没有有效引用时检查大小、字面命名、中文和空格编码、同名歧义与范围。
2. **图片读出和呈现。** 分开记录海报与横幅匹配的来源、图片 GET 实际 HTTP 状态、解码、缓存和屏幕。版本不变可复用缓存，未匹配时没有 WebDAV 图片 GET。不得把缺图或解码失败归入鉴权。并列《百变星君》《爱情公寓》的已知可解码本地图，第二张缺图卡等明确片名或截图。401、403、增量新增使用隔离夹具。
3. **已授权的 TMDB 对照。** 在同已获授权的环境分别记录原索引题、空格变体和全角冒号变体的 `search/movie` HTTP 状态、候选和最终选中项。对普通搜索命中的 ID 分别记录详情 `poster_path`、`backdrop_path` 和 `/images` 的 poster/backdrop 数量、比例和语言。诊断对照 ID 为 `1599184`，只用于现场核对。若语言过滤影响结果，比较无语言过滤和使用 `include_image_language=zh,en,null` 的回执。两张公开横图的 200/可解码由现场提供，仅作为 CDN 对照。当前生产代码从详情字段取海报和横幅，未请求 `/images` 列表。普通授权搜索及竖版海报仍待实证。[搜索](https://developer.themoviedb.org/reference/search-movie) · [详情](https://developer.themoviedb.org/reference/movie-details) · [图片](https://developer.themoviedb.org/reference/movie-images) · [语言过滤](https://developer.themoviedb.org/docs/image-languages)

## 四端保留数据更新

用户确认 iPhone 18 已可用，同批更新 iPad、iPhone 13、iPhone 18 和 Apple TV。按项目分工，Muse 执行签名、安装及真机验收。Codex 已用 `9f6f095c` 加完整工作树构建两个 arm64 Debug 设备产物，版本均为 `0.1.0 (1)`，部署目标均为 16.0，SDK 27.2。两个产物当前未签名，四台设备的安装回执待 Muse。

| 目标 | 本机构建时间（UTC+8） | 包位置（相对本机证据目录） | 签名前主程序 SHA-256 |
|---|---|---|---|
| `com.changliwen.nastart` | 2026-12-05 12:43:37 | `device-ios/Build/Products/Debug-iphoneos/Nastart.app` | `245e38c35821515ac11ac9241efa6d4e809324bbc2c1380b8aface4f92ee6b7f` |
| `com.changliwen.nastart.tv` | 2026-12-05 12:57:03 | `device-tv/Build/Products/Debug-appletvos/NastartTV.app` | `7da38922803f0e62e7a8a03b58c55031da6f7a2d0eefbb83a18df08f878b97c9` |

证据目录是 `/tmp/nastart-webdav-followup.1olLoO/`。构建时记录的 109 个变更源码输入已逐项核对，清单 `device-source-inputs.sha256` 的 SHA-256 为 `e2f31824165bc32e063a090651fb9dcca95312c98abe165e2a8c04171055294f`。tvOS `NastartTV.debug.dylib` 签名前 SHA-256 为 `cc662cc32e6210583137d102952b37644e6f7f080c8b2feb9ccc52d0acc6142d`。每台现场核对设备、系统、连接方式、安装目标和签名后的 ZIP、主程序及实际携带的 Debug dylib 哈希。签名和 profile 覆盖确认后保数据覆装，检查安装回执并恢复默认启动。保留 Agent 配对、iPhone 18 原有 DSM 域名和端口，以及已有媒体配置。
