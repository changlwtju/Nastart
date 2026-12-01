# 2026-11-28 DSM 文件浏览器缩略图

## 实现

- [DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift) 通过共享 `call()` 请求 `SYNO.FileStation.Thumb` v2 的 `get`，使用 File Station 会话、JSON 字符串形式的 `path` 和 `size=small`。请求参数统一走 `formEncodedQuery()`，字面 `+` 发送为 `%2B`。
- [FileThumbnailCache.swift](../../../../ios/Nastart/Nastart/Core/Stores/FileThumbnailCache.swift) 在主线程之外解码、读写限量内存和磁盘缓存。以 DSM 端点、账号、路径、修改时间和文件大小标识缩略图。同一个会话的相同请求合并，最多同时发出三个请求。失败时保留图标，对同一会话的同一文件暂停重试 60 秒。磁盘条目在读时检查七天有效期，并定期清理过期和超出数量预算的条目。
- [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift) 从文件列表已使用的 DSM 来源取得会话，异步提交给缓存。切换来源时丢弃原来源的在途结果。
- [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 只在 `FileItemRow` 的 36 × 36 点图标位显示视频或图片缩略图。加载中、没有结果和失败均显示原图标。文件名、行高、排序、导航和详情预览继续使用已有实现。
- [MineView.swift](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) 将本机缩略图纳入「清除缓存」。[project.pbxproj](../../../../ios/Nastart/Nastart.xcodeproj/project.pbxproj) 将缓存源码加入 iOS App 目标。

## 验证

[NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift) 新增七项 `FileThumbnailTests`。本机 XCTest 用实际 DSMClient、缓存和 URLProtocol 夹具，七项新增、五项 GET/POST 和 File Station 登录回归均通过。覆盖 Thumb 查询编码和会话身份、HTTP 错误与空响应、内存和磁盘命中及清理、并发合并、无图或无效图与断网时返回空结果、按账号和文件版本隔离。

完整 iOS 单元测试源码首次类型检查发现 [PlaybackNextCoreTests.swift](../../../../ios/Nastart/NastartTests/PlaybackNextCoreTests.swift) 的四处已有构造调用报 `missing argument for parameter 'target' in call`。测试夹具补 `target: nil`，保留原测试条件和断言。三个相关 XCTest 单独通过，最终本机定向共 15 项通过。

使用 Xcode 27.2 的 iOS Simulator SDK 直接编译链接当前 App 源码，生成 Debug arm64 动态库。三个 iOS 单元测试源码文件的类型检查通过。Repo 基线 `aa35948e`，包含当前工作区改动。验证用动态库 SHA-256 为 `868ab47e4d8554b1098a297b23d656340cce707f0cff57110eca9596e613a6fb`。

标准 `xcodebuild build-for-testing` 退出 66，同次日志记录 `CoreSimulatorService connection became invalid`，末条错误为 `xcodebuild: error: '/Users/lagransun/workspace/Nastart/ios/Nastart/Nastart.xcworkspace' is not a workspace file.`。本机证据位于 `/tmp/nastart-file-thumbs-20261128`。

群晖文档注明，视频缩略图要求支持的格式、已建索引，并且文件位于 `photo` 共享文件夹或用户 home 目录。DSM 可能不会为普通 `/video` 目录返回缩略图。断网时，已缓存的缩略图仍可显示，缓存未命中的行显示原图标。 [File Station API 指南](https://global.synologydownload.com/download/Document/Software/DeveloperGuide/Package/FileStation/All/enu/Synology_File_Station_API_Guide.pdf#page=57)

## Muse 接续

使用 `/Users/lagransun/workspace/Nastart` 的当前源码构建签名包。复跑完整 iOS App 测试目标，确认 iPhone 13 的设备身份和包身份，保留 App 数据覆盖安装并确认正常启动。

在「设备 → 文件」打开同时含图片和视频的可读目录，优先选已索引且在 DSM File Station 已显示视频缩略图的目录。核对两种缩略图、字面 `+` 的文件、原图标位与行高，往返滚动并检查错图、闪烁或停顿。确认普通文件保持图标，切排序和进出子文件夹正常，点视频实际播放，点图片打开 QuickLook。

让列表加载后临时断开网络，对未缓存的媒体行核对回落。再测试在线但 DSM 没有生成缩略图的文件。若要验证请求合并或复用，记录同一个文件往返滚动时的脱敏请求计数。结束恢复原 Wi-Fi。回传系统、安装包二进制 SHA-256、测试结果、脱敏录屏或截图。失败注明复现步骤、包身份、报错原文，以及可取得的 Thumb HTTP 状态和响应类型。会话值、域名、实际文件名留本机。
