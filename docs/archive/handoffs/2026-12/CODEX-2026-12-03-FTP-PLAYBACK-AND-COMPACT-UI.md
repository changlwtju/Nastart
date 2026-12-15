# FTP 播放与刷新修补，390pt 界面调整（2026-12-03）

## 基线与证据

当前工作树基于 9f6f095c 及已有未提交修改。本轮响应 iOS 08976ceb… 和 tvOS c82a8647… 的复验。两台移动设备的 FTP 样本在首字节前失败，旧日志只给出 networkMedia.staleFile、502 和解码器打开失败。大小、修改时间与 unique 中究竟哪个变化，旧日志没有字段可供区分。iPhone 13 的刷新日志也缺少 FTP 阶段与响应码。NAS 重启与旧扫描记录支持版本漂移这一排查方向，具体现场原因待新包日志确认。[Antigravity 真机回执](GEMINI-2026-12-03-CODEX-PHYSICAL-VERIFY.md)

## 修改文件

| 文件 | 行为 |
| --- | --- |
| FTPControlSession.swift、FTPReadOnlyClient.swift、FTPMLSD.swift | 细分连接、问候、特性、认证、选项、目录切换、被动端口、数据读取、完成回执和解析阶段。拒绝 OPTS MLST 的 500/501/502/504 响应可继续使用实际返回的事实。被动端口不可达、目录格式和重复条目有独立提示。允许服务器私有字段中的 Unicode 属主或组名，版本字段仍严格校验。 |
| FTPLibrarySource.swift | FTP 起播校对精确文件、大小、修改时间。旧索引的 unique 与服务器不同须经同一鉴权会话的父目录结果和文件事实互证，再把当前版本锁定到当次播放。后续 Range 校验此版本。缺失、变化或缺少事实的可选 NFO 回退影片资料，目录和连接异常由扫库事务处理。 |
| NetworkLibraryPlaybackView.swift、NetworkMediaPlaybackSource.swift、WebDAVMediaResource.swift、LaunchpadLayoutViews.swift、GreenfieldVideoPlayerView.swift、TVUnifiedPlayback.swift | iOS 和 tvOS 在代理交付前做 FTP 预检。起播后代理路径传递版本失效状态。提示明确指向媒体库「更多」→「刷新」。本次播放确认的事实仅绑定本次播放，按原事务刷新索引。 |
| AudioArtworkAppearance.swift、AudioStationLibraryView.swift、AudioStationClient.swift、TVAudioStationView.swift | 黑胶封面铺实色背板。「文件夹」胶囊单行按内容取尺寸。共享及个人歌曲系统键转换为展示名称，未知键和请求 ID 使用原值。 |
| DevicesView.swift、LibraryPosterWall.swift、MediaDetailPresentation.swift | 视频网格给大小角标留出独立区域，统计放在筛选条下方。亮图详情采用深色原生导航栏和浅色返回项。按整颗规格胶囊换行，每颗最多两行。 |
| iOS en.lproj/Localizable.strings、zh-Hans.lproj/Localizable.strings | FTP 提示与 DSM 保留名称的中英文词条。 |
| AudioStationClientTests.swift、FTPClientContractTests.swift、FTPLibrarySourceTests.swift、Fixtures/ftp_media_fixture.py、NonPlaybackPolicyTests.swift | 覆盖系统键、FTP 特性及目录事实、被动端口失败、直播版本重校和锁定、窄屏音轨胶囊以及黑胶封面渲染。 |

FTP 诊断使用统一日志的 FTP category。关注 operation、stage、kind、code 与 versionCheck 的结果及比较字段名。日志记录阶段、类型、数字响应和比较字段名，文件名、连接地址、凭据及 unique 原值均在应用会话内处理。FTP 的版本辨别能力取决于服务器提供的事实，版本重校依赖大小、修改时间和当前客户端可取得的 unique，一次会话内校验失败即停止后续读取。

## 离线验证

| 测试 | 结果 |
| --- | --- |
| macOS NetworkMediaTests | 418 项通过，0 失败。SwiftPM 主套件 384 项，含 6 项 SMB 本机夹具。WebDAV HTTP 16 项和传输集成 18 项使用同一构建分别执行。 |
| iOS NastartTests | iOS 27.0 新建 390pt iPhone 17e 模拟器，本地签名。880 项执行，878 通过、2 项环境跳过、0 失败。跳过项需显式设备端点或模拟器 PiP 能力。 |
| tvOS NastartTVTests | tvOS 27.2 arm64 新建模拟器，84 项通过，0 失败。 |

主套件使用 swift test --package-path ios/Nastart/Packages/NetworkMedia --skip HTTP --skip TransportIntegration。通过 NASTART_SMB_FIXTURE_PYTHON 指向装有 impacket 的本机 Python，并用 xcrun xctest -XCTest 分别选跑 WebDAVMediaHTTPTests 与 TransportIntegrationTests。Xcode 分别对 Nastart 与 NastartTV scheme 执行 xcodebuild test，显式选择模拟器和对应单测目标。iOS 使用本地签名，tvOS 选择 arm64。

证据和本批源码补丁位于本机私有目录 /tmp/nastart-ftp-return-20261203，其中 codex-ftp-ui.patch 以本轮接手的未提交工作树为基线，当前工作树已含其内容。已用独立 Git 索引核过补丁适用性。补丁 SHA-256 为 baac878593fa2c42c17aabec8b743bc5cafdb44dd776c2908ac17535fad03e0c。

## 签名装机及复验

1. 按根 AGENTS.md 核对实时设备、完整当前工作树、配置、构建时间、路径及二进制 SHA-256。对已授权设备保留数据覆装并正常拉起。iPhone 18 按既有授权窗口执行，复核 DSM 原域名＋端口及实际会话地址。
2. iPhone 13 与 iPad 在主动刷新前用旧 FTP 索引打开《百变星君》和《火影忍者》第 21 集。记录首个真实帧、同窗版本校验字段、一次跳转和普通退出。随后点「更多」→「刷新」，记录条目完成数、索引/海报结果及脱敏 FTP 阶段日志。遇到版本真实变化时验证引导提示。
3. iPhone 13 以 390pt 实屏核封面缺图黑胶、文件夹单行、共享歌曲、无缩略图视频角标及计数、亮图返回与双音轨胶囊。Apple TV 验证 Audio Station 焦点和剧集选季。
4. 用可用 ISO9660/UDF 样本核起播、跳转、退出及再进入，覆盖 FTP 或其余实际可用的 ISO 路线。分别记录样本与遥控通道。失败回传设备和系统、包哈希、时间点、入口、最短复现路径、脱敏日志与截图或录屏。
