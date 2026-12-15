# WebDAV 密码焦点、海报和详情背景

## 真机回执和边界

只读快照为一个库、2,304 条索引。51 个 movie 条目均有本地 artwork 引用。2,220 个 episode 中 1,672 个有自身引用，37 个条目携带剧集级引用且有重叠。十张在屏卡片中，两条辅助功能状态为缺图。引用数量无法判定 GET、解码、屏幕实图或背景来源。已锁定的《斗破苍穹剧场版 双帝之战》为 `filename / unknown`，无图片、NFO 和 provider ID；应从同目录可读图片及实际命名核起。真实目录和 TMDB 匹配本轮均未访问。《百变星君》和抽查的《爱情公寓》卡片与大图正常。

十二首 Audio Station 真机续播已通过，提示 00:17、取消回原曲、继续 17 秒、从头首次采样 1 秒。Navidrome 设置无已保存授权，真实媒体服务入口可达。之前的合成用例误读了实际 WebDAV 行，从原以为的直达媒体服务落到添加存储。

## 定位和改动

- `LibraryViews.swift`、`SourceContext.swift`、`OfflineMediaScene.swift`。新增密码表单原版在可见眼睛处无法由密码框向右取得焦点。候选给按钮可见的独立焦点和几何范围，把敏感输入到眼睛、回密码框和到路径的方向显式连起来。隔离的新增、已保存连接更改、401 恢复三个遥控入口均通过首次定向回归。取消、密码隐藏默认及恢复作用域保留。
- `LocalArtwork.swift`、`LibraryIndex.swift`、`LocalMetadata.swift`、`MediaCatalog.swift`。增量扫描以同目录实际清单关联影片、剧集和季级图片。判定先使用影片同名图，追加只归属本片的展示名独用规则，并将剧集、季的真正横幅随索引一起持久化。重名和多个不相关影片不会共享通用海报。既有索引从老版详情逻辑按需读取，升级不触发全库自动重扫。
- `LibraryPosterWall.swift`、`SeriesViews.swift`、`LibraryViews.swift`、`LocalArtworkCache.swift`、`WebDAV.swift`。详情优先本地实图，保持受现有设置约束的 TMDB 和海报回退。图片视图在成功刷新或恢复权限时重新评估失败请求。本地资产的缓存身份沿用库、地址、范围、引用和版本。使用 `NetworkArtwork` 日志类别，分阶段输出哈希、角色、匹配来源、HTTP 状态、缓存、解码及呈现，省略路径、凭证和请求头。缺少匹配图片、GET 被拒和解码失败分别可定界。
- `TVNASViews.swift`、`TVLaunchTests.swift`、`OfflineWebDAVArtworkScene.swift`、`OfflineUIScenario.swift`、`OfflineMediaUITests.swift`。Navidrome 使用独立模型，预置一个连接、一个含 2,304 条的合成媒体库。焦点依次经过存储连接、添加、媒体文件夹和检查媒体服务，保存授权与发现各走独立路径。图像夹具使用真实 PNG 像素检查两类媒体卡片和详情。
- `TransportIntegrationTests.swift`、`LocalArtworkTests.swift`、`LibraryFolderEditingTests.swift`、`MediaPresentationTests.swift`。本机 HTTP Basic 夹具使用带中文、空格和百分号的路径，模拟初扫、增量、重启、图片修订和不同库，核对有图、未匹配、GET 200 但解码失败的三类对照。401 和 403 的旧索引与旧图用哈希验证，暖缓存阶段零 GET，空缓存的独立库会真正得到权限错误。

## 本机验证

- Apple TV 模拟器三条密码遥控、Navidrome（含 2,304 条隔离索引）、Audio Station 真正续播与队列、隐藏栏遥控回归通过。图片用例的首次截图在转场读到空窗口，改从前台整屏取样后，电影和剧集的海报、横幅 4 类像素断言通过。相关记录 `tv-final.xcresult` 与 `tv-artwork-screen.xcresult`。
- iPad A16 与 iPhone 17e 模拟器均通过密码触控显隐、继续输入和键盘「下一项」，并取得电影卡片、电影横幅和剧集卡片的像素。最初进入剧集时应用窗口截图为空。后续从前台状态、详情独有的选季控件和整屏像素分别取证，两台模拟器均通过。[剧集详情复验](CODEX-2026-12-05-WEBDAV-SERIES-TRANSITION-AND-DEVICE-ROLLOUT.md)
- 两条 app-hosted 双库凭证恢复回归在初次未签名的 iOS 模拟器宿主上未完成。给隔离模拟器宿主临时签名并加测试用 Keychain 权限后，两条均通过，见 `iphone-audio-current.xcresult`。
- macOS 上的 `NetworkMediaTests` 整套 429 项，423 通过、6 个环境跳过、0 失败；另跑同名归属用例 1/1。Apple TV `NastartTVTests` 102 项，101 通过、1 个无签名模拟器 Keychain 跳过，ISO 切轨 9/9。
- 日志、结果包和合成截图位于本机 `/tmp/nastart-webdav-followup.1olLoO/`。

## 本机 HTTP 夹具证据

| 角色 | 匹配来源 | 初读与解码 | 重启后遇 401 / 403 |
|---|---|---|---|
| 电影海报 | 同目录唯一展示名海报 | GET 200，PNG 校验通过，哈希与原图一致 | 命中磁盘，零 GET |
| 电影背景 | 同目录唯一展示名 fanart | GET 200，PNG 校验通过，哈希与原图一致 | 命中磁盘，零 GET |
| 剧集海报 / 背景 | 剧集根 poster / banner | 各自 GET 200，PNG 校验通过，哈希与原图一致 | 两张命中磁盘，零 GET |
| 季海报 / 背景 | 季目录 poster / fanart | 各自 GET 200，PNG 校验通过，哈希与原图一致 | 两张命中磁盘，零 GET |
| 已缓存旧电影海报 | 同目录 poster | 首次 GET 200，PNG 校验通过，哈希与旧原图一致 | 命中磁盘，零 GET |
| 无图对照 | 无匹配引用 | 无图片 GET | 继续缺图 |

401 和 403 均在增量索引落盘后注入。每次中止刷新，索引 JSON 的 SHA-256 与故障前相同。同地址、同选根但新 ID 的库分别得到 GET 401 和 403。权限恢复后仅更换电影海报，下一次整理得到新引用并取回新图。对照只记录哈希相等或变化。UI 夹具的原图缓存使用临时目录，避免触发正式缓存淘汰。

真机若出现 GET 200 且解码成功而屏幕缺图，同时取 `NetworkArtwork` 的 `presentation` 事件和静置实屏。TMDB 依据已有设置、授权和置信度补全缺失项，外部未命中、缺配置和 WebDAV HTTP 错误分别记录。

## 本地构建与回归

- macOS arm64 跑共享 NetworkMedia 全套，429 项中 423 项通过、6 项 SMB 环境跳过。追加同目录显示名不能借用其他影片图片后，匹配／缓存定向 17 项全过。在限制本机监听的执行环境复跑 HTTP 用例时，Python 夹具未能建立监听，HTTP 数据采用先前完整本机运行的结果。
- iOS/iPadOS 27.0 arm64 Debug 模拟器构建。iPad 综合批有两条连接恢复宿主用例报临时目录 I/O 错误，补模拟器 Keychain 签名后二者通过。音乐首页扩展用例初次失败，隔离方向、滚动位置和横向专辑架的复跑结果另记。[iPad 音乐首页](CODEX-2026-12-05-IPAD-AUDIO-STATION-HOME-SCROLL.md)
- tvOS 27.2 arm64 Debug 模拟器构建。102 项单测中 101 项通过、1 项跳过。新增、编辑和 401 三个密码遥控用例通过，新增入口恰好按下五次抵达密码。2,304 条夹具的 Navidrome 入口和独立授权通过。Audio Station 专辑队列与续播、ISO 切轨用例和控制栏隐藏后单次 Play/Pause 通过。
- tvOS 四种画面在独立重跑中全过，保存电影海报、电影横幅、剧集海报、剧集横幅四份合成截图。首次打开被夹具工具栏夺焦，后一次进入详情时应用截图 frame 为空。最终夹具去掉额外工具栏，静态取证时使用前台显示截图。实体键盘、实体遥控和真机图像待验。

## Muse 真机复验

> 从 `/Users/lagransun/workspace/Nastart` 当前完整工作树重签构建 arm64 Debug，记录 HEAD、未提交差异校验值、设备系统、签名 ZIP 和主程序 SHA-256。先在本地跑对应离线用例。真机覆盖安装须用户另行授权，届时保留数据。用合成密码逐个验证 Apple TV 新增、已保存连接「更改密码」与 401 恢复。从密码框按右、一按显示、再按隐藏、左回密码框、下到路径、Menu 安全退出。iPhone 和 iPad 触控眼睛并验证软键盘及「下一项」。截图和错误只用合成凭据。
>
> 对现有 WebDAV 做定点只读核查。先对照附件锁定第二张缺图卡的标题和详情头图。以《斗破苍穹剧场版 双帝之战》及确实缺图的剧集为锚，用已授权的原连接做选根内的 Depth:1 列举，查同目录有无适用图片及命名样式，接着查 `filename / unknown` 的实体解析，最后仅在已有授权时查 TMDB。海报和背景分别记录来源、HTTP 状态、缓存／解码和实屏。计数提供汇总，路径和关联标识脱敏。《百变星君》和《爱情公寓》做同屏及详情对照。保持真实凭证、连接、媒体文件及索引原样，增量加入和 401/403 注入只用隔离夹具。Navidrome 用相同规模的隔离夹具复测焦点，真实库只用该服务自己的授权。结束恢复普通启动。
