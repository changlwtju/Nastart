# Apple TV 音乐库与剧集焦点复查

2026-12-03，工作区 `/Users/lagransun/workspace/Nastart`，基线 `9f6f095c`，包含此前各批未提交修改。上一轮真机回执已确认 iPhone 13 和 iPad 的 FTP 起播、跳转、退出、扫库与重播；其中 iPad 以 11 月 8 日索引命中 `uniqueRevalidated`，iPhone 13 用当天已更新的索引试播。iPad 同时通过 FTP 上的 28.25 GB UDF 原盘。Apple TV 已安装旧候选 `f4fad5d0…`，该轮缺少可用的已签名真机 UI Runner 或遥控通道。见 [FTP 与 UI 真机回执](GEMINI-2026-12-03-FTP-REVERIFY-AND-UI-PASS.md)。

## 修改文件

| 文件 | 本轮修改 |
| --- | --- |
| `OfflineUIScenario.swift`、`OfflineMediaScene.swift` | 新增 DEBUG 隔离场景。以 3 季、每季 2 集的合成目录进入生产 `NetworkSeriesPage`。 |
| `LibraryViews.swift` | 为剧集夹具注入临时索引和关闭 TMDB 的配置，普通入口沿用标准偏好和共享存储。 |
| `SeriesViews.swift` | 标记 tvOS 首季入口，供 UI 测试区分首屏按钮和选季栏。 |
| `NastartTVApp.swift`、`TVAudioStationView.swift` | DEBUG 启动参数进入生产 Audio Station 页面，HTTP 响应由合成夹具提供。标记刷新、统计卡、歌单卡与搜索控件。 |
| `TVLaunchTests.swift` | 用模拟遥控器核对菜单、歌单、分类、选季与返回焦点。 |

Audio Station 夹具不加载真实账号、传输偏好、封面或播放源。剧集夹具在临时目录中装载索引，使用不可读取的 File Station 来源，不访问 NAS 或 TMDB。测试按实际页面中的按钮、片名和焦点断言。

Audio Station 初始焦点在「歌曲」统计卡。按方向键可经过四张统计卡到达顶栏，关闭「更多」回到原按钮。打开合成歌单、核对曲目、返回歌单卡，以及进入「歌曲」分类也已通过。

第 2 季和其中第 2 集均打开预期内容。早期测试在详情元素消失的瞬间断言焦点，抓到了导航切换期间焦点尚未落定的状态。加入有界等待后，同一导航实现能把焦点恢复到第 2 集，再返回第 2 季按钮。因此本批保留生产焦点策略，只增加标识和回归。

## 本机验证

| 套件 | 环境与结果 |
| --- | --- |
| `NetworkMediaTests` | macOS SwiftPM 384 项，含 SMB 本机夹具。用同一套构建分开运行 WebDAV HTTP 16 项、传输集成 18 项。共 418 项通过。 |
| `NastartTVTests` 与定向 `NastartTVUITests` | tvOS 27.2、Apple TV 4K（第三代）arm64 模拟器，84 项单测与 4 项 UI 测试全部通过。 |
| `NastartTests` | iOS 27.0、iPhone 17e 空白模拟器，`Nastart` scheme 执行完整单测。880 项执行，878 通过，2 项环境跳过，0 失败。跳过项为设备服务端点和系统画中画。 |

tvOS 在 `NastartTV` scheme 上选跑完整 `NastartTVTests` 和 `TVLaunchTests` 的 4 个方法。

- `testOfflineAudioStationHeaderAndCategoriesUseRemoteFocus`
- `testOfflineNetworkSeasonSelectsSecondSeasonAndRestoresFocus`
- `testOfflineNetworkFilesReturnToSelectedSegmentAndKeepEditReachable`
- `testOfflineReadOnlyNetworkDetailStartsAtFileInformation`

文档链接检查和 `git diff --check` 均通过。原始 `.xcresult` 和本机日志保存在私有证据目录 `/tmp/nastart-tv-focus-20261203`。

同目录的 `codex-source-only.patch` 包含本批 7 个源码与测试文件的差量，SHA-256 为 `835b1d0b8478b9e3d32d58cbe207f99fccaf9a36928444c3ac0e6127a46bd4bf`。差量以开工时包含未提交修改的工作树为基线，已通过临时索引应用检查。共享工作树已含全部修改。

## Apple TV 真机复验

1. 从当前工作树核对最新 tvOS 二进制。现场记录设备名、型号、系统、UDID、连接状态、源码版本和未提交修改、构建配置/时间、包路径及可执行文件哈希。使用 Debug 可执行文件分离布局时也记录 `NastartTV.debug.dylib`。如无法确认设备当前包身份，先保留需要的证据，再用已验证签名包保数据覆装，并记录安装和普通启动。
2. 在普通 App 启动中打开 Audio Station。从首个统计卡横向走到「歌单」卡，再向上走到「刷新」，右移到「更多」。按确定打开再按返回，核对焦点回到「更多」，随后能回到统计卡。横向浏览「我的歌单」，打开其中一个后返回，核对回到所点歌单。选择「歌曲」统计卡后应显示对应分类。记录正常加载或源不可用时的具体表现。
3. 从有两季以上的网络媒体库剧集打开详情页。首屏进入选季栏，横移到非首季，按确定后核季名与集数。若本季有多集，进入非首集详情，逐次按返回并记录集卡、季按钮的焦点。样本真实网络播放另按矩阵执行。
4. 手动遥控验收可用实屏录像记录，无需等 UI Runner 签名。问题需回传设备和包身份、样本/入口、主题、按键序列、预期及实际落点、时间戳和截图或录像。设备离线或无现场遥控窗口时，记录该项待验。

本轮 Codex 未连接、签名或安装真机。iPhone 18 仍按上一轮记录待具备条件后由用户安排。
