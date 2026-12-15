# 2026-11-28 文件列表视频缩略图与播放复查

## 已确认的播放缺陷

`DSMSession.fileStationOpenURL(s)` 通过 Foundation 查询项构造 `SYNO.FileStation.Download` 的 `download` 地址。旧代码会发出字面 `+`。DSM 表单解码得到空格，下载路径或 SID 对不上，文件列表仍可正常显示。离线用例将字面 `+` 按 DSM 表单语义替换为空格再解析，复现了错误，普通路径对照通过。错误原文中的路径和 SID 均为合成测试数据。

```text
XCTAssertEqual failed: ("["/video/第一弹 第二弹/片段 100%2B.MP4"]") is not equal to ("["/video/第一弹+第二弹/片段 100%2B.MP4"]")
XCTAssertEqual failed: ("Optional("fixture sid")") is not equal to ("Optional("fixture+sid")")
```

[AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift) 将单地址和所有候选地址接入统一表单编码。[DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift) 让原 GET 查询、POST 和 Thumb 继续共用同一编码。文件播放依旧使用原有 Range 探测、原流代理与播放器。无加号样本的具体播放失败原因待实测。

## 视频缩略图

在已登录 Safari 的 DSM File Station 中打开了 `/photo/Private/video/`，页面显示 861 个项目。同站的新标签对 `IMG_8535.MP4` 请求 `SYNO.FileStation.Thumb` v2，响应正文为 `{"error":{"code":119},"success":false}`。该请求没有 Nastart 的 File Station 会话，HTTP 状态未取得。它只表明该请求被会话检查拦截，视频在合格会话下的 Thumb 响应仍未知。

群晖文档规定视频须为受支持格式、已索引且位于 `photo` 共享目录或用户 home。普通 `/video` 目录不在文档支持的位置内。`/photo/Private/video/` 符合位置条件。若有效会话下返回 404 或空正文，同时图片对照成功，先在 DSM File Station 核对同一视频的索引与预览生成情况，Nastart 保留现有图标。若有可解码图像却仍显示图标，再查响应准入、解码或行的缓存状态。 [File Station API 指南](https://global.synologydownload.com/download/Document/Software/DeveloperGuide/Package/FileStation/All/enu/Synology_File_Station_API_Guide.pdf)

本轮加入只在 Debug 显式开启的诊断。用 `NASTART_FILE_THUMBNAIL_DIAGNOSTICS=1` 启动，在日志查「DSM 视频缩略图响应」。记录视频列表字节数、HTTP 状态、响应类型、正文大小、空/JSON/JPEG/PNG/其他的正文分类，以及可识别的数字 DSM 码。日志不包含 URL、文件名、账号、SID 或原始正文。配套诊断文案在 [English](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) 和 [简体中文](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)。

## 样本与状态

| 样本 | 缩略图 | 播放 |
| --- | --- | --- |
| `/photo/Private/v2800fgi…MP4` | Muse 在该目录的 MP4 上观察到通用图标 | Muse 用验收包全屏出画，恢复 Wi-Fi 后再次通过 |
| `/photo/Private/video/RPReplay_Final*.MP4`、`owZAA…MP4`、`IMG_8535.MP4`、`IMG_6443.MP4` | Muse 观察到通用图标。Codex 已发 `IMG_8535.MP4` Safari 对照请求，DSM 119 | 各文件尚无可归包的失败或成功证据 |
| `/video/media/movie/` 中的视频 | 群晖文档不列入视频 Thumb 的支持位置 | 各文件尚待逐项实点 |
| 合成 `/video/第一弹+第二弹/片段 100%2B.MP4` | 原 Thumb 查询回归通过 | 原 Download 路径解码错误，修后按原路径和 File Station SID 解码 |

本机既有签名产物的主程序 SHA-256 核对为 `56e02f97f51a2dc2cec02d2d6bdd6b80126b6d2e24df8f1e1aaae70b9333e53d`，与 Muse 的 iPhone 13 验收回执一致。当前执行会话 USB 套接字和本机 WDA 连接返回 `Operation not permitted`，`idevice_id -l` 返回 `ERROR: Unable to retrieve device list!`。本轮未能独立读回设备安装身份或执行逐文件点击。用户报告原话为「无法播放」，详细 UI 告警和播放器日志尚待采集。 [Muse 基线](MUSE-TO-CODEX-2026-11-28-FILE-BROWSER-THUMBNAILS-ACCEPTANCE.md)

## 验证与接续

[NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift) 新增两项下载地址回归与一项诊断脱敏回归。Mac XCTest 使用生产 DSMClient、缩略图缓存、会话 URL 实现和 URLProtocol 夹具。旧实现的含加号用例失败，修后 18 项通过，含 8 项 Thumb、2 项 Download、5 项其他 DSM 回归和 3 项播放观察夹具。

Xcode 27.2 iOS Simulator arm64 Debug 直接编译与链接通过，三个 iOS 单元测试源码文件的类型检查通过。标准 Xcode 26.6 workspace 构建在当前会话遇到 CoreSimulator 服务异常，末条为 `xcodebuild: error: '/Users/lagransun/workspace/Nastart/ios/Nastart/Nastart.xcworkspace' is not a workspace file.`。验证用 Debug 动态库 SHA-256 为 `9e2c05daee2c2052ff6d05c0045a25710f98ca290718b1c4c9564826a9d051ed`。本机证据目录为 `/tmp/nastart-thumb-followup.exbvKu`。

Muse 先核对 iPhone 13、当前安装与验收包身份，保留原设置，逐个记录目标目录文件。复现路径为「设备 → 文件 → 目录 → 文件详情 → 播放」；已有断点的样本用「从头播放」对照。逐条记录可播放、详情直接告警或播放器已打开后失败，保存实际报错原文、脱敏文件标识和同窗 Range HTTP 状态／MIME／总长度、所选来源和解码错误。到 `/video/media/movie/` 时按实际子目录逐项记录。停止本轮播放后再继续下一文件。

随后用当前源码签名并保留数据覆盖，按项目要求核设备、包哈希和正常启动。在相同网络、同一 DSM 会话中核验已知可播、失败以及含加号路径的样本。用 Debug 诊断对照子目录 MP4、Private 根目录 MP4 与已有缩略图的 JPG；记录 Thumb 真实 HTTP 状态及正文分类。要核对原始正文时，仅在 Mac 本机使用既有授权 File Station 会话发同版本 GET，保留原始响应于本机，只回传状态、类型、长度和可分享的 DSM 码。凭据、会话值和私有媒体原件留本机。
